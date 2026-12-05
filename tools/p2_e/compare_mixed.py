"""Compare two capture_mixed.gd runs and retain a native-pixel review set."""
import argparse
import hashlib
import itertools
import json
import math
from collections import Counter
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def sample_colour(rgb):
    r, g, b = rgb
    if r > b + 65 and r > g + 25:
        return "y"
    if b > r + 25 and b > g + 45:
        return "n"
    if min(rgb) > 225 and max(rgb) - min(rgb) < 30:
        return "player"
    return "other"


def inspect(folder, data):
    x0, y0, _, _ = data["crop_xywh"]
    diameter = data["orb_world_diameter"]
    expected = data["types"]
    matches = Counter()
    near_pairs = []
    for row in data["samples"]:
        with Image.open(folder / f"{row['tick']:03}.png") as frame:
            for kind, (x, y) in zip(expected, row["screen"], strict=True):
                rgb = frame.getpixel((round(x) - x0, round(y) - y0))[:3]
                matches[kind] += sample_colour(rgb) == kind
        # All enemy bodies share flight height and size. Exclude the white prism.
        enemy_xyz = [p for p, kind in zip(row["world"], expected, strict=True) if kind != "player"]
        near_pairs.append(sum(math.dist(p, q) < diameter for p, q in itertools.combinations(enemy_xyz, 2)))
    with Image.open(folder / "room.png") as visible, Image.open(folder / "no-link.png") as control:
        diff = ImageChops.difference(visible.convert("RGB"), control.convert("RGB"))
        r, g, b = diff.split()
        hist = ImageChops.lighter(r, ImageChops.lighter(g, b)).histogram()
    samples = len(data["samples"])
    return {
        "orb_diameter": diameter,
        "expected_centre_samples": {k: v * samples for k, v in Counter(expected).items()},
        "matching_colour_at_centre": dict(matches),
        "overlapping_enemy_body_pairs_by_tick": near_pairs,
        "tick_21_transfer_submitted": data["samples"][21]["link_fragments"],
        "tick_21_transfer_pixels_delta_at_least_8_of_255": sum(hist[8:]),
        "tick_21_transfer_difference_bounds": diff.getbbox(),
    }


def make_media(before, after, output, count, fps):
    font = ImageFont.load_default(size=18)
    # Keep the entire encounter in the 1080p original, plus a native fan/ring comparison.
    (output / "xl.png").write_bytes((after / "room.png").read_bytes())
    area = (142, 48, 810, 347)
    w, h = area[2] - area[0], area[3] - area[1]
    sheet = Image.new("RGB", (2 * w + 4, 2 * (h + 32)), "#242623")
    draw = ImageDraw.Draw(sheet)
    for i, (title, folder) in enumerate((("P2-C R2", before), ("E.1 R1", after))):
        for j, tick in enumerate((0, 21)):
            pos = (i * (w + 4), j * (h + 32))
            draw.text((pos[0] + 8, pos[1] + 5), f"{title}    {tick/fps:.2f} s", font=font, fill="#faf8f1")
            with Image.open(folder / f"{tick:03}.png") as frame:
                sheet.paste(frame.crop(area), (pos[0], pos[1] + 32))
    sheet.save(output / "comparison.png")
    frames = []
    for tick in range(count):
        with Image.open(after / f"{tick:03}.png") as frame:
            frames.append(frame.convert("RGB"))
    durations = [round((i + 1) * 1000 / fps) - round(i * 1000 / fps) for i in range(count)]
    animation = output / "motion.png"
    frames[0].save(animation, save_all=True, append_images=frames[1:], duration=durations, loop=0)
    with Image.open(animation) as decoded:
        assert decoded.n_frames == count
        for i, frame in enumerate(frames):
            decoded.seek(i)
            assert decoded.info["duration"] == durations[i]
            assert ImageChops.difference(decoded.convert("RGB"), frame).getbbox() is None


def compare(before, after, output):
    old = read_json(before / "capture.json")
    new = read_json(after / "capture.json")
    assert not old["failures"] and not new["failures"]
    assert new["orb_world_diameter"] > old["orb_world_diameter"]
    # Equal centres at every tick imply equal spacing, speed and camera projection.
    for key in new.keys() - {"orb_world_diameter"}:
        assert old[key] == new[key], key
    samples = new["samples"]
    assert len(samples) == 72 and len(new["types"]) == 22
    speeds = []
    for i, kind in enumerate(new["types"]):
        target = 16 if kind == "player" else 5
        for prev, curr in itertools.pairwise(samples):
            speed = math.dist(prev["world"][i], curr["world"][i]) * new["fps"]
            speeds.append(abs(speed - target))
    assert max(speeds) < 0.001
    digest = hashlib.sha256(json.dumps(samples, separators=(",", ":"), sort_keys=True).encode()).hexdigest()
    result = {key: new[key] for key in ("engine", "driver", "renderer", "device", "viewport", "camera_xyz", "pitch", "fov", "fps", "crop_xywh")}
    result.update({"old_asset_commit": "88aedfc13d9c575946beecfa29f545acfca1da6e",
                   "frames_per_version": len(samples), "shot_types_in_order": new["types"],
                   "identical_world_screen_effect_samples_sha256": digest,
                   "max_abs_speed_error_units_per_s_excluding_clip_reset": max(speeds),
                   "before": inspect(before, old), "after": inspect(after, new)})
    output.mkdir(parents=True, exist_ok=True)
    make_media(before, after, output, len(samples), new["fps"])
    (output / "check.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("before", "after", "output"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    compare(args.before, args.after, args.output)
