"""Prepare actual-pixel E.4 comparisons and verify the decoded original-speed evidence."""
import argparse
import hashlib
import io
import json
import re
import shutil
import subprocess
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageStat
from review_infection import floor_pixel


CAPTIONS = {
    "r1": [(0,"三份文件感染"),(.8,"A 外围恢复，文件仍感染"),(1.6,"A 独立净化"),(2.55,"净化 B，同时恢复 C")],
    "repair": [(0,"感染锁定"),(.65,"已净化，上一房未成功"),(1.3,"可以领取"),(2,"满血，保留奖励"),(2.7,"模拟领取修复"),(3.5,"已消耗")],
    "checkpoint": [(0,"待主动确认"),(.65,"明确跳过"),(1.35,"重置为待确认"),(2.05,"模拟写入失败"),(2.75,"再次确认，模拟成功"),(3.55,"已激活")],
    "rest": [(0,"F 感染，容量锁定"),(.70,"文件恢复，扩展解锁"),(1.45,"扩展待领"),(2.25,"容量领取反馈"),(3.1,"扩展已消耗"),(3.7,"检查点激活，P-02 开放"),(4.5,"独立跳过样例，P-02 开放")],
    "r5": [(0,"供能未开，完整度 6"),(.5,"供能有效，CLEANER 在外"),(.95,"中心到达边界"),(1.4,"区域内稳定供能"),(1.85,"逐段降低"),(2.75,"低完整度故障"),(3.35,"节点毁坏，供能撤销"),(4.15,"独立成功样例"),(4.80,"节点稳定，供能撤销")],
    "transport": [(0,"P-03 锁定"),(.6,"R6 成功后开放"),(1.2,"CLEANER 离场抽离"),(1.95,"区域切换示意"),(2.45,"抵达重组"),(3.25,"恢复可见")],
}
STATE_ROWS = [
    ("r1","R1.A",[0,1,2],["文件 · 感染","外围净化","文件恢复"]),
    ("repair","H-01",[0,1,2,3,4,5],["感染锁定","已净化／条件未满足","待领取","满血保留","模拟修复","已消耗"]),
    ("checkpoint","CP-03",[0,1,2,3,4],["待主动确认","明确跳过","模拟写入失败","模拟写入成功","已激活"]),
    ("rest","Capacity",[0,1,2,3,4],["扩展锁定","净化 F 后解锁","待领取","领取扩展","已消耗"]),
    ("r5","R5",[0,4,5,6,7,8,9,10],["完整度 6","5","4","3","2 · 故障","1 · 故障","0 · 毁坏","成功 · 独立样例"]),
    ("transport","P-03",[0,1,2,3,4,5],["锁定","可用","离场","切换","抵达重组","恢复"]),
]


def write_json(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2)+"\n",encoding="utf-8")


def crop(image, xy, size, y_shift=-15):
    w,h=size
    left,top=round(xy[0]-w/2),round(xy[1]+y_shift-h/2)
    return image.crop((left,top,left+w,top+h))


def sheet(path, rows, font):
    gap, cap = 14, 31
    w=max(sum(img.width+gap for _,img in row)+gap for row in rows)
    h=gap+sum(cap+max(img.height for _,img in row)+gap for row in rows)
    canvas=Image.new("RGB",(w,h),"#282b2d")
    draw=ImageDraw.Draw(canvas)
    y=gap
    for row in rows:
        x=gap
        for label,img in row:
            draw.text((x,y+1),label,font=font,fill="#f1efe8")
            canvas.paste(img,(x,y+cap))
            x+=img.width+gap
        y+=cap+max(img.height for _,img in row)+gap
    canvas.save(path)


