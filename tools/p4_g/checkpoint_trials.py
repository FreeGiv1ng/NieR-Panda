"""Read actual historical CP-03 binaries in separate Godot processes and advance them to CP-BOSS."""
import argparse
import gzip
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT))
from tools.p4_f_r01 import storage_trials as base

SCRIPT = "res://tools/p4_g/checkpoint.gd"
SOURCES = {
    "old-five": "legacy-write/five/commit-0000000000000003.bin.gz",
    "lock-six": "win30/locks/locks/commit-0000000000000003.bin.gz",
}


def run(args, profile, dest, scenario, fingerprint, lock=False, script=SCRIPT):
    dest.mkdir()
    cmd = [str(args.godot), "--headless", "--fixed-fps", str(args.rate), "--path", str(args.project),
           "--log-file", str(profile/"engine.log"), "--script", script, "--", dest.as_posix(),
           (profile/"slot").as_posix(), "readback", scenario, fingerprint]
    host_error = None
    with (profile/"stdout").open("wb") as log:
        with subprocess.Popen(cmd,stdout=log,stderr=subprocess.STDOUT,
                              env=dict(os.environ,APPDATA=str(profile),LOCALAPPDATA=str(profile))) as process:
            try:
                if lock:
                    base.deny_rename(process,profile,1,dest)
                code = process.wait(timeout=180)
            except (OSError, RuntimeError, subprocess.TimeoutExpired) as exc:
                host_error = str(exc)
                if process.poll() is None:
                    process.kill()
                code = process.wait()
    log_text = re.sub(r"\x1b\[[0-9;]*m","",(profile/"stdout").read_text("utf8",errors="replace"))
    for path in (profile,args.project,ROOT,Path.home()):
        for spelling in (str(path),path.as_posix()):
            log_text = re.sub(re.escape(spelling),"<local>",log_text,flags=re.I)
    (dest/"engine.log").write_text(log_text,"utf8",newline="\n")
    trace = dest/"trace.jsonl"
    if trace.is_file():
        raw = trace.read_bytes()
        (dest/"trace.jsonl.gz").write_bytes(gzip.compress(raw,compresslevel=6,mtime=0))
        trace.unlink()
    result = dest/"results.json"
    report = json.loads(result.read_bytes()) if result.is_file() else {}
    passed = code == 0 and host_error is None and report.get("failures") == [] and "SCRIPT ERROR:" not in log_text
    base.save(dest/"run.json",dict(passed=passed,exit=code,checks=len(report.get("checks",[])),steps=report.get("steps"),
                                   failures=report.get("failures"),host_error=host_error,rate=args.rate))
    print(scenario,passed,report.get("failures"),host_error or "",flush=True)
    assert passed


def run_case(args, case):
    src = ROOT / "docs/evidence/p4-f-r01/storage" / SOURCES[case]
    with tempfile.TemporaryDirectory(dir=ROOT / "build") as local:
        profile = Path(local)
        src_data = gzip.decompress(src.read_bytes())
        src_hash = base.restore_file(profile / "slot", src_data, 3)
        dest = args.out / case
        dest.mkdir()
        base.save(dest / "input.json", {"source": src.relative_to(ROOT).as_posix(), "sha256": src_hash})
        run(args,profile,dest/"write",case,src_hash,case=="lock-six",args.checkpoint_script)
        base.archive_slots(profile/"slot", dest/"write")
        current = profile/"slot"/"commit-0000000000000004"/"checkpoint.bin"
        successful = current.read_bytes()
        run(args,profile,dest/"reload","reload",base.digest(successful),script=args.checkpoint_script)
        assert successful == current.read_bytes()
        if case == "lock-six":
            denied = gzip.decompress((dest/"write/denied-1.bin.gz").read_bytes())
            assert denied == src_data
            with tempfile.TemporaryDirectory(dir=ROOT/"build") as prior:
                previous = Path(prior)
                base.restore_file(previous/"slot", denied, 3)
                run(args,previous,dest/"denied-old","denied-old",src_hash,script=args.checkpoint_script)


