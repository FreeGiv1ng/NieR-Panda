"""Run the P3-E Windows render fixture against a clean public index."""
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

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ["assets", "scenes", "scripts", "tools", "data", "main.tscn", "project.godot"]


def summarize(values):
    values = sorted(values)
    return {"count": len(values), "mean": sum(values) / len(values),
            **{f"p{q}": values[math.ceil(len(values)*q/100)-1] for q in (50, 95, 99)},
            "max": values[-1]}


def write(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf8", newline="\n")


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {}
    with tempfile.TemporaryDirectory(dir=ROOT / "build", prefix="render-e-") as scratch:
        work = Path(scratch)
        project = work / "project"
        project.mkdir()
        paths = subprocess.check_output(["git","ls-files","-z","--",*SOURCES], cwd=ROOT)
        subprocess.run(["git","checkout-index","--stdin","-z","--prefix="+project.as_posix()+"/"],
                       input=paths, cwd=ROOT, check=True)
        write(out/"sources.json", {p: hashlib.sha256((project/p).read_bytes()).hexdigest()
                                   for p in paths.decode().split("\0") if p})
        env = os.environ.copy()
        for key in ("APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME"):
            d = work / key
            d.mkdir()
            env[key] = str(d)
        for label, flags in [
                ("import", ["--headless","--import"]),
                ("window", ["--rendering-driver","vulkan","--resolution","1920x1080",
                            "--script","res://tools/p3_e/window_probe.gd","--",out.as_posix()])]:
            proc = subprocess.run([str(args.godot.resolve()),"--path",str(project),"--log-file",
                                   str(work / "engine.log"),*flags], env=env, capture_output=True, timeout=150)
            log = (proc.stdout+proc.stderr).decode("utf8","replace").replace("\r\n","\n")
            for path in (work,out,ROOT,Path.home()):
                for spelling in (str(path),path.as_posix()):
                    log = re.sub(re.escape(spelling), "<local>", log, flags=re.I)
            log = re.sub(r"\x1b\[[0-9;]*m","",log)
            (out/(label+".log")).write_text(log,encoding="utf8",newline="\n")
            issues = re.findall(r"^.*(?:ERROR:|WARNING:|leaked|still in use at exit).*$",log,re.M)
            report[label] = {"exit":proc.returncode,"issues":issues}
            write(out/"summary.json",report)
            if proc.returncode or issues:
                print(report[label])
                return 1
    with (out/"frames.csv").open(encoding="utf8") as f:
        report["draw_us"] = summarize([int(r["interval_us"]) for r in csv.DictReader(f)])
    with (out/"ticks.csv").open(encoding="utf8") as f:
        rows = list(csv.DictReader(f))
        for col in ("live","combat_us","view_sync_us"):
            report[col] = summarize([int(r[col]) for r in rows])
        changes = [int(row["view_sync_us"]) for last,row in zip(rows,rows[1:]) if row["A"] != last["A"]]
        report["rebuild_sync_us"] = changes
    report["frame_budget_met"] = report["draw_us"]["p95"] <= 16670 and report["draw_us"]["p99"] <= 25000
    write(out/"summary.json",report)
    print(report)
    return 0


if __name__ == "__main__":
    raise SystemExit(run())
