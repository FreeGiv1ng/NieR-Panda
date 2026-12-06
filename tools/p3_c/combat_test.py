"""Run the fixed-render-rate combat checks and independently compare their full JSONL traces."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    folder = args.out.resolve()
    folder.mkdir(parents=True, exist_ok=False)
    rows = []
    for rate in (30, 144):
        dest = folder / str(rate)
        dest.mkdir()
        command = [args.godot, "--path", str(args.project.resolve()), "--headless", "--log-file",
                   str(dest / "engine.log"), "--fixed-fps", str(rate),
                   "--script", "res://tools/p3_c/combat_test.gd", "--", dest.as_posix()]
        proc = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=100)
        report_path = dest / "results.json"
        trace_path = dest / "trace.jsonl"
        report = json.loads(report_path.read_bytes()) if report_path.is_file() else {}
        digest = hashlib.sha256(trace_path.read_bytes()).hexdigest() if trace_path.is_file() else None
        log = proc.stdout.decode("utf-8", errors="replace")
        problems = [line for line in log.splitlines() if "ERROR:" in line or "WARNING:" in line]
        rows.append({"fixed_fps": rate, "exit_code": proc.returncode, "diagnostics": problems,
                     "assertions": len(report.get("assertions", [])), "failed": report.get("failures"),
                     "display_frames": report.get("display_frames"), "physics_steps": report.get("physics_steps"),
                     "trace_sha256": digest})
    passed = all(r["exit_code"] == 0 and not r["diagnostics"] and r["failed"] == []
                 and r["assertions"] and r["trace_sha256"] for r in rows)
    equal = (rows[0]["trace_sha256"] == rows[1]["trace_sha256"] and rows[0]["trace_sha256"] is not None)
    result = {"runs": rows, "traces_identical": equal, "passed": bool(passed and equal)}
    (folder / "comparison.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result))
    return 0 if result["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(run())
