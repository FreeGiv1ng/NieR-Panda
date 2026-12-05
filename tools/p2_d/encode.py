"""Encode the native 60 Hz PNG sequence from capture.gd; build an indexed review reel."""

import argparse
import json
from pathlib import Path
import re
import subprocess
import tempfile

from PIL import Image, ImageDraw, ImageFont


TITLES = {
    "enemy": "Enemy dissolve", "impacts": "Cancel / wall hit / N pass",
    "gate": "Gate unlock", "dash": "CLEANER dash", "dash-slow": "CLEANER dash",
    "spawn": "Safe spawn", "transfer": "Directed transfer", "region": "Region transfer",
    "death": "CLEANER death", "combined": "Concurrent effects + R2 rounds",
    "forward": "Forward", "diagonal": "Diagonal", "strafe": "Independent heading",
    "wall": "Wall-truncated dash", "repeat": "Consecutive dash",
}
REEL = ["enemy", "impacts", "gate", "dash", "dash-slow", "spawn", "transfer",
        "region", "death", "combined", "forward", "diagonal", "strafe", "wall", "repeat"]


def verify_videos(ffmpeg, output, records):
    expected = {r["clip"]: r["frames"] for r in records.values()}
    expected["review"] = sum(expected.values())
    decoded = {}
    for name, count in expected.items():
        result = subprocess.run([ffmpeg, "-v", "error", "-progress", "pipe:1",
                                 "-i", str(output / f"{name}.mp4"), "-map", "0:v:0",
                                 "-vsync", "0", "-f", "null", "-"],
                                capture_output=True, text=True, check=True)
        frames = re.findall(r"^frame=(\d+)$", result.stdout, re.MULTILINE)
        if result.stderr or not frames or int(frames[-1]) != count:
            raise ValueError(f"Decoded frame count or stream error: {name}")
        decoded[name] = count
    (output / "decoded.json").write_text(json.dumps(decoded, indent=2) + "\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--ffmpeg", default="ffmpeg")
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    data = json.loads((args.frames / "capture.json").read_text(encoding="utf-8"))
    records = {r["clip"]: r for r in data}
    if args.verify_only:
        verify_videos(args.ffmpeg, args.output, records)
        return
    codec = ["-c:v", "libx264", "-threads", "4", "-preset", "fast", "-crf", "12",
             "-pix_fmt", "yuv420p", "-map_metadata", "-1", "-movflags", "+faststart"]

    def encode(*options):
        subprocess.run([args.ffmpeg, "-hide_banner", "-loglevel", "error", "-nostdin", "-n",
                        *map(str, options)], check=True)

    first_frame = 0
    with tempfile.TemporaryDirectory() as scratch:
        scratch = Path(scratch)
        segments = []
        for i, name in enumerate(REEL):
            record = records[name]
            folder = args.frames / name
            frames = sorted(folder.glob("*.png"))
            if [p.name for p in frames] != [f"{n:04d}.png" for n in range(record["frames"])]:
                raise ValueError(f"Incomplete capture: {name}")
            with Image.open(frames[0]) as first, Image.open(frames[-1]) as last:
                if first.size != (1920, 1080) or last.size != first.size:
                    raise ValueError(f"Unexpected raster: {name}")
            clip = args.output / f"{name}.mp4"
            encode("-framerate", "60", "-i", folder / "%04d.png", *codec, clip)
            # The separate review copy labels only the outer margin. Each original
            # clip retains the entire Godot framebuffer without this overlay.
            badge = Image.new("RGBA", (425, 80), (32, 38, 38, 238))
            draw = ImageDraw.Draw(badge)
            draw.text((16, 8), f"{i + 1:02}   {TITLES[name]}", fill="#ffffff",
                      font=ImageFont.load_default(23))
            speed = "0.25x   /   position diagnostic" if record["diagnostics"] else "1x   /   real time"
            draw.text((16, 45), speed, fill="#c9d6d0", font=ImageFont.load_default(18))
            label = scratch / f"label-{i}.png"
            badge.save(label)
            segment = scratch / f"segment-{i}.mp4"
            encode("-i", clip, "-i", label, "-filter_complex", "overlay=x=16:y=10",
                   *codec, segment)
            record["review_start_frame"] = first_frame
            first_frame += len(frames)
            segments.append(f"file '{segment.name}'")
        listing = scratch / "segments.txt"
        listing.write_text("\n".join(segments), encoding="ascii")
        encode("-f", "concat", "-safe", "1", "-i", listing, "-c", "copy",
               "-movflags", "+faststart", args.output / "review.mp4")
    (args.output / "index.json").write_text(
        json.dumps([records[n] for n in REEL], indent=2) + "\n", encoding="utf-8")
    verify_videos(args.ffmpeg, args.output, records)


if __name__ == "__main__":
    main()
