"""把相同检视机位的 Godot 实拍图拼为等像素对照，并测量原尺寸弹丸的明度。"""

import argparse
import json
from pathlib import Path
from statistics import median

from PIL import Image, ImageDraw, ImageFont


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("--r1", type=Path, help="在首轮和 R2 之间加入 R1 实拍")
    args = parser.parse_args()
    captures = [(args.before, "Before"), (args.after, "R1")]
    if args.r1:
        captures = [(args.before, "Initial"), (args.r1, "R1"), (args.after, "R2")]
    board = Image.new("RGB", (1120, 54 + 267 * len(captures)), "#24272b")
    draw = ImageDraw.Draw(board)
    headings = ImageFont.load_default(size=24)
    labels = ImageFont.load_default(size=18)
    face_samples = {}
    for col, label in enumerate(["Player", "Y", "N"]):
        draw.text((250 + col * 345, 26), label, font=headings, anchor="mm", fill="#ffffff")
    for row, (folder, label) in enumerate(captures):
        with Image.open(folder / "detail.png") as frame:
            if frame.size != (1400, 384):
                raise ValueError("expected the 1400 × 384 Godot inspection crop")
            top = 54 + 267 * row
            draw.text((12, top + 120), label, font=labels, fill="#ffffff")
            for col, x in enumerate([225, 700, 1175]):
                crop = frame.crop((x - 165, 65, x + 165, 319))
                board.paste(crop, (80 + col * 345, top))
            if args.r1:
                # 两个取样窗分别落在相邻面内部，远离棱线和短尾。
                face_samples[label] = {}
                for face, (x, y) in {"upper": (167, 151), "side": (167, 211)}.items():
                    patch = frame.convert("RGB").crop((x - 2, y - 2, x + 3, y + 3))
                    face_samples[label][face] = {
                        "center": [x, y],
                        "median_rgb": [median(channel.tobytes()) for channel in patch.split()],
                    }
    board.save(args.after / ("three-versions.png" if args.r1 else "before-after.png"))
    if face_samples:
        (args.after / "white-facets.json").write_text(
            json.dumps(face_samples, indent=2) + "\n", encoding="utf-8")

    # 取正式相机同一原像素裁片。以每个球投影中心 5 × 5 像素中位数作局部明度参照。
    with Image.open(args.after / "native-crop.png") as native:
        if native.size != (224, 72):
            raise ValueError("expected the 224 × 72 native-scale crop")
        gray = native.convert("L")
        gray.save(args.after / "native-gray.png")
        result = {}
        for label, x in [("Y", 112), ("N", 165)]:
            values = [gray.getpixel((i, j)) for i in range(x - 2, x + 3) for j in range(34, 39)]
            result[label] = {"center_px": [x, 36], "median_luma_8bit": median(values)}
    (args.after / "native-luma.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
