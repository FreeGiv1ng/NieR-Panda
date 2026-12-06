"""Run the production GameSession integration suite at fixed display rates."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import os
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", type=Path, default=ROOT, help="An imported project")
    parser.add_argument("--out", type=Path, required=True, help="A new evidence directory")
    parser.add_argument("--fps", type=int, nargs="+", default=[30, 144])
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    rows = []
    scratch = ROOT / "build"
    scratch.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="p3e-trials-", dir=scratch) as temp:
        env = os.environ.copy()
        for key in ["LOCALAPPDATA", "APPDATA", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_DATA_HOME"]:
            env[key] = temp
        for rate in args.fps:
            side = out / str(rate)
            side.mkdir()
            cmd = [args.godot, "--headless", "--path", str(args.project.resolve()),
                   "--log-file", str(Path(temp) / "godot.log"), "--fixed-fps", str(rate),
                   "--script", "res://tools/p3_e/mission_trials.gd", "--", side.as_posix()]
            try:
                proc = subprocess.run(cmd, capture_output=True, timeout=240, env=env)
                raw = proc.stdout + proc.stderr
                code = proc.returncode
            except subprocess.TimeoutExpired as exc:
                raw = (exc.stdout or b"") + (exc.stderr or b"") + b"\nTIMEOUT\n"
                code = 124
            log = raw.decode("utf8", "replace").replace("\r\n", "\n")
            log = re.sub(r"\x1b\[[0-9;]*m", "", log)
            for path in [args.project.resolve(), ROOT, Path(temp), Path.home()]:
                for form in [str(path), path.as_posix()]:
                    log = re.sub(re.escape(form), "<local>", log, flags=re.I)
            (side / "engine.log").write_text(log, encoding="utf8", newline="\n")
            errors = re.findall(r"^.*(?:ERROR:|WARNING:|leaked|still in use at exit).*$", log, re.M)
            row = {"fps": rate, "exit": code, "errors": errors[:20], "total_errors": len(errors)}
            trace = side / "trace.jsonl"
            if trace.is_file():
                row["trace_sha256"] = hashlib.sha256(trace.read_bytes()).hexdigest()
                with trace.open("rb") as src, gzip.GzipFile(str(trace) + ".gz", "wb", mtime=0) as dst:
                    shutil.copyfileobj(src, dst)
                trace.unlink()
            result = side / "results.json"
            if result.is_file():
                data = json.loads(result.read_bytes())
                row.update(checks=len(data["checks"]), failures=data["failures"],
                           display_frames=data["display_frames"], steps=data["steps"])
            print(row, flush=True)
            rows.append(row)
            if errors or code:
                break
    passed = (len(rows) == len(args.fps)
              and all(row.get("checks") and not row["failures"] and not row["exit"]
                      and not row["total_errors"] for row in rows)
              and len({r["trace_sha256"] for r in rows}) == 1
              and len({r["display_frames"] for r in rows}) == len(rows))
    (out / "comparison.json").write_text(json.dumps({"runs": rows, "passed": passed}, indent=2)
                                          + "\n", encoding="utf8")
    return int(not passed)


if __name__ == "__main__":
    raise SystemExit(main())
