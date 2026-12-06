"""Encode the four E.5 Vulkan frame sequences, then verify the delivered media."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import subprocess

from PIL import Image, ImageChops, ImageFont, ImageStat

from review_functions import crop, sheet, stamp, write_json


FPS = 60
MOMENTS = {
    "R3": [(1.70,(700,365),"A→C 贴地递归"), (2.57,(730,315),"S 直接恢复 A／B／C · A 侧"),
           (4.08,(955,285),"源已停用")],
    "R5": [(1.68,(960,450),"拦截余屑与后续 Y"), (2.53,(957,614),"节点 1/6"),
           (3.51,(937,651),"毁坏 · 供能撤销")],
    "R6": [(1.18,(960,264),"空中保护传输"), (2.18,(1200,380),"N04 与复制源"),
           (3.04,(1177,294),"解保 · 黑色机体")],
    "B": [(1.88,(877,336),"II · 有效保护"), (3.78,(1044,435),"III · 三路锁线"),
          (5.32,(1125,546),"三轮已发 · 九颗 YNY")],
}


def command(args):
    return subprocess.run(args, check=True, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE)


def verify_movie(ffmpeg, dest, frame_count, duration):
    # Frame checksums from an actual complete decode also reveal an accidentally
    # held frame sequence. Downsampling here affects only motion measurement.
    result = command([ffmpeg, "-hide_banner", "-xerror", "-i", str(dest),
                      "-map", "0:v:0", "-vf", "scale=320:180,format=rgb24",
                      "-f", "framemd5", "-"])
    log = result.stderr.decode(errors="replace")
    assert "1920x1080" in log and "60 fps" in log and "mov_text" in log
    timing = re.search(r"Duration: (\d+):(\d+):([\d.]+)", log)
    seconds = int(timing[1])*3600 + int(timing[2])*60 + float(timing[3])
    signatures = [line.rsplit(",",1)[-1].strip() for line in result.stdout.decode().splitlines()
                  if line and not line.startswith("#")]
    changes = sum(a != b for a,b in zip(signatures, signatures[1:]))
    assert len(signatures) == frame_count and abs(duration-seconds) < 0.011
    assert len(set(signatures)) >= frame_count // 4, "insufficient motion in decoded clip"
    return {"decoded_frames":len(signatures), "decoded_duration_seconds":seconds,
            "fps":FPS, "resolution":[1920,1080], "decoder_exit":result.returncode,
            "distinct_rgb320x180_frames":len(set(signatures)), "changed_adjacent_pairs":changes}


def prepare(raw, out, ffmpeg, font):
    manifest=json.loads((raw/"clips.json").read_text(encoding="utf-8"))
    assert not manifest["errors"] and set(manifest["clips"])==set(MOMENTS)
    records, rows = {}, []
    for key, moments in MOMENTS.items():
        source=raw/key
        config=manifest["clips"][key]
        count=config["frames"]
        duration=config["seconds"]
        assert count==round(duration*FPS)
        assert sorted(p.name for p in source.glob("*.jpg")) == [f"{i:04d}.jpg" for i in range(count)]
        cues=config["cue_times"]
        titles=config["cue_titles"]
        assert len(cues)==len(titles) and cues[0]==0 and cues[-1]<duration
        sub=raw/(key+"-e5.srt")
        sub.write_text("\n\n".join(
            f"{i+1}\n{stamp(a)} --> {stamp(b)}\n{key} · {label}"
            for i,(a,b,label) in enumerate(zip(cues,cues[1:]+[duration],titles))
        )+"\n",encoding="utf-8")
        dest=out/(key+".mp4")
        command([ffmpeg,"-v","error","-y","-framerate","60","-start_number","0",
                 "-i",str(source/"%04d.jpg"),"-i",str(sub),"-map","0:v:0","-map","1:s:0",
                 "-c:s","mov_text","-metadata:s:s:0","language=zho","-disposition:s:0","default",
                 "-c:v","libx264","-crf","16","-preset","fast","-pix_fmt","yuv420p",
                 "-movflags","+faststart",str(dest)])
        audit=verify_movie(ffmpeg,dest,count,duration)
        subtitle=command([ffmpeg,"-v","error","-i",str(dest),"-map","0:s:0","-f","srt","-"]).stdout.decode()
        assert all(f"{key} · {title}" in subtitle for title in titles)
        samples,row=[],[]
        for seconds, xy, title in moments:
            i=round(seconds*FPS)
            png=command([ffmpeg,"-v","error","-i",str(dest),"-vf",f"trim=start_frame={i}:end_frame={i+1}",
                         "-frames:v","1","-c:v","png","-f","image2pipe","-"]).stdout
            decoded=Image.open(io.BytesIO(png)).convert("RGB")
            with Image.open(source/f"{i:04d}.jpg") as original:
                mean=ImageStat.Stat(ImageChops.difference(decoded,original.convert("RGB"))).mean
            assert max(mean)<4, (key,i,mean)
            samples.append({"frame":i, "seconds":i/FPS, "title":title,"native_crop_center":xy,
                            "mean_abs_rgb8_difference_vs_gpu_jpeg":mean})
            row.append((f"{key}  {i/FPS:.2f} s   {title}",crop(decoded,xy,(460,224),0)))
        records[key]={**audit,"subtitle_count":len(titles),"samples":samples,
                      "sha256":hashlib.sha256(dest.read_bytes()).hexdigest()}
        print(f"{key}: {count} frames, {duration:.2f}s, {audit['changed_adjacent_pairs']} moving intervals",flush=True)
        rows.append(row)
    sheet(out/"motion.png",rows,font)
    write_json(out/"media.json",{"engine":manifest["engine"],"renderer":manifest["renderer"],
               "capture":"60 Hz externally sampled GPU framebuffer, original JPEG sequence; H.264 with selectable Chinese cue subtitles",
               "clips":records,"total_frames":sum(v["decoded_frames"] for v in records.values()),
               "total_seconds":round(sum(v["decoded_frames"] for v in records.values())/FPS,3)})


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("raw",type=Path)
    parser.add_argument("out",type=Path)
    parser.add_argument("--font",required=True)
    parser.add_argument("--ffmpeg",default="ffmpeg")
    args=parser.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    prepare(args.raw,args.out,args.ffmpeg,ImageFont.truetype(args.font,17))
