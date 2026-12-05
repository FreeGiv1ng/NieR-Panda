"""Compare two Godot four-room captures at their original 1080p pixel scale."""

import argparse
import json
import subprocess
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

from compare_rooms import ROOMS, label_crops


def load_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def center_bodies(before, after):
    # The labelled contact sheets contain 100x88 untouched native crops with
    # 150 px row keys and 32 px column headings. Each third row is the centre.
    canvas = Image.new("RGB", (688, 398), "#20231f")
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.load_default(size=15)
    columns = [(after, 3, "Sphere"), (after, 4, "Player"),
               (before, 5, "Y / original"), (after, 5, "Y / R1"),
               (before, 6, "N / original"), (after, 6, "N / R1")]
    for j, (folder, index, label) in enumerate(columns):
        x = 76 + 100 * j
        draw.text((x + 50, 18), label, anchor="mm", font=font)
        with Image.open(folder / "contacts.png") as sheet:
            for i, room in enumerate(ROOMS):
                x0 = 150 + 100 * index
                y0 = 32 + 88 * 3 * i
                y = 34 + 88 * i
                canvas.paste(sheet.crop((x0, y0, x0 + 100, y0 + 88)), (x, y))
                draw.text((16, y + 44), room, anchor="lm", font=font)
    canvas.save(after / "scale.png")


def encode_motion(before, after, ffmpeg):
    # Both source APNGs already contain frame-for-frame native L/XL pairs.
    # Repeat the complete 1.6s timebase three times for video players that stop at EOF.
    with Image.open(before / "motion.png") as old, Image.open(after / "motion.png") as new:
        if old.size != new.size or new.n_frames != 96 or old.n_frames != 96:
            raise ValueError("Mismatched L/XL capture matrices")
        width, height = new.size
        cmd = [ffmpeg, "-hide_banner", "-loglevel", "error", "-n", "-f", "rawvideo",
               "-pix_fmt", "rgb24", "-video_size", f"{width}x{height * 2}", "-framerate", "60",
               "-i", "-", "-an", "-c:v", "libx264", "-crf", "12", "-pix_fmt", "yuv420p",
               "-map_metadata", "-1", "-movflags", "+faststart", str(after / "motion-compare.mp4")]
        font = ImageFont.load_default(size=16)
        with subprocess.Popen(cmd, stdin=subprocess.PIPE) as encoder:
            for _ in range(3):
                for i in range(new.n_frames):
                    old.seek(i)
                    new.seek(i)
                    pair = Image.new("RGB", (width, height * 2))
                    pair.paste(old.convert("RGB"), (0, 0))
                    pair.paste(new.convert("RGB"), (0, height))
                    draw = ImageDraw.Draw(pair)
                    draw.text((64, 6), "Original", font=font)
                    draw.text((64, height + 6), "R1", font=font)
                    encoder.stdin.write(pair.tobytes())
            encoder.stdin.close()
            if encoder.wait():
                raise RuntimeError("Encoding failed")
    decoded = subprocess.run([ffmpeg, "-v", "error", "-i", str(after / "motion-compare.mp4"),
                              "-f", "framemd5", "-"], capture_output=True, text=True, check=True)
    records = [s for s in decoded.stdout.splitlines() if s and not s.startswith("#")]
    if len(records) != 288 or decoded.stderr.strip():
        raise ValueError("Incomplete video decode")


def verify(before, after):
    old = load_json(before / "geometry.json")["rooms"]
    new = load_json(after / "geometry.json")["rooms"]
    old_paths = load_json(before / "motion.json")
    new_paths = load_json(after / "motion.json")
    if old_paths != new_paths:
        raise ValueError("One or more motion samples changed")
    result = {"matched_motion_samples": len(new_paths["samples"]), "rooms": {}}
    for room in ROOMS:
        for k in ("camera", "cells", "clear_xz", "gates", "walls", "reference_camera"):
            if old[room][k] != new[room][k]:
                raise ValueError(f"Unexpected change to {room} {k}")
        report = {}
        for asset, current in new[room]["entities"].items():
            historical = old[room]["entities"][asset]
            name = Path(asset).stem
            if name in ("y", "n"):
                if current["world_xyz"] != historical["world_xyz"]:
                    raise ValueError(f"Unexpected position of {name}")
                report[name] = {"original_wh_px": historical["body_projection_wh_px"],
                                "R1_wh_px": current["body_projection_wh_px"]}
            elif historical != current:
                raise ValueError(f"Unexpected change to {name}")
        result["rooms"][room] = report
    with Image.open(before / "cleaner.png") as old_img, Image.open(after / "cleaner.png") as new_img:
        if ImageChops.difference(old_img.convert("RGB"), new_img.convert("RGB")).getbbox():
            raise ValueError("CLEANER wall controls changed")
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("first_look", type=Path)
    parser.add_argument("capture", type=Path)
    parser.add_argument("review", type=Path)
    parser.add_argument("--ffmpeg", default="ffmpeg")
    args = parser.parse_args()
    center_bodies(args.first_look, args.review)
    label_crops(args.capture / "orb-contacts.png", args.review / "wall-controls.png",
                ["Near Y .20", "Near N .20", "Near Y tan.", "Near N tan.",
                 "Corner Y .20", "Corner N .20", "Corner Y tan.", "Corner N tan."], list(ROOMS))
    result = verify(args.first_look, args.review)
    encode_motion(args.first_look, args.review, args.ffmpeg)
    result["motion_video"] = {"rendered_fps": 60, "cycle_frames": 96, "cycles": 3, "decoded_frames": 288}
    (args.review / "comparison.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
