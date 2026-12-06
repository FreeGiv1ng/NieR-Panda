"""Make a native-pixel comparison of infection, gate, projectile and warning cues."""
import argparse
import hashlib
import io
import json
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("raw", type=Path, help="Godot E.3 capture directory")
    parser.add_argument("out", type=Path)
    parser.add_argument("--font", required=True, help="CJK TrueType/OpenType font")
    parser.add_argument("--ffmpeg", default="ffmpeg")
    args = parser.parse_args()

    boss_clip_path = "docs/evidence/p2-e/boss/r1/b05.mp4"
    boss_clip = Path(__file__).resolve().parents[2] / boss_clip_path
    clip_bytes = boss_clip.read_bytes()
    sources = {boss_clip_path: hashlib.sha256(clip_bytes).hexdigest()}
    # Post-input seek decodes through the target start time. At 60 fps, 0.9 s is frame 54.
    frame = subprocess.run([args.ffmpeg, "-v", "error", "-xerror", "-i", str(boss_clip),
                            "-ss", "0.9", "-frames:v", "1", "-f", "image2pipe",
                            "-c:v", "png", "pipe:1"], check=True, capture_output=True)
    images = {boss_clip_path: Image.open(io.BytesIO(frame.stdout)).convert("RGB")}
    for name in ["R2.png", "line-2-0.png", "line-2-1.png", "line-2-2.png"]:
        data = (args.raw / name).read_bytes()
        sources[name] = hashlib.sha256(data).hexdigest()
        images[name] = Image.open(io.BytesIO(data)).convert("RGB")
    if any(im.size != (1920, 1080) for im in images.values()):
        raise ValueError("Cue coordinates require 1920 × 1080 source images.")

    sheet = Image.new("RGB", (706, 652), "#25292c")
    draw = ImageDraw.Draw(sheet)
    heading = ImageFont.truetype(args.font, 22)
    label = ImageFont.truetype(args.font, 16)
    draw.text((16, 10), "危险地面、门禁、弹体与路径预警", fill="#f5f3eb", font=heading)
    panels = []

    def panel(name, source, box, xy):
        x, y = xy
        img = images[source].crop(box)
        draw.text((x, y), name, fill="#ebe9df", font=label)
        sheet.paste(img, (x, y + 28))
        panels.append({"label": name, "source": source, "crop_ltrb": box,
                       "sheet_top_left_px": [x, y + 28]})

    panel("伤害感染  ·  每格独立交叉", "R2.png",
          (610, 378, 940, 502), (16, 53))
    panel("门禁  ·  白色门槛上的红斜纹", "R2.png",
          (795, 25, 1125, 149), (360, 53))
    panel("暖橙 Y 弹  ·  与白弹、深冷紫 N 同排", "line-2-1.png",
          (797, 422, 1127, 546), (16, 216))
    panel("B05  ·  橙色单虚线与紫色双虚线", boss_clip_path,
          (795, 536, 1125, 660), (360, 216))
    draw.text((16, 394), "三种感染背景中的低矮碎片与弹丸", fill="#f5f3eb", font=heading)
    for index, material in enumerate(["普通", "伤害", "惯性"]):
        panel(material, f"line-2-{index}.png", (871, 390, 1085, 545),
              (16 + 230 * index, 434))
    draw.text((16, 619), "均为 1080p 实际画面裁片，图中 1 像素对应源画面 1 像素。", fill="#bcbeb9", font=label)

    args.out.mkdir(parents=True, exist_ok=True)
    sheet.save(args.out / "cues.png")
    record = {"size": list(sheet.size), "source_size": [1920, 1080], "resampled": False,
              "sources_sha256": sources, "panels": panels, "b05": {"source_commit":
              "b87d9a6905d10149e7090b3e7ad5e27513a5fe8b", "seconds": 0.9,
              "frame_zero_based": 54, "fps": 60, "source": boss_clip_path}}
    (args.out / "cues.json").write_text(json.dumps(record, indent=2, ensure_ascii=False) + "\n",
                                         encoding="utf-8")


if __name__ == "__main__":
    main()
