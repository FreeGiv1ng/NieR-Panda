"""Assemble native-resolution F.2 crops and verify every encoded frame."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
ROWS = {
    "function-H-CP03": [
        ("H-144","H-01","待领取"),("H-215","H-01","满血保留"),("H-367","H-01","已消耗"),
        ("CP03-150","CP-03","待确认"),("CP03-221","CP-03","写入失败"),("CP03-372","CP-03","已激活")],
    "R5-guard": [(tag, "Guardian", name) for tag,name in
                 [("R5-010","6/6"),("R5-052","2/6"),("R5-169","拦截后"),("R5-254","受击后 1/6"),
                  ("R5-348","毁坏 0/6"),("R5-433","独立成功样位 3/6"),("R5-493","稳定 3/6")]],
    "R5-supply": [(tag, "CLEANER", name) for tag,name in
                  [("R5-254","区内供能"),("R5-348","毁坏撤销"),("R5-493","成功撤销"),
                   ("R5-supply--5.99","内侧 0.01 格"),("R5-supply--6.00","边界"),("R5-supply--6.01","外侧 0.01 格")]],
    "R3-source": [(tag, target, name) for tag,target,name in
                  [("R3-168","A","A 净化"),("R3-168","A>C","A → C 贴地传输"),("R3-264","A","回染恢复"),
                   ("R3-264","S","活动源"),("R3-382","S","停源"),("R3-412","S","递归后"),
                   ("R3-494","S","再感染无效")]],
    "R4-R6-protection": [(tag, actor, role) for tag in ["R4-083","R4-117","R4-294","R6-082","R6-116","R6-293"]
                        for actor,role in [("S-V01","复制源"),("S-V02","保护核心"),("N01" if tag.startswith("R4") else "S-V01","受保护对象")]],
}


def save_json(dest, data):
    dest.write_text(json.dumps(data, ensure_ascii=False, indent=2)+"\n",encoding="utf-8")


def point(record, actor):
    if actor == "A>C":
        shots = record["network"]["ground_packets"]
        a, c = (record["zones"][k]["pixel"] for k in "AC")
        assert shots
        return ((a[0]+c[0])/2, (a[1]+c[1])/2)
    return (record["actors"].get(actor) or record["zones"][actor])["pixel"]


def crop(source, xy, size):
    x = max(0, min(source.width-size[0], round(xy[0]-size[0]/2)))
    y = max(0, min(source.height-size[1], round(xy[1]-size[1]/2)))
    return source.crop((x,y,x+size[0],y+size[1])), [x,y,*size]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main(raw, dest, ffmpeg, fontfile):
    dest.mkdir(parents=True, exist_ok=True)
    report = json.loads((raw/"events.json").read_text(encoding="utf-8"))
    assert not report["failures"] and all(report["checks"].values())
    shutil.copyfile(raw/"events.json", dest/"events.json")
    manifest = {"crops":{}, "pairs":{}, "clips":{}}
    font = ImageFont.truetype(str(fontfile), 16)
    for sheet, rows in ROWS.items():
        items = []
        for tag,actor,label in rows:
            rec = report["frames"][tag]
            src = raw/(tag+".png" if "supply" in tag else tag+"-g0.png")
            with Image.open(src) as frame:
                tile, rect = crop(frame, point(rec,actor), (270,154))
            items.append((tile, f"{tag}  {label}"))
            manifest["crops"].setdefault(sheet,[]).append({"source":src.name,"actor":actor,"xywh":rect})
        out = Image.new("RGB", (270*3, 184*((len(items)+2)//3)), "#202825")
        draw = ImageDraw.Draw(out)
        for i,(tile,caption) in enumerate(items):
            x, y = 270*(i%3),184*(i//3)
            draw.text((x+6,y+3),caption,font=font,fill="white")
            out.paste(tile,(x,y+30))
        out.save(dest/(sheet+".png"))
    for tag in ["R6-058","R5-254"]:
        for g in range(3):
            shutil.copyfile(raw/f"{tag}-g{g}.png",dest/f"{tag}-g{g}.png")
        for a,b in [(0,1),(1,2)]:
            with Image.open(raw/f"{tag}-g{a}.png") as full, Image.open(raw/f"{tag}-g{b}.png") as red:
                difference=ImageChops.difference(full.convert("RGB"),red.convert("RGB"))
                maximum=ImageChops.lighter(ImageChops.lighter(*difference.split()[:2]),difference.split()[2])
                hist=maximum.histogram()
                manifest["pairs"][f"{tag} {a} → {b}"]={"pixels_with_rgb_delta_gt_8":sum(hist[9:]),"pixel_count":full.width*full.height}
    rec=report["frames"]["H-overlap"]
    center=point(rec,"H-01")
    pair=Image.new("RGB",(540,184),"#202825")
    for i,label in enumerate(["on","off"]):
        with Image.open(raw/f"H-overlap-player-{label}.png") as frame:
            tile, rect=crop(frame,center,(270,154))
            pair.paste(tile,(i*270,30))
            ImageDraw.Draw(pair).text((i*270+6,3),["人工相交 · 玩家显示","同一时刻 · 隐藏玩家"][i],font=font,fill="white")
    pair.save(dest/"H-overlap.png")
    on, off = ("H-overlap-player-" + tag + ".png" for tag in ("on", "off"))
    with Image.open(raw/on) as a, Image.open(raw/off) as b:
        manifest["overlap"] = {"world":rec["actors"]["CLEANER"]["world"], "source_size":list(a.size),
            "rgb_rasters_identical":ImageChops.difference(a.convert("RGB"),b.convert("RGB")).getbbox() is None}
    for name in (on, off):
        shutil.copyfile(raw/name,dest/name)
    for g in [0,2]:
        movie=dest/f"R6-g{g}.mp4"
        subprocess.run([ffmpeg,"-v","error","-y","-framerate","60","-i",str(raw/f"clip{g}"/"%04d.jpg"),
                        "-c:v","libx264","-crf","16","-preset","fast","-pix_fmt","yuv420p","-movflags","+faststart",str(movie)],check=True)
        trial=subprocess.run([ffmpeg,"-hide_banner","-xerror","-i",str(movie),"-map","0:v:0","-vf","scale=320:180,format=rgb24","-f","framemd5","-"],
                             capture_output=True,check=True)
        signatures=[line.split(",")[-1].strip() for line in trial.stdout.decode().splitlines() if line and line[0]!="#"]
        meta=trial.stderr.decode(errors="replace")
        assert len(signatures)==120 and len(set(signatures))>90 and re.search(r"Duration: 00:00:02.00",meta) and "1920x1080" in meta and "60 fps" in meta
        manifest["clips"][movie.name]={"decoded_frames":len(signatures),"unique_downsampled_signatures":len(set(signatures)),
            "seconds":2.0,"fps":60,"resolution":[1920,1080],"sha256":digest(movie),"decoder_exit":trial.returncode}
    manifest["files"] = {s.name:digest(s) for s in sorted(dest.iterdir()) if s.suffix in [".png",".mp4"]}
    save_json(dest/"media.json", manifest)
    print(manifest["pairs"],manifest["clips"])


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("raw",type=Path)
    parser.add_argument("--out",type=Path,default=ROOT/"docs/evidence/p2-f/events")
    parser.add_argument("--ffmpeg",default="ffmpeg")
    parser.add_argument("--font",type=Path,default=Path("C:/Windows/Fonts/msyh.ttc"))
    options=parser.parse_args()
    main(options.raw,options.out,options.ffmpeg,options.font)