def stills(raw,out,font):
    data=json.loads((raw/"stills.json").read_text(encoding="utf-8"))
    assert not data["errors"]
    images=data["images"]

    def source(name):
        return Image.open(raw/(name+".png")).convert("RGB")

    def panel(name,entity,size):
        xy=images[name]["entities"][entity]["pixel"]
        return crop(source(name),xy,size)

    full={"gallery":"gallery-00","r1":"r1-00","repair":"repair-02","checkpoint":"checkpoint-00",
          "rest":"rest-02","r5":"r5-03","core":"core-00","transport":"transport-01","occlusion":"occlusion-00"}
    for dest,src in full.items():
        shutil.copyfile(raw/(src+".png"),out/(dest+".png"))
    shutil.copyfile(raw/"controls.png",out/"controls.png")
    entries=[("R1.A","AS-F01　折角文件"),("H-01","AS-F02　修复平台"),("CP-01","AS-F03　快照"),
             ("Capacity","AS-F04　扩展晶体"),("R5","AS-F05　守护节点"),("P-01","AS-F06　区域传输")]
    parts=[(label,panel("gallery-00",key,(216,176))) for key,label in entries]
    sheet(out/"models.png",[parts[:3],parts[3:]],font)
    for exhibit,entity,indices,labels in STATE_ROWS:
        size=(268,220) if exhibit=="repair" else (220,168)
        cards=[(s,panel(f"{exhibit}-{i:02d}",entity,size)) for i,s in zip(indices,labels)]
        if exhibit=="transport":
            for i in (3,4,5):
                name=f"transport-{i:02d}"
                # The player travels to the arrival sample across the diagnostic stage.
                cards[i]=(labels[i],crop(source(name),images[name]["cleaner_px"],(220,168)))
        step=4 if exhibit=="r5" else 3
        sheet(out/(exhibit+"-states.png"),[cards[i:i+step] for i in range(0,len(cards),step)],font)
    # Actual B/C positions are far apart: use simultaneous native crops from the same frame.
    sheet(out/"r1-dependency.png",[[(f"{phase} · {id[-1]}",panel(f"r1-{i:02d}",id,(185,155))) for id in
          ["R1.A","R1.B","R1.C"]] for i,phase in [(0,"初始"),(2,"净化 A"),(3,"净化 B")]],font)
    parts=[]
    for idx,caption in [(0,"未激活"),(1,"区外"),(2,"边界"),(3,"区内供能"),(9,"毁坏后撤销"),(10,"成功后撤销")]:
        name=f"r5-{idx:02d}"
        parts.append((caption,crop(source(name),images[name]["cleaner_px"],(184,125))))
    sheet(out/"supply-states.png",[parts[:3],parts[3:]],font)
    inherited=Path(__file__).resolve().parents[2]/"docs/evidence/p2-e/infection"
    old=json.loads((inherited/"raster.json").read_text(encoding="utf-8"))["images"]["R2"]
    old_im=Image.open(inherited/"R2.png").convert("RGB")
    sheet(out/"ground-comparison.png",[[
        ("R5 · 连续供能区边角",crop(source("r5-03"),images["r5-03"]["r5_far_corner_px"],(286,220),0)),
        ("R2 · I-21 惯性感染",crop(old_im,floor_pixel(old,4,1),(286,220),0))]],font)
    sheet(out/"permission.png",[[(f"{phase} · {key}",panel(f"rest-{i:02d}",key,(198,150)))
         for key in ["CP-02","P-02"]] for i,phase in [(0,"待选择"),(5,"激活"),(6,"明确跳过")]],font)
    records,rows={},[]
    for id,label in [("Rear","Boss 后方"),("Front","Boss 前方"),("Wall","近侧白墙")]:
        row=[]
        for placement,title in [("probe","诊断位"),("control","同资产对照")]:
            key=f"oc-{id}-{placement}"
            xy=data["occlusion_pairs"][key]["root_px"]
            on=crop(source(key+"-on"),xy,(156,120))
            off=crop(source(key+"-off"),xy,(156,120))
            delta=ImageChops.difference(on,off)
            count=sum(n for n,rgb in delta.getcolors(156*120) if max(rgb)>=24)
            records[key]={"count_rgb8_max_delta_ge24":count,**data["occlusion_pairs"][key]}
            row.append((f"{label} · {title}",on))
        rows.append(row)
    sheet(out/"occlusion-pairs.png",rows,font)
    write_json(out/"raster.json",{**data,"occlusion_contrast":records,
        "measurement":"Native 156x120 region, same time with/without the individual file, RGB8 maximum channel difference >=24 including shadows. Boss and walls present in all frames. Control file is offset as recorded."})


def stamp(t):
    ticks=round(t*1000)
    return f"00:00:{ticks//1000:02},{ticks%1000:03}"


