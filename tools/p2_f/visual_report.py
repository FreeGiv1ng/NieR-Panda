"""Calculate projection and pixel diagnostics; encode and fully decode F.1 clips."""
import argparse
import collections
import hashlib
import json
import math
from pathlib import Path
import re
import subprocess

from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/"docs/evidence/p2-f/visual"
RAW = ROOT/"build/f1-visual/raw"

def overlaps(frames):
    runs, longest, summary = {}, {}, []
    for fr in frames:
        hits = set()
        nearest = None
        sizes = collections.defaultdict(list)
        rows = fr["bodies"]
        for i,(a,kind,x,y,rx,ry) in enumerate(rows):
            sizes[kind].append([2*rx,2*ry])
            if kind=="W":
                continue
            for b,k,u,v,s,_ in rows[i+1:]:
                if k=="W":
                    continue
                gap = math.hypot(x-u,y-v)-rx-s
                if gap<=0:
                    hits.add((a,b))
                elif nearest is None or nearest["px"]>gap:
                    nearest={"pair":[a,b],"px":round(gap,2)}
        runs = {p:runs.get(p,0)+1 for p in hits}
        for p,n in runs.items():
            if n>longest.get("frames",0):
                longest={"tracks":list(p),"frames":n,"start_frame":fr["frame"]-n+1,"end_frame":fr["frame"]}
        summary.append({"frame":fr["frame"],"onscreen":fr["counts"],"overlap_pairs":len(hits),
            "min_positive_gap":nearest,"body_width_height_px":{k:{"min":[round(min(row[d] for row in v),2) for d in [0,1]],
            "max":[round(max(row[d] for row in v),2) for d in [0,1]]} for k,v in sizes.items()}})
    return summary,longest

def masks(label):
    bg=Image.open(OUT/f"{label}-0.png").convert("RGB")
    pixels=[]
    for i in [1,2]:
        im=Image.open(OUT/f"{label}-{i}.png").convert("RGB")
        diff=ImageChops.difference(im,bg)
        pixels.append({(x,y) for y in range(im.height) for x in range(im.width) if max(diff.getpixel((x,y)))>=4})
    a,b=pixels
    assert a and b
    common=a&b
    dist=min((x-u)**2+(y-v)**2 for x,y in a for u,v in b)
    return {"first_body_px":len(a),"second_body_px":len(b),"common_silhouette_px":len(common),
            "closest_pixel_centers_px":round(math.sqrt(dist),3),
            "minimum_square_pixel_edge_distance_px":round(min(math.hypot(max(0,abs(x-u)-1),max(0,abs(y-v)-1)) for x,y in a for u,v in b),3)}

def encode(exe,name,info):
    output=OUT/(name+".mp4")
    src=RAW/name
    assert sorted(p.name for p in src.glob("*.jpg"))==[f"{i:04d}.jpg" for i in range(info["frames"])]
    subprocess.run([exe,"-hide_banner","-loglevel","error","-y","-framerate","60","-i",str(src/"%04d.jpg"),
        "-c:v","libx264","-threads","4","-crf","16","-preset","fast","-pix_fmt","yuv420p","-movflags","+faststart",str(output)],check=True)
    dec=subprocess.run([exe,"-hide_banner","-xerror","-i",str(output),"-vf","scale=320:180,format=rgb24","-f","framemd5","-"],capture_output=True,check=True)
    desc=dec.stderr.decode(errors="replace")
    timing=re.search(r"Duration: (\d+):(\d+):([\d.]+)",desc)
    duration=int(timing[1])*3600+int(timing[2])*60+float(timing[3])
    signatures=[l.rsplit(",",1)[-1].strip() for l in dec.stdout.decode().splitlines() if l and not l.startswith("#")]
    assert len(signatures)==info["frames"] and abs(duration-len(signatures)/60)<0.011 and "1920x1080" in desc and "60 fps" in desc
    return {**info,"decoded_frames":len(signatures),"decoded_duration_seconds":duration,"dimensions":[1920,1080],"decoder_exit":dec.returncode,
        "distinct_decoded_frame_checksums_320x180":len(set(signatures)),"sha256":hashlib.sha256(output.read_bytes()).hexdigest()}

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--ffmpeg",required=True)
    opts=parser.parse_args()
    data=json.loads((OUT/"samples.json").read_bytes())
    assert not data["failures"]
    report={"gpu":data["device"],"checks":data["checks"],"load_levels":{},"wall":{},"pairs":{},"media":{}}
    for key,seq in data["loads"].items():
        frames,longest=overlaps(seq)
        totals=[sum(f["onscreen"].values()) for f in frames]
        report["load_levels"][key]={"tracks_in_fixture":len(data["tracks"][key]),"sampled_frames":len(frames),"min_live":min(totals),
            "peak_live":max(totals),"peak_frame":totals.index(max(totals)),"longest_enemy_body_intersection":longest,"frames":frames}
    for key,rows in data["wall"].items():
        longest,run=0,0
        for _,_,count in rows:
            run=run+1 if count==0 else 0
            longest=max(run,longest)
        report["wall"][key]={"sampled":len(rows),"zero_visible_frames":sum(r[2]==0 for r in rows),"longest_zero_run_frames":longest,
            "min_changed_body_px":min(r[2] for r in rows),"max_changed_body_px":max(r[2] for r in rows)}
    for pair in data["pairs"]:
        report["pairs"][pair["name"]]={**pair,**masks(pair["name"])}
    extra=json.loads((OUT/"supplement.json").read_bytes())
    assert not extra["check_failures"]
    for key,clip in (data["clips"]|extra["clips"]).items():
        report["media"][key]=encode(opts.ffmpeg,key,clip)
    (OUT/"diagnostics.json").write_text(json.dumps(report,ensure_ascii=False,separators=(",",":")),encoding="utf-8")
if __name__=="__main__":
    main()
