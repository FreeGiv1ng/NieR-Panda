"""Run both headless replays in an imported Godot project and compare the raw physics traces."""
import argparse
import csv
import hashlib
import json
import math
import os
from pathlib import Path
import re
import subprocess
import tempfile


def compare(first, second):
    # 2 mm per unit of world scale, two 1 mm safe margins per 1/60 s tick.
    # Direction components and model yaw (radians) use 0.002 absolute tolerance.
    limits = {k: 0.002 for k in ("x", "y", "z", "aim_x", "aim_z", "model_yaw")}
    limits.update(real_vx=0.12, real_vz=0.12)
    maxima = dict.fromkeys(limits, 0.0)
    different = {}
    for a, b in zip(first, second, strict=True):
        for k in a:
            if k in limits:
                delta = abs(float(a[k]) - float(b[k]))
                if not math.isfinite(delta):
                    raise ValueError("Nonfinite motion at step " + a["step"])
                maxima[k] = max(delta, maxima[k])
            elif a[k] != b[k]:
                different[k] = different.get(k, 0) + 1
    return {"limits_abs": limits, "max_abs_difference": maxima, "different_discrete_fields": different,
            "passed": not different and all(maxima[k] <= limits[k] for k in limits)}


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--out", required=True, type=Path, help="Fresh output directory")
    options = parser.parse_args()
    output = options.out.resolve()
    output.mkdir(parents=True, exist_ok=False)
    rows = []
    scratch = options.project.resolve() / "build"
    scratch.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="panda-motion-", dir=scratch) as user:
        env = os.environ.copy()
        for key in ("APPDATA", "LOCALAPPDATA", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME"):
            env[key] = user
        for fps in (30, 144):
            target = output / str(fps)
            target.mkdir()
            args = ["--headless", "--resolution", "1152x648", "--fixed-fps", str(fps),
                    "--script", "res://tools/p3_b/motion.gd", "--", target.as_posix()]
            process = subprocess.run([options.godot, "--path", str(options.project.resolve()), *args],
                                     env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
            log = process.stdout.decode("utf-8", errors="replace").replace("\r\n", "\n")
            for path in (Path(user), options.project.resolve(), Path.home()):
                for spelling in (str(path), path.as_posix()):
                    log = re.sub(re.escape(spelling), "<local>", log, flags=re.I)
            (target / "engine.log").write_text(log, encoding="utf-8", newline="\n")
            result = target / "results.json"
            trace = target / "trace.csv"
            data = json.loads(result.read_bytes()) if result.exists() else {}
            row = {"fixed_fps": fps, "command_args": args[:-1] + ["OUTPUT/" + str(fps)],
                   "exit": process.returncode, "failures": data.get("failures", ["No report"]),
                   "display_frames": data.get("display_frames"), "steps": data.get("steps"),
                   "assertions": len(data.get("assertions", [])),
                   "issues": re.findall(r"^.*(?:SCRIPT ERROR:|WARNING:|ERROR:).*?$", log, re.M)}
            if trace.exists():
                with trace.open(encoding="utf-8", newline="") as stream:
                    row["trace_rows"] = sum(1 for _ in csv.DictReader(stream))
                row["trace_sha256"] = hashlib.sha256(trace.read_bytes()).hexdigest()
            rows.append(row)
    first, second = rows
    passed = all(r["exit"] == 0 and not r["issues"] and not r["failures"]
                 and r["steps"] == r.get("trace_rows") and r["assertions"] > 0 for r in rows)
    identical = bool(first.get("trace_sha256")) and first["trace_sha256"] == second.get("trace_sha256")
    match = {}
    if first.get("trace_rows") and first["trace_rows"] == second.get("trace_rows"):
        with (output / "30/trace.csv").open(newline="") as a, (output / "144/trace.csv").open(newline="") as b:
            match = compare(csv.DictReader(a), csv.DictReader(b))
    passed = passed and match.get("passed", False) and first["display_frames"] != second["display_frames"]
    summary = {"source": "Controller replay in real Godot physics ticks", "runs": rows,
               "identical_trace_bytes": identical, "comparison": match, "passed": passed}
    (output / "comparison.json").write_text(json.dumps(summary, indent=2) + "\n",
                                           encoding="utf-8", newline="\n")
    print(json.dumps(summary))
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(run())
