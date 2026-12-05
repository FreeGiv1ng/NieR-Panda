"""Read full-resolution Godot frames from capture.gd and annotate matching dash samples."""

import argparse
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont


def read_frame(frames, clip, frame, box):
    with Image.open(frames / clip / f"{frame:04d}.png") as image:
        if image.size != (1920, 1080):
            raise ValueError("1080p capture required")
        return image.convert("RGB").crop(box)


def project(x, y, z):
    # P2-B Camera3D transform, vertical FOV and SubViewport used by the capture.
    pitch = math.radians(68)
    dy, dz = y - 33.378619, z - 15.385837
    depth = -dy * math.sin(pitch) - dz * math.cos(pitch)
    up = dy * math.cos(pitch) - dz * math.sin(pitch)
    focal_px = 540 / math.tan(math.radians(34.5 / 2))
    return round(960 + focal_px * x / depth), round(540 - focal_px * up / depth)


def make_sheet(frames, output):
    field = (825, 490, 1081, 548)
    surface = (245, 245, 239)
    ink = "#283234"
    muted = "#526364"
    width, height = 1016, 596
    sheet = Image.new("RGB", (width, height), surface)
    pen = ImageDraw.Draw(sheet)
    heading = ImageFont.load_default(size=24)
    body = ImageFont.load_default(size=16)
    small = ImageFont.load_default(size=14)
    pen.text((22, 14), "CLEANER   /   180 ms data extraction", font=heading, fill=ink)
    pen.text((22, 48), "Horizontal trial   |   20 cells/s   |   36 ms extract  /  108 ms flow  /  36 ms reconstruct",
             font=body, fill=muted)
    samples = [(27, "START"), (28, "EXTRACT"), (30, "FLOW"), (33, "FLOW"),
               (37, "RECONSTRUCT"), (38, "RESTORED")]
    for i, (frame, phase) in enumerate(samples):
        x = 22 + i % 3 * 332
        top = 92 + i // 3 * 225
        elapsed = (frame - 27) / 60
        world_x = -2 + min(0.18, elapsed) * 20
        core_x, core_y = project(world_x, 0.12, 1.4)
        floor_x, floor_y = project(world_x, 0, 1.4)
        pen.text((x, top), f"{elapsed * 1000:.1f} ms   /   {phase}", font=body, fill=ink)
        for j, (clip, index, label) in enumerate([
                ("dash", frame, "1x"), ("dash-slow", frame * 4, "1/4x")]):
            left, y = x + 47, top + 32 + 67 * j
            sheet.paste(read_frame(frames, clip, index, field), (left, y))
            pen.text((x, y + 18), label, font=small, fill=muted)
            if j:
                # Ticks outside the crop mark the diagnostic Center X without covering the body.
                px = left + core_x - field[0]
                pen.line((px, y - 5, px, y - 1), fill=ink, width=1)
                pen.line((px, y + 58, px, y + 62), fill=ink, width=1)
        pen.text((x, top + 170), f"Root   ({floor_x}, {floor_y}) px", font=small, fill=muted)
        pen.text((x + 153, top + 170), f"Center   ({core_x}, {core_y}) px", font=small, fill=muted)
        pen.line((x, top + 201, x + 303, top + 201), fill="#c7cbc6")
    pen.text((22, 534), "Paired 1:1 crops of the same simulation times in the 60 Hz renders. Positions are in the full 1920 x 1080 frame.",
             font=small, fill=ink)
    pen.text((22, 557), "Green ring = diagnostic radius 0.43. Ticks align with Center. Root is on the floor; Center is 0.12 cell above it.",
             font=small, fill=ink)
    sheet.save(output)


def check_death_frames(frames):
    # The death site is empty in the first horizontal dash frame, with identical lighting.
    field = (889, 386, 1036, 510)
    floor = read_frame(frames, "dash", 0, field)
    for index in [25, 36, 49, 64, 72, 114]:
        difference = ImageChops.difference(read_frame(frames, "death", index, field), floor)
        if (index >= 72) != (difference.getbbox() is None):
            raise ValueError(f"unexpected death-site coverage in frame {index}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    make_sheet(args.frames, args.output)
    check_death_frames(args.frames)