def run_completion(args):
    dest = args.out/"completion"
    dest.mkdir()
    script = "res://tools/p4_g/completion.gd"
    source = args.completion_source or ROOT/"docs/evidence/p4-g/checkpoint/win30/old-five/write/commit-0000000000000004.bin.gz"
    source = source.resolve()
    generation = int(re.search(r"(\d{16})",source.name)[1])
    raw = gzip.decompress(source.read_bytes())
    base.save(dest/"input.json",{"source":source.relative_to(ROOT).as_posix(),"sha256":base.digest(raw)})
    with tempfile.TemporaryDirectory(dir=ROOT/"build") as local:
        profile = Path(local)
        fingerprint = base.restore_file(profile/"slot",raw,generation)
        run(args,profile,dest/"write","completion",fingerprint,True,script)
        base.archive_slots(profile/"slot",dest/"write")
        final = (profile/"slot"/f"commit-{generation+1:016d}"/"checkpoint.bin").read_bytes()
        assert gzip.decompress((dest/"write/denied-1.bin.gz").read_bytes()) == raw
        run(args,profile,dest/"reload","completed-reload",base.digest(final),script=script)
    with tempfile.TemporaryDirectory(dir=ROOT/"build") as local:
        profile = Path(local)
        base.restore_file(profile/"slot",raw,generation)
        run(args,profile,dest/"denied-old","unchanged-boss",fingerprint,script=script)


def compare(out, count):
    rows = []
    for stats in sorted((out/"win30").rglob("run.json")):
        rel = stats.parent.relative_to(out/"win30")
        dirs = [out/f"win{rate}"/rel for rate in (30,144)]
        raw = [gzip.decompress((folder/"trace.jsonl.gz").read_bytes()) for folder in dirs]
        reports = [json.loads((folder/"run.json").read_bytes()) for folder in dirs]
        assert raw[0] == raw[1] and all(row["passed"] for row in reports)
        assert reports[0]["checks"] == reports[1]["checks"]
        rows.append(dict(case=rel.as_posix(), checks=reports[0]["checks"], steps=reports[0]["steps"],
                         bytes=len(raw[0]), lines=len(raw[0].splitlines()), sha256=base.digest(raw[0])))
    assert len(rows) == count
    base.save(out/"comparison.json",rows)


def compare_history(out):
    rows = []
    for name in ("chain","edges","integration"):
        for rate in (30,144):
            rel = f"{name}/{rate}/trace.jsonl.gz"
            path = "docs/evidence/p4-f-r01/recovery-history/"+rel
            reference = "03357b357deb09acadb6f3273150b025becf6c29:"+path
            old = gzip.decompress(subprocess.check_output(["git","show",reference],cwd=ROOT))
            new = gzip.decompress((out/rel).read_bytes())
            assert old == new, rel
            rows.append(dict(suite=name,rate=rate,exact=True,bytes=len(new),lines=len(new.splitlines()),
                             sha256=base.digest(new)))
    base.save(out/"baseline.json",rows)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path,required=True)
    parser.add_argument("--project", type=Path,required=True)
    parser.add_argument("--out", type=Path,required=True)
    parser.add_argument("--rate",type=int,choices=(30,144), default=30)
    parser.add_argument("--checkpoint-script",default=SCRIPT)
    parser.add_argument("--completion-source",type=Path)
    parser.add_argument("--case",choices=(*SOURCES,"completion","compare","compare-completion","compare-history"),required=True)
    args = parser.parse_args()
    args.project = args.project.resolve()
    args.out = args.out.resolve()
    args.out.mkdir(parents=True,exist_ok=True)
    if args.case == "compare-history":
        compare_history(args.out)
    elif args.case.startswith("compare"):
        compare(args.out,3 if args.case == "compare-completion" else 5)
    elif args.case == "completion":
        run_completion(args)
    else:
        run_case(args,args.case)
