"""Write a real version-1 file with fixed P4-E, then read the same bytes in P4-F."""
import argparse
import gzip
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

BASE = "4cc18bb6403000cb5bdfd8c90290d6a783d61777"
READ = "res://tools/p4_f/storage.gd"
ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("old-project", "project", "godot", "out"):
        parser.add_argument("--"+name, type=Path, required=True)
    args = parser.parse_args()
    old = args.old_project.resolve()
    current = args.project.resolve()
    out = args.out.resolve()
    manifest = subprocess.check_output(["git", "show", BASE+":docs/evidence/p4-e/inputs.json"], cwd=ROOT)
    inputs = json.loads(manifest)["sources"]
    for row in inputs:
        assert hashlib.sha256((old/row["path"]).read_bytes()).hexdigest() == row["sha256"], row["path"]
    spec = importlib.util.spec_from_file_location("fixed_trials", old/"tools/p3_final/cp03_trials.py")
    trials = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(trials)
    out.mkdir(parents=True, exist_ok=False)
    with tempfile.TemporaryDirectory(dir=ROOT/"build", prefix="legacy-cp03-") as private:
        profile = Path(private)
        result = trials.run_process(argparse.Namespace(project=old, godot=args.godot, cp01=False),
                                    "confirm", profile, out/"write")
        file = profile/"slot"/result["record"]/"checkpoint.bin"
        raw = file.read_bytes()
        fingerprint = hashlib.sha256(raw).hexdigest()
        assert result["actual_file_sha256"] == fingerprint
        (out/"checkpoint.bin.gz").write_bytes(gzip.compress(raw, mtime=0))
        summary = {"source":BASE, "verified_inputs":len(inputs), "manifest_sha256":hashlib.sha256(manifest).hexdigest(),
                   "writer":result, "checkpoint_bytes":len(raw), "readers":[]}
        for variant, flags in [("seven", []), ("three", ["--r6-three"])]:
            folder = out/variant
            folder.mkdir()
            cmd = [str(args.godot), "--headless", "--fixed-fps", "144", "--path", str(current),
                   "--log-file", str(profile/(variant+".log")), "--script", READ, "--", folder.as_posix(),
                   (profile/"slot").as_posix(), "read", "CP-03", fingerprint, "6", "--legacy-slot", *flags]
            proc = subprocess.run(cmd, env=dict(os.environ, APPDATA=private, LOCALAPPDATA=private),
                                  capture_output=True, timeout=90)
            log = (proc.stdout+proc.stderr).decode("utf8","replace").replace("\r\n","\n")
            log = re.sub(r"\x1b\[[0-9;]*m","",log)
            for local in (ROOT, old, current, profile, out, Path.home()):
                for name in (local.as_posix(), str(local)):
                    log = re.sub(re.escape(name),"<local>",log,flags=re.I)
            (folder/"engine.log").write_text(log,"utf8",newline="\n")
            journal = folder/"trace.jsonl"
            if journal.is_file():
                data = journal.read_bytes()
                (folder/"trace.jsonl.gz").write_bytes(gzip.compress(data,mtime=0))
                journal.unlink()
            observed = json.loads((folder/"results.json").read_bytes())
            actor_ids = observed["observations"][-1]["r6_required"]
            passed = (proc.returncode==0 and not observed["failures"] and file.read_bytes()==raw
                      and len(actor_ids)==(3 if flags else 7) and "SCRIPT ERROR:" not in log)
            summary["readers"].append({"variant":variant, "flags":flags, "exit":proc.returncode, "passed":passed,
                "file_sha256_after":hashlib.sha256(file.read_bytes()).hexdigest(),"checks":len(observed["checks"]),
                "r6_actors":actor_ids,"steps":observed["steps"]})
            (out/"processes.json").write_text(json.dumps(summary,ensure_ascii=False,indent=2)+"\n","utf8",newline="\n")
            assert passed, variant


if __name__ == "__main__":
    main()
