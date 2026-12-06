"""Measure P3-G R3 at 1920x1080 in six separate Windows Godot runs."""
import argparse
from collections import Counter
import csv
import gzip
import json
import math
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def stats(values):
    ordered = sorted(values)
    return {"count":len(ordered), "mean":sum(ordered)/len(ordered),
            **{f"p{q}":ordered[math.ceil(len(ordered)*q/100)-1] for q in (50,95,99)}, "max":ordered[-1]}


def save(path, value):
    path.write_text(json.dumps(value,indent=2,ensure_ascii=False)+"\n", encoding="utf8", newline="\n")


def analyze(folder, vsync):
    result = json.loads((folder/"result.json").read_bytes())
    frames = list(csv.DictReader((folder/"frames.csv").open(encoding="utf8")))
    ticks = list(csv.DictReader((folder/"ticks.csv").open(encoding="utf8")))
    e = json.loads((folder/"events.json").read_bytes())
    ledger = json.loads((folder/"ledger.json").read_bytes())
    intervals = [int(r["interval_us"]) for r in frames]
    assert all(v>0 for v in intervals)
    assert all(int(b["end_us"])-int(a["end_us"])==int(b["interval_us"]) for a,b in zip(frames,frames[1:]))
    draw = stats(intervals)
    counts = Counter(x["type"] for x in e)
    parts = Counter(x["target"]+"/"+x["part"] for x in e if x["type"]=="target_hit")
    cols = ("live","speed","geometry_queries","graze_queries","parts_queries","parts_us","combat_us","view_us")
    sampled = {col:stats([float(row[col]) for row in ticks]) for col in cols}
    changed = [int(b["view_us"]) for a,b in zip(ticks,ticks[1:]) if a["revision"]!=b["revision"]]
    checks = {"D02_mode":result["config"]["vsync_mode"]==int(vsync) and not result["errors"],
              "motion":sampled["speed"]["p50"]>1, "mixed":counts["cancel"]>0 and counts["graze_reward"]>0,
              "infection_and_mission":counts["pulse"]>0 and counts["reinfection"]>0 and bool(changed),
              "black_white_contacts":len({k.split("/")[0] for k in parts})>=2 and
                    {k.split("/")[1] for k in parts}=={"black","white"},
              "account":all(abs(r["balance"]-r["before"]-r["actual"])<1e-8 for r in ledger)}
    for a,b in zip(ledger,ledger[1:]):
        checks["account"] &= a["sequence"]+1==b["sequence"] and abs(a["balance"]-b["before"])<1e-8
    report = {"config":result["config"], "fps":1e6/draw["mean"], "draw_us":draw,
              "over_16670_us":sum(x>16670 for x in intervals), "over_25000_us":sum(x>25000 for x in intervals),
              "within_D02_p95_p99":draw["p95"]<=16670 and draw["p99"]<=25000, "checks":checks,
              "ticks":sampled,"grid_change_view_us":changed,"event_counts":counts,"part_hits":parts,
              "ledger_kinds":Counter(x["kind"] for x in ledger),"releases":result["releases"]}
    if (folder/"stages.csv").is_file():
        rows = list(csv.DictReader((folder/"stages.csv").open(encoding="utf8")))
        assert len(rows)==len(intervals)
        segments = []
        for i,row in enumerate(rows):
            t = [int(row[key]) for key in ("prev_post_draw_us","process_us","pre_draw_us","post_draw_us")]
            assert t==sorted(t) and t[-1]-t[0]==intervals[i]
            segments.append([t[1]-t[0],t[2]-t[1],t[3]-t[2]])
        report["frame_segments_us"]={}
        for name,ids in [("all",list(range(len(intervals)))),("over_budget",[i for i,n in enumerate(intervals) if n>16670]),
                         ("within_budget",[i for i,n in enumerate(intervals) if n<=16670])]:
            if ids:
                report["frame_segments_us"][name]={k:stats([segments[i][j] for i in ids]) for j,k in enumerate(
                        ["previous_post_to_process","process_to_pre_draw","pre_to_post_draw"])}
    for name in ("ledger.json","events.json"):
        path = folder/name
        compressed = gzip.compress(path.read_bytes(),mtime=0)
        assert gzip.decompress(compressed)==path.read_bytes()
        (folder/(name+".gz")).write_bytes(compressed)
        path.unlink()
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project",type=Path,required=True,help="Imported clean project prepared by p3_f/regression.py")
    parser.add_argument("--godot",type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--recheck",action="store_true",help="Repeat mixed capped at 60, then sample VSync at the display refresh")
    args = parser.parse_args()
    out,project = args.out.resolve(),args.project.resolve()
    out.mkdir(parents=True,exist_ok=False)
    report = {}
    with tempfile.TemporaryDirectory(dir=ROOT/"build",prefix="g-load-") as temporary:
        base = Path(temporary)
        env = os.environ.copy()
        for key in ("APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME"):
            dest = base/key
            dest.mkdir()
            env[key] = str(dest)
        settings = [(tier,cap,False) for tier in range(3) for cap in (0,60)]
        if args.recheck:
            settings = [(1,60,False),(1,0,True)]
        for tier,cap,vsync in settings:
            load = ("reference","mixed","excess")[tier]
            label = f"{load}-cap{cap}" + ("-vsync" if vsync else "")
            folder = out/label
            folder.mkdir()
            cmd = [str(args.godot.resolve()),"--path",str(project),"--log-file",str(base/"godot.log"),
                   "--rendering-driver","vulkan","--resolution","1920x1080"]
            if not vsync:
                cmd.append("--disable-vsync")
            cmd += ["--script","res://tools/p3_g/bench.gd","--",folder.as_posix(),str(tier),str(cap)]
            if args.recheck:
                cmd.append("split")
            proc = subprocess.run(cmd,capture_output=True,env=env,timeout=90)
            log = re.sub(r"\x1b\[[0-9;]*m","",(proc.stdout+proc.stderr).decode("utf8","replace").replace("\r\n","\n"))
            for path in (project,out,base,ROOT,Path.home()):
                for form in (str(path),path.as_posix()):
                    log = re.sub(re.escape(form),"<local>",log,flags=re.I)
            (folder/"engine.log").write_text(log,encoding="utf8",newline="\n")
            if proc.returncode or re.search(r"^(?:SCRIPT ERROR|ERROR|WARNING):",log,re.M):
                raise RuntimeError(label+" engine failure")
            report[label] = analyze(folder, vsync)
            save(out/"summary.json", report)
            print(label,report[label]["draw_us"],report[label]["checks"],flush=True)
    return int(not all(all(r["checks"].values()) for r in report.values()))


if __name__ == "__main__":
    raise SystemExit(main())
