"""Exercise campaign profile or gate restoration through separate Godot processes."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--gates", action="store_true", help="compare actual full and skipped tutorial checkpoints")
    args = parser.parse_args()
    project = args.project.resolve()
    output = args.out.resolve()
    output.mkdir(parents=True, exist_ok=False)
    rows = []
    with tempfile.TemporaryDirectory(prefix="panda-b-profile-") as private:
        scratch = Path(private)
        env = dict(os.environ, APPDATA=private, LOCALAPPDATA=private)
        modes = (["gate-record", "gate-restore", "gate-skip-record", "gate-skip-restore", "gate-t2-retry"]
                 if args.gates else ["unfinished", "restart", "skip-cp", "restore-bays"])
        for mode in modes:
            dest = output / mode
            dest.mkdir()
            cmd = [args.godot, "--headless", "--fixed-fps", "60", "--path", str(project),
                   "--log-file", str(scratch / "engine.log"), "--script",
                   "res://tools/p4_b/profile_checks.gd", "--", dest.as_posix(),
                   (scratch / ("retry-slot" if mode == "gate-t2-retry" else "slot")).as_posix(), mode]
            try:
                proc = subprocess.run(cmd, env=env, stdout=subprocess.PIPE,
                                      stderr=subprocess.STDOUT, timeout=90)
                raw, code = proc.stdout, proc.returncode
            except subprocess.TimeoutExpired as exc:
                raw, code = (exc.stdout or b"") + b"\nTIMEOUT\n", 124
            log = raw.decode("utf8", "replace").replace("\r\n", "\n")
            for path in [scratch, project, Path.home()]:
                for name in [str(path), path.as_posix()]:
                    log = re.sub(re.escape(name), "<local>", log, flags=re.I)
            (dest / "engine.log").write_text(log, encoding="utf8", newline="\n")
            result = dest / "results.json"
            data = json.loads(result.read_bytes()) if result.exists() else {}
            passed = code == 0 and bool(data.get("checks")) and not data["failures"]
            passed = passed and not re.search(r"^(SCRIPT ERROR|ERROR):", log, re.M)
            rows.append({"process": mode, "exit": code, "checks": len(data.get("checks", [])),
                         "failures": data.get("failures"), "passed": passed})
            if not passed and (not args.gates or mode.endswith("record")):
                break
    (output / "processes.json").write_text(json.dumps(rows, indent=2) + "\n", encoding="utf8")
    print(rows)
    return int(len(rows) != len(modes) or not all(row["passed"] for row in rows))


if __name__ == "__main__":
    raise SystemExit(main())
