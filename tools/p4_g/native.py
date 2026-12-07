"""Measure or film a fresh process continuing a real CP-BOSS in an isolated slot."""
import argparse
import csv
import gzip
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from tools.p4_c.prepare import write


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--record", type=Path, required=True)
    p.add_argument("--godot", required=True)
    p.add_argument("--screens", action="store_true")
    p.add_argument("--ffmpeg")
    p.add_argument("--route-script",default="res://tools/p4_g/route.gd")
    args = p.parse_args()
    out = args.out.resolve()
    profile = out.parent / (out.name+"-profile")
    out.mkdir(parents=True, exist_ok=False)
    record_name = args.record.name.split(".")[0]
    assert re.fullmatch(r"commit-[0-9]{16}", record_name), record_name
    folder = profile/"slot"/record_name
    folder.mkdir(parents=True)
    (folder/"checkpoint.bin").write_bytes(gzip.decompress(args.record.read_bytes()))
    command = [args.godot,"--path",str(args.project.resolve()),"--rendering-driver","vulkan",
               "--rendering-method","forward_plus","--resolution","1920x1080","--max-fps","60"]
    if args.screens:
        command += ["--fixed-fps","60"]
    command += ["--log-file",str(profile/"engine.log"),"--script",args.route_script,"--",
                out.as_posix(),(profile/"slot").as_posix(),"screens" if args.screens else "window","resume"]
    proc = subprocess.run(command,capture_output=True,timeout=400,
                          env=dict(os.environ,APPDATA=str(profile),LOCALAPPDATA=str(profile)))
    log = re.sub(r"\x1b\[[0-9;]*m","",(proc.stdout+proc.stderr).decode("utf8","replace").replace("\r\n","\n"))
    for loc in [out,profile,args.project.resolve(),ROOT,Path.home()]:
        for spelling in (loc.as_posix(),str(loc)):
            log = re.sub(re.escape(spelling),"<local>",log,flags=re.I)
    (out/"engine.log").write_text(log,"utf8",newline="\n")
    assert proc.returncode == 0 and not re.search(r"^(SCRIPT ERROR|ERROR):",log,re.M),log[-1200:]
    report = json.loads((out/"window.json").read_bytes())
    assert report["renderer"]=="forward_plus" and report["size"]==[1920,1080] and report["msaa"]==2
    assert report["final"]["won"] and report["final"]["saved"]
    if args.screens:
        assert report["clips"] and not any(report["images"].values())
        if not args.ffmpeg:
            return
        for phase in (1,2,3):
            frames = [r for r in report["clips"] if r[0]==phase]
            assert len(frames)>20 and not any(r[-1] for r in frames)
            listing = out/f"phase-{phase}.list"
            lines = []
            for i,r in enumerate(frames):
                seconds = frames[i+1][2]-r[2] if i+1<len(frames) else 1/30
                lines += ["file '"+r[3]+"'",f"duration {seconds:.8f}"]
            listing.write_text("\n".join(lines)+"\n","utf8")
            video = out/f"phase-{phase}.mp4"
            subprocess.run([args.ffmpeg,"-v","error","-f","concat","-safe","0","-i",str(listing),
                            "-c:v","libx264","-crf","18","-pix_fmt","yuv420p","-movflags","+faststart",str(video)],check=True)
            subprocess.run([args.ffmpeg,"-v","error","-xerror","-i",str(video),"-f","null","-"],check=True)
    else:
        with (out/"frames-us.csv").open() as f:
            rows = list(csv.DictReader(f))
        battle = [r for r in rows if r["state"]=="battle" and r["card"]=="B"]
        groups = {"whole_battle":battle}
        groups.update({str(phase):[r for r in battle if int(r["phase"])==phase] for phase in (1,2,3)})
        summary = {}
        for name,items in groups.items():
            times = sorted(int(r["interval_us"]) for r in items)
            peaks = {k:max(int(float(r[k])) for r in items) for k in ("enemy_shots","white_shots","pending","live_targets","checks","nodes","orphans")}
            summary[name] = dict(count=len(items),p50_p95_p99_max_ms=[times[math.ceil(len(times)*p/100)-1]/1000 for p in (50,95,99,100)],
                                 over_16670=sum(v>16670 for v in times),over_25000=sum(v>25000 for v in times),
                                 max_concurrent_shots=max(int(r["white_shots"])+int(r["enemy_shots"]) for r in items),
                                 peaks=peaks,longest=max(items,key=lambda r:int(r["interval_us"])))
        write(out/"summary.json",summary)


if __name__ == "__main__":
    main()
