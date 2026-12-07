"""Run wave boundaries and unchanged combat fixtures with independent profiles."""
import argparse
import gzip
import hashlib
import json
import os
import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "docs/evidence/p4-f"


def write(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", "utf8")


def verify(args, suite, script, rate, refs, file_arg=False):
    with tempfile.TemporaryDirectory() as tmp:
        profile = Path(tmp)
        data = profile / "results"
        data.mkdir()
        case = args.out / suite
        case.mkdir(parents=True, exist_ok=True)
        cmd = [args.godot, "--headless", "--fixed-fps", str(rate), "--path", str(args.project),
               "--log-file", str(profile / "private.log"), "--script", f"res://tools/{script}.gd",
               "--", (data / "checks.json" if file_arg else data).as_posix()]
        ret = subprocess.run(cmd, env=dict(os.environ, APPDATA=tmp, LOCALAPPDATA=tmp),
                             capture_output=True, timeout=240)
        log = (ret.stdout + ret.stderr).decode("utf8", "replace").replace("\r\n","\n")
        for path in (profile, ROOT, Path.home()):
            for spelling in (str(path), path.as_posix()):
                log = re.sub(re.escape(spelling), "<local>", log, flags=re.I)
        log = re.sub(r"\x1b\[[0-9;]*m", "", log)
        (case / "engine.log").write_text(log, "utf8")
        row = dict(case=suite, script=script, rate=rate, exit=ret.returncode, files=[])
        for actual in sorted(data.iterdir()):
            if not actual.is_file() or actual.suffix not in {".json", ".jsonl"}:
                continue
            raw = actual.read_bytes()
            sha = hashlib.sha256(raw).hexdigest()
            entry = dict(file=actual.name, sha256=sha, bytes=len(raw), lines=len(raw.splitlines()))
            if actual.name in refs:
                entry.update(parent_sha256=refs[actual.name], matches_parent=refs[actual.name]==sha)
            if actual.suffix == ".json":
                results = json.loads(raw)
                row["checks"] = len(results["checks"])
                row["failures"] = results.get("failed", results.get("failures"))
                (case / actual.name).write_bytes(raw)
            elif not entry.get("matches_parent"):
                (case / (actual.name+".gz")).write_bytes(gzip.compress(raw, mtime=0))
            row["files"].append(entry)
        row["ok"] = row["exit"] == 0 and row.get("checks", 0)>0 and not row["failures"] and "SCRIPT ERROR:" not in log and "ERROR:" not in log
        print(suite, row.get("checks"), row["ok"], flush=True)
        return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--only-waves", action="store_true")
    args = parser.parse_args()
    rows = []
    for rate in (30,144):
        rows.append(verify(args,f"waves-{rate}","p4_f_r01/waves",rate,{}))
    if not args.only_waves:
        for ref in json.loads((BASE/"regression/checks.json").read_bytes()):
            if ref["suite"].startswith("old-"): continue
            rows.append(verify(args,ref["suite"],ref["script"],ref["rate"],
                               {x["file"]:x["sha256"] for x in ref["files"]},
                               ref["suite"] in ("boundaries","r01","r02")))
        for rate in (30,144):
            refs = {}
            for path in (BASE/"r6"/str(rate)).iterdir():
                if path.name == "results.json":
                    refs[path.name] = hashlib.sha256(path.read_bytes()).hexdigest()
                if path.suffix == ".gz":
                    refs[path.stem] = hashlib.sha256(gzip.decompress(path.read_bytes())).hexdigest()
            rows.append(verify(args,f"r6-{rate}","p4_f/r6_checks",rate,refs))
    write(args.out/"checks.json", rows)
    same = gzip.decompress((args.out/"waves-30/trace.jsonl.gz").read_bytes()) == gzip.decompress((args.out/"waves-144/trace.jsonl.gz").read_bytes())
    if not same or not all(row["ok"] for row in rows):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
