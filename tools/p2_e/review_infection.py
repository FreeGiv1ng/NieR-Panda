"""Assemble native Godot captures and verify the decoded duration of each E.3 clip."""
import argparse
import io
import json
import math
import re
import shutil
import subprocess
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageStat

CAPTIONS = {
    "whole": [(0,0.80,"R2 · 两个独立感染区"), (0.80,1.80,"中点释放 · 同时净化两个锚点")],
    "recursive": [(0,0.80,"R3 · A、B、C 仍感染"), (0.80,1.58,"直接净化 S · A、B、C 同步恢复"),
                  (1.58,2.30,"贴地显示 A → C · D、E 独立")],
    "reinfection": [(0,0.60,"R3 · 活动源 S"), (0.60,1.35,"A 外围恢复 8 格"),
                    (1.35,1.95,"直接净化 A · C 随之恢复"), (1.95,2.50,"B 外围恢复 8 格"),
                    (2.50,3.65,"S 直接再感染 A、B、C"), (3.65,4.85,"净化 S · A、B、C 递归恢复"),
                    (4.85,5.60,"预设再次尝试传播 · 源已停用")]
}


def subtitle_time(seconds):
    millis = round(seconds * 1000)
    return f"00:00:{millis // 1000:02},{millis % 1000:03}"


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def crop_at(image, point, width, height, dy=0):
    x, y = round(point[0]), round(point[1] + dy)
    return image.crop((x - width // 2, y - height // 2, x + (width + 1) // 2, y + (height + 1) // 2))


def sheet(dest, rows, font):
    """Rows of (caption, unscaled RGB crop); no resampling of game pixels."""
    pad, caption_height = 14, 30
    width = max(sum(im.width + pad for _, im in row) + pad for row in rows)
    height = pad + sum(caption_height + max(im.height for _, im in row) + pad for row in rows)
    canvas = Image.new("RGB", (width, height), "#282b2d")
    draw = ImageDraw.Draw(canvas)
    y = pad
    for row in rows:
        x = pad
        for caption, im in row:
            draw.text((x, y), caption, font=font, fill="#f2f0e9")
            canvas.paste(im, (x, y + caption_height))
            x += im.width + pad
        y += caption_height + max(im.height for _, im in row) + pad
    canvas.save(dest)


def floor_pixel(record, x, z):
    """Project a floor point with the recorded +Z camera (no roll or yaw)."""
    pitch = math.radians(-record["pitch_deg"])
    cx, cy, cz = record["camera_xyz"]
    half_height = record["size"][1] / 2
    scale = half_height / math.tan(math.radians(record["vertical_fov"] / 2))
    depth = cy * math.sin(pitch) - (z - cz) * math.cos(pitch)
    up = -cy * math.cos(pitch) - (z - cz) * math.sin(pitch)
    return (record["size"][0]/2 + scale*(x-cx)/depth, half_height - scale*up/depth)


def annotate_network(image, record, dest, font):
    # Separate still for reference. The actual battlefield and videos have no letter labels.
    draw = ImageDraw.Draw(image)
    centers = {"S":(0,-5), "A":(-7,-5), "B":(7,-5), "C":(-7,0), "D":(6,3), "E":(-6,3)}
    if math.dist(floor_pixel(record,0,0),record["origin_px"]) > 0.1:
        raise ValueError("Camera projection does not match Godot reference")
    for key,(x,z) in centers.items():
        px, py = floor_pixel(record,x,z)
        draw.text((px+20, py-26),key,font=font,fill="white",stroke_width=2,stroke_fill="#222425")
    image.save(dest)


def encode(ffmpeg, frames_dir, dest, fps, expected):
    count = len(list(frames_dir.glob("*.png")))
    if count != expected:
        raise ValueError(f"{frames_dir.name}: {count} source frames; expected {expected}")
    cues = CAPTIONS[frames_dir.name]
    srt = frames_dir.parent / (frames_dir.name + ".srt")
    srt.write_text("\n\n".join(f"{i}\n{subtitle_time(t)} --> {subtitle_time(end)}\n{line}"
                               for i,(t,end,line) in enumerate(cues,1))+"\n", encoding="utf-8")
    subprocess.run([ffmpeg, "-v", "error", "-y", "-framerate", str(fps), "-i",
                    str(frames_dir / "%04d.png"), "-i", str(srt), "-map", "0:v:0", "-map", "1:s:0",
                    "-c:s", "mov_text", "-metadata:s:s:0", "language=zho", "-disposition:s:0", "default",
                    "-c:v", "libx264",
                    "-pix_fmt", "yuv420p", "-preset", "fast", "-crf", "17", "-movflags",
                    "+faststart", str(dest)], check=True)
    decoded = subprocess.run([ffmpeg, "-hide_banner", "-xerror", "-i", str(dest),
                              "-f", "null", "-"], capture_output=True, check=True).stderr.decode(errors="replace")
    numbers = re.findall(r"frame=\s*(\d+)", decoded)
    if not numbers or int(numbers[-1]) != count or "1920x1080" not in decoded:
        raise ValueError(decoded[-1800:])
    return {"frames_captured": count, "frames_decoded": int(numbers[-1]), "fps": fps,
            "dimensions": [1920, 1080], "duration_seconds": count / fps,
            "subtitle_track":"switchable Chinese event labels", "preview_cues":cues}


def review_keyframes(ffmpeg, source, dest, record, font):
    cues = [("recursive",75,"1.25 s   S→A、S→B、A→C 的贴地短片"),
            ("reinfection",121,"2.02 s   A、C 已解；B 的外围格刚净化"),
            ("reinfection",154,"2.57 s   S 直接恢复 A、B、C"),
            ("reinfection",301,"5.02 s   净化 S 后尝试传播，A、B、C 保持净化")]
    result, cards = [], []
    for clip, index, label in cues:
        raw = Image.open(source / clip / f"{index:04}.png").convert("RGB")
        data = subprocess.check_output([ffmpeg,"-v","error","-i",str(dest/(clip+".mp4")),"-vf",
                                        f"trim=start_frame={index}:end_frame={index+1}","-frames:v","1","-vcodec","png",
                                        "-f","image2pipe","pipe:1"])
        frame = Image.open(io.BytesIO(data)).convert("RGB")
        mean = ImageStat.Stat(ImageChops.difference(raw,frame)).mean
        if max(mean) > 6:
            raise ValueError(f"{clip} frame {index}: {mean}")
        result.append({"clip":clip,"frame_0_based":index,"mean_abs_RGB8_codec_error":mean})
        cards.append((label,crop_at(raw,floor_pixel(record,0,-2.7),740,296)))
    sheet(dest/"events.png", [[card] for card in cards], font)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("raw", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--font", required=True)
    parser.add_argument("--ffmpeg", default="ffmpeg")
    parser.add_argument("--stills-only", action="store_true")
    args = parser.parse_args()
    source, dest = args.raw, args.out
    dest.mkdir(parents=True, exist_ok=True)
    raster = json.loads((source / "raster.json").read_text(encoding="utf-8"))
    records = raster["images"]
    assert not raster["errors"]
    font = ImageFont.truetype(args.font, 17)

    def image(name):
        return Image.open(source / (name + ".png")).convert("RGB")

    for name in ["templates", "R2", "R3", "B"]:
        shutil.copyfile(source / (name + ".png"), dest / (name + ".png"))
    annotate_network(image("R3"), records["R3"], dest/"network.png", font)
    template_art = image("templates")
    centers = records["templates"]["template_centers_px"]
    cards = [(f"I-{size:02}  ·  {size} 格", crop_at(template_art, point, 296, 218 if size <= 21 else 282))
             for point, size in zip(centers, [5, 13, 21, 29, 37])]
    sheet(dest / "template-cells.png", [cards[:3], cards[3:]], font)
    material_rows, lineup_rows, lineup_pixels = [], [], {}
    for index, room in [(2, "L"), (3, "XL")]:
        materials, shots = [], []
        for k, kind in enumerate(["普通 · 几何噪点", "伤害 · 交叉", "惯性 · 闭合波纹"]):
            name, lineup = f"mat-{index}-{k}", f"line-{index}-{k}"
            at = records[name]["origin_px"]
            material, objects = image(name), image(lineup)
            materials.append((f"{room}   {kind}", crop_at(material, at, 338, 308)))
            shots.append((f"{room}   {kind}", crop_at(objects, records[name]["floor_lineup_px"][2], 254, 94, -9)))
            delta = ImageChops.difference(objects, material)
            positions = records[name]["floor_lineup_px"]
            pixel_counts = []
            for i, point in enumerate(positions):
                left = (positions[i-1][0] + point[0])/2 if i else point[0]-24
                right = (positions[i+1][0] + point[0])/2 if i < 4 else point[0]+24
                box = (round(left),round(point[1])-40,round(right),round(point[1])+14)
                count = sum(n for n, rgb in delta.crop(box).getcolors(30000) if max(rgb) >= 24)
                pixel_counts.append(count)
            if min(pixel_counts) <= 0:
                raise ValueError(f"{lineup}: empty actor contrast crop {pixel_counts}")
            lineup_pixels[lineup] = pixel_counts
        material_rows.append(materials)
        lineup_rows.append(shots)
    sheet(dest / "materials.png", material_rows, font)
    sheet(dest / "entities.png", lineup_rows, font)
    anchor_rows = []
    for idx, state in [(0, "感染"), (1,"净化后")]:
        name = f"anchor-{idx}"
        anchor_rows.append([(f"{state}   {label}", crop_at(image(name), p, 134, 100))
                            for label,p in zip(["通用锚点","活动源 S"],records[name]["anchor_px"])])
    sheet(dest / "anchors.png", anchor_rows, font)
    boundary_rows = []
    labels = ["圆触格边", "覆盖外围格心", "格心在圆周", "覆盖锚点", "R2 同覆盖两锚"]
    for i, text in enumerate(labels):
        row = []
        for prefix, phase in [("before","释放前"), ("pulse","释放后 0.03 s"), ("after","淡出后")]:
            name = f"{prefix}-{i}"
            point = records[name]["mid_R2_px"] if i == 4 else records[name]["origin_px"]
            width = 590 if i == 4 else 254
            row.append((f"{text}  ·  {phase}", crop_at(image(name), point, width, 144)))
        boundary_rows.append(row)
    sheet(dest/"boundary.png", boundary_rows[:4], font)
    sheet(dest/"dual-anchor.png", [[card] for card in boundary_rows[4]], font)
    shutil.copyfile(source/"raster.json", dest/"raster.json")
    media = {"entity_order":["CLEANER","sphere","player shot","Y","N"],
             "lineup_rgb8_max_diff_ge_24_pixels":lineup_pixels,
             "lineup_method":"Same clock and camera with/without actors. Counts use separate non-overlapping screen strips around each projected position and include shadows.",
             "crops":"1 source pixel = 1 output pixel", "clips":{}}
    if not args.stills_only:
        for name, record in raster["clips"].items():
            media["clips"][name] = encode(args.ffmpeg,source/name,dest/(name+".mp4"),raster["fps"],record["frames"])
        media["keyframes"] = review_keyframes(args.ffmpeg, source, dest, records["R3"], font)
    write_json(dest/"media.json",media)


if __name__ == "__main__":
    main()
