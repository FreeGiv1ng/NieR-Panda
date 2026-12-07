"""Measure the formal Windows route in an isolated 1080p Forward+ window."""
import argparse
import csv
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from tools.p4_c.prepare import write


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--godot", required=True)
    p.add_argument("--mode", choices=("window","screens"), default="window")
    p.add_argument("--route", default="capacity")
    args = p.parse_args()
    out = args.out.resolve()
    profile = out.parent / (out.name + "-profile")
    out.mkdir(parents=True, exist_ok=False)
    profile.mkdir()
    command = [args.godot, "--path", str(args.project.resolve()), "--rendering-driver", "vulkan",
               "--rendering-method", "forward_plus", "--resolution", "1920x1080", "--max-fps", "60",
               "--log-file", str(profile/"engine.log"), "--script", "res://tools/p4_f_r01/route.gd", "--",
               out.as_posix(), (profile/"slot").as_posix(), args.mode, args.route]
    result = subprocess.run(command, capture_output=True, timeout=370,
                            env=dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile)))
    log = re.sub(r"\x1b\[[0-9;]*m","",(result.stdout+result.stderr).decode("utf8","replace").replace("\r\n","\n"))
    for path in (out, profile, args.project.resolve(), Path.home(), Path(__file__).resolve().parents[2]):
        for spelling in (str(path),path.as_posix()):
            log = re.sub(re.escape(spelling),"<local>",log,flags=re.I)
    (out/"engine.log").write_text(log,"utf8",newline="\n")
    if result.returncode or not (out/"window.json").exists():
        return result.returncode or 1
    window = json.loads((out/"window.json").read_bytes())
    assert window["size"] == [1920,1080] and window["msaa"] == 2 and window["renderer"] == "forward_plus"
    if args.mode == "window":
        with (out/"frames-us.csv").open() as f:
            rows = list(csv.DictReader(f))
        groups = {"whole":[r for r in rows if int(r["route_tick"]) > window["warmup_steps"]]}
        for card in ("R5","R5-S","R6"):
            groups[card] = [r for r in rows if r["card"]==card and r["phase"]=="battle"]
        report = {}
        for label, records in groups.items():
            if not records: continue
            values = sorted(int(r["interval_us"]) for r in records)
            report[label] = dict(count=len(values), p50_p95_p99_max_ms=[values[math.ceil(len(values)*p/100)-1]/1000 for p in (50,95,99,100)],
                over_16670us=sum(x>16670 for x in values), over_25ms=sum(x>25000 for x in values),
                longest=max(records,key=lambda r:int(r["interval_us"])))
        assert report["whole"]["count"] == window["measured_intervals"]
        write(out/"summary.json", report)
    return int(bool(re.search(r"^(ERROR|SCRIPT ERROR):",log,re.M)))


if __name__ == "__main__":
    sys.exit(main())
