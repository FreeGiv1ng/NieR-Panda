"""Measure a complete empty-slot campaign with the original renderer settings."""
import argparse
from collections import defaultdict
import csv
import json
import math
import os
from pathlib import Path
import re
import subprocess
import tempfile


def summarize(rows):
    intervals = sorted(int(r["interval_us"]) for r in rows)
    return {
        "count":len(rows),
        "percentiles_ms":{str(p):intervals[math.ceil(len(rows)*p/100)-1]/1000 for p in (50,95,99,100)},
        "over_16670":sum(t>16670 for t in intervals),
        "over_25000":sum(t>25000 for t in intervals),
        "max_shots":max(int(r["enemy_shots"])+int(r["white_shots"]) for r in rows),
        "peaks":{key:max(int(float(r[key])) for r in rows)
                 for key in ("enemy_shots","white_shots","live_targets","pending","checks","nodes","orphans")},
        "longest":max(rows,key=lambda r:int(r["interval_us"])),
    }


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--route", choices=("all","omit"), default="all")
    args = p.parse_args()
    project, out = args.project.resolve(), args.out.resolve()
    out.mkdir(parents=True)
    with tempfile.TemporaryDirectory(dir=out.parent,prefix="native-profile-") as folder:
        profile = Path(folder)
        command = [str(args.godot),"--path",str(project),"--rendering-driver","vulkan","--rendering-method","forward_plus",
                   "--resolution","1920x1080","--max-fps","60","--log-file",str(profile/"engine.log"),
                   "--script","res://tools/p4_h/route.gd","--",out.as_posix(),(profile/"slot").as_posix(),"window",args.route]
        try:
            proc = subprocess.run(command,capture_output=True,timeout=480,
                                  env=dict(os.environ,APPDATA=folder,LOCALAPPDATA=folder))
            code, output = proc.returncode, proc.stdout+proc.stderr
        except subprocess.TimeoutExpired as exc:
            code, output = 124, (exc.stdout or b"")+(exc.stderr or b"")+b"\nTIMEOUT\n"
        log = re.sub(r"\x1b\[[0-9;]*m","",output.decode("utf8","replace").replace("\r\n","\n"))
        for loc in (project,out,profile,Path.home(),Path(__file__).resolve().parents[2]):
            for spelling in (str(loc),loc.as_posix()):
                log = re.sub(re.escape(spelling),"<local>",log,flags=re.I)
        (out/"engine.log").write_text(log,"utf8",newline="\n")
    assert not code and not re.search(r"^(ERROR|SCRIPT ERROR):",log,re.M), log[-1500:]
    window = json.loads((out/"window.json").read_bytes())
    assert window["size"]==[1920,1080] and window["renderer"]=="forward_plus" and window["msaa"]==2
    assert window["driver"]=="vulkan" and window["physics_hz"]==60
    assert window["final"]==dict(account_open=False,pending=0,saved=True,shots=0,won=True)
    with (out/"frames-us.csv").open(encoding="utf8") as f:
        rows = list(csv.DictReader(f))
    cards, phases, flows = defaultdict(list), defaultdict(list), defaultdict(list)
    for row in rows:
        cards[row["card"]].append(row)
        flows[row["state"]].append(row)
        if row["card"]=="B" and row["state"]=="battle":
            phases[row["phase"]].append(row)
    assert set(phases)=={"1","2","3"} and set(cards)>={"T1","T2","STORY","R1","R2","R3","R4","R5","R6","ACCESS","B"}
    stats = {"all":summarize(rows),"boss":summarize([row for group in phases.values() for row in group]),
             "cards":{key:summarize(items) for key,items in cards.items()},
             "phases":{key:summarize(items) for key,items in phases.items()},
             "flows":{key:summarize(items) for key,items in flows.items()}}
    (out/"summary.json").write_text(json.dumps(stats,indent=2)+"\n","utf8",newline="\n")


if __name__=="__main__":
    main()