def clips(raw,out,ffmpeg,font):
    metadata=json.loads((raw/"clips.json").read_text(encoding="utf-8"))
    assert not metadata["errors"]
    records={}
    rows=[]
    still_data=json.loads((raw/"stills.json").read_text(encoding="utf-8"))["images"]
    # Each column comes from the delivered MP4, after decoding, at a known native frame.
    moments={
        "r1": [(0.90,"R1.A","外围净化"),(1.78,"R1.A","A 恢复"),(2.78,"R1.C","C 随 B 恢复")],
        "repair": [(1.55,"H-01","待领取"),(2.26,"H-01","满血保留"),(3.04,"H-01","修复反馈")],
        "checkpoint": [(0.86,"CP-03","明确跳过"),(2.28,"CP-03","模拟失败"),(3.05,"CP-03","模拟成功")],
        "rest": [(0.96,"Capacity","扩展解锁"),(2.67,"Capacity","汇聚"),(3.43,"Capacity","消耗后")],
        "r5": [(2.88,"R5","低完整度"),(3.72,"R5","毁坏"),(5.12,"R5","独立成功样例")],
        "transport": [(1.56,"P-03","抽离"),(2.20,"middle","传输"),(2.82,"landing","抵达重组")]}
    for key,record in metadata["clips"].items():
        dest=out/(key+".mp4")
        duration=record["seconds"]
        titles=CAPTIONS[key]
        titles=[row for row in titles if row[0]<duration]
        end=[a for a,_ in titles[1:]]+[duration]
        sub=raw/(key+".srt")
        sub.write_text("\n\n".join(f"{i+1}\n{stamp(t)} --> {stamp(until)}\n{label}" for i,((t,label),until) in enumerate(zip(titles,end)))+"\n",encoding="utf-8")
        assert len(list((raw/key).glob("*.png")))==record["frames"]
        cmd=[ffmpeg,"-v","error","-y","-framerate","60","-i",str(raw/key/"%04d.png"),"-i",str(sub),"-map","0:v:0","-map","1:s:0",
             "-c:s","mov_text","-metadata:s:s:0","language=zho","-disposition:s:0","default","-c:v","libx264","-crf","16","-preset","fast","-pix_fmt","yuv420p","-movflags","+faststart",str(dest)]
        subprocess.run(cmd,check=True)
        decode=subprocess.run([ffmpeg,"-hide_banner","-xerror","-i",str(dest),"-map","0:v:0","-f","null","-"],capture_output=True,check=True)
        log=decode.stderr.decode(errors="replace")
        match=re.search(r"Duration: (\d+):(\d+):([\d.]+)",log)
        decoded_seconds=int(match[1])*3600+int(match[2])*60+float(match[3])
        frames=int(re.findall(r"frame=\s*(\d+)",log)[-1])
        assert "1920x1080" in log and "60 fps" in log and frames==record["frames"] and abs(decoded_seconds-duration)<=.011
        samples=[]
        row=[]
        for seconds,entity,title in moments[key]:
            frame=round(seconds*60)
            png=subprocess.check_output([ffmpeg,"-v","error","-i",str(dest),"-vf",f"trim=start_frame={frame}:end_frame={frame+1}","-frames:v","1","-c:v","png","-f","image2pipe","-"])
            img=Image.open(io.BytesIO(png)).convert("RGB")
            original=Image.open(raw/key/("%04d.png"%frame)).convert("RGB")
            mean=ImageStat.Stat(ImageChops.difference(img,original)).mean
            assert max(mean)<4
            samples.append({"frame":frame,"seconds":frame/60,"mean_abs_rgb8_difference_vs_source":mean})
            at=still_data[key+"-00"]["entities"]
            if entity in at:
                xy=at[entity]["pixel"]
            else:
                start=at["P-03"]["pixel"]
                end=still_data["transport-05"]["cleaner_px"]
                xy=end if entity=="landing" else [(a+b)/2 for a,b in zip(start,end)]
            row.append((f"{frame/60:.2f} s   {title}",crop(img,xy,(244,154))))
        rows.append(row)
        records[key]={"decoded_frames":frames,"decoded_duration_seconds":decoded_seconds,"fps":60,"resolution":[1920,1080],"decoder_exit":decode.returncode,
                      "samples":samples,"sha256":hashlib.sha256(dest.read_bytes()).hexdigest()}
    write_json(out/"media.json",{"clips":records,"total_frames":sum(i["decoded_frames"] for i in records.values()),"event_clock_hz":60})
    sheet(out/"motion.png",rows,font)


if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("raw",type=Path)
    p.add_argument("out",type=Path)
    p.add_argument("mode",choices=["stills","clips"])
    p.add_argument("--font")
    p.add_argument("--ffmpeg",default="ffmpeg")
    args=p.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    if args.mode=="stills":
        stills(args.raw,args.out,ImageFont.truetype(args.font,16))
    else:
        clips(args.raw,args.out,args.ffmpeg,ImageFont.truetype(args.font,16))
