"""Compose the four GPU captures and compare their native pixels with the archived M room."""

import argparse
import json
from collections import Counter
from itertools import groupby
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont


ROOMS = {"S": (15, 13), "M": (21, 17), "L": (25, 21), "XL": (29, 25)}
BASELINE = Path(__file__).resolve().parents[2] / "docs/evidence/p2-b/final/room-closed.png"


def grid_rows(image):
    # Select a flat, unoccupied scanline near each depth, avoiding horizontal grid lines.
    result = []
    for start in (280, 500, 710):
        candidates = []
        for y in range(start, start + 12):
            row = [image.getpixel((x, y)) for x in range(700, 930)]
            fill = Counter(row).most_common(1)[0][0]
            candidates.append((sum(fill), y, fill, row))
        _, y, fill, row = max(candidates)
        # Count distinct vertical grid lines at least 7 red-channel levels below the fill.
        dark = [p[0] <= fill[0] - 7 for p in row]
        edges = [700 + i for i in range(1, len(dark)) if dark[i] and not dark[i - 1]]
        result.append({"y_px": y, "fill_rgb": fill, "grid_edges_x_px": edges})
        if len(edges) < 3:
            raise ValueError(f"Too few grid lines at row {y}")
    return result


def label_crops(source, target, columns, rows):
    # Add keys outside the native crops so a viewer can read the image on its own.
    tile_w, tile_h = 100, 88
    left, top = 150, 32
    font = ImageFont.load_default(size=15)
    with Image.open(source) as crops:
        if crops.size != (tile_w * len(columns), tile_h * len(rows)):
            raise ValueError(f"Unexpected crop matrix size in {source.name}")
        canvas = Image.new("RGB", (left + crops.width, top + crops.height), "#20231f")
        draw = ImageDraw.Draw(canvas)
        canvas.paste(crops.convert("RGB"), (left, top))
        for i, label in enumerate(columns):
            draw.text((left + (i + 0.5) * tile_w, 16), label, anchor="mm", font=font, fill="#f5f2e8")
        for i, label in enumerate(rows):
            draw.text((10, top + (i + 0.5) * tile_h), label, anchor="lm", font=font, fill="#f5f2e8")
        canvas.save(target)


def compare_m_entities(captures):
    def key(row):
        return row["asset"], row["region"], row["yaw_deg"], tuple(round(v, 4) for v in row["root_xyz"])

    samples = json.loads((captures / "samples.json").read_text(encoding="utf-8"))["samples"]
    current = {key(row): row for row in samples if row["room"] == "M"}
    archive = BASELINE.parents[2] / "p2-c/r2/wall/samples.json"
    rows = json.loads(archive.read_text(encoding="utf-8"))["rows"]
    fields = ["projected_body_pixels", "wall_clear_pixels", "contrast_pixels_24"]
    common = [row for row in rows if row["case"] == "historical_or_body_reference" and key(row) in current]
    return {"matched_rows": len(common), "identical_counts": {
        field: sum(row[field] == current[key(row)][field] for row in common) for field in fields}}


def motion_pair(captures, output):
    data = json.loads((captures / "motion.json").read_text(encoding="utf-8"))
    left, top, w, h = data["crop_xywh"]
    count = round(data["period_s"] * data["fps"])
    frames = [Image.new("RGB", (2 * w + 6, h + 28), "#20231f") for _ in range(count)]
    result = {}
    for column, room in enumerate(("L", "XL")):
        records = [r for r in data["samples"] if r["room"] == room]
        if [r["frame"] for r in records] != list(range(count)):
            raise ValueError(f"Incomplete motion frames for {room}")
        gaps = []
        with Image.open(captures / f"empty-{room}.png") as empty:
            floor = empty.convert("RGB").crop((left, top, left + w, top + h))
        for i, row in enumerate(records):
            x0 = column * (w + 6)
            ImageDraw.Draw(frames[i]).text((x0 + 10, 6), room, font=ImageFont.load_default(size=16))
            with Image.open(captures / f"motion-{room}/{i:03}.png") as source:
                crop = source.convert("RGB")
            frames[i].paste(crop, (x0, 28))
            # Count the longest contiguous low-contrast background run between sphere centres.
            y_ball, n_ball = row["centres"][1:]
            scan = round(y_ball["px"][1]) - top
            xs = range(round(y_ball["px"][0]) - left, round(n_ball["px"][0]) - left + 1)
            clear = (max(abs(a - b) for a, b in zip(crop.getpixel((x, scan)), floor.getpixel((x, scan)))) < 24
                     for x in xs)
            gaps.append(max((sum(1 for _ in run) for match, run in groupby(clear) if match), default=0))
        result[room] = {"frames": count, "clear_run_min_max_px_at_delta_below_24": [min(gaps), max(gaps)]}
    # Integer millisecond durations alternate to keep the original timebase over the whole loop.
    durations = [round((i + 1) * 1000 / data["fps"]) - round(i * 1000 / data["fps"]) for i in range(count)]
    target = output / "motion.png"
    frames[0].save(target, save_all=True, append_images=frames[1:], duration=durations, loop=0)
    with Image.open(target) as decoded:
        if decoded.n_frames != count:
            raise ValueError("Incomplete APNG")
        for i, raw in enumerate(frames):
            decoded.seek(i)
            if decoded.info["duration"] != durations[i] or ImageChops.difference(decoded.convert("RGB"), raw).getbbox():
                raise ValueError(f"Animation timing or pixels differ at frame {i}")
    return result


def prepare(captures, output):
    output.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGB", (1560, 982), "#20231f")
    draw = ImageDraw.Draw(sheet)
    title_font = ImageFont.load_default(size=24)
    meta_font = ImageFont.load_default(size=17)
    result = {"scan_x_range_inclusive": [700, 929], "grid_rows": {}}
    result["M_vs_archived_P2C"] = compare_m_entities(captures)
    result["native_motion"] = motion_pair(captures, output)
    for index, (room, (columns, rows)) in enumerate(ROOMS.items()):
        with Image.open(captures / f"overview-{room}.png") as full:
            if full.size != (1920, 1080):
                raise ValueError(f"Unexpected native resolution for {room}")
            x = 8 + (index % 2) * 776
            y = 6 + (index // 2) * 489
            draw.text((x + 8, y + 4), f"{room}    {columns} x {rows}", font=title_font, fill="#f5f2e8")
            draw.text((x + 760, y + 10), f"{columns * rows} cells", anchor="ra", font=meta_font, fill="#c5cabd")
            sheet.paste(full.convert("RGB").resize((768, 432), Image.Resampling.LANCZOS), (x, y + 42))
        with Image.open(captures / f"empty-{room}.png") as empty:
            result["grid_rows"][room] = grid_rows(empty.convert("RGB"))
    sheet.save(output / "comparison.png")
    label_crops(captures / "contact-sheet.png", output / "contacts.png",
                ["CLEANER", "Block", "Cylinder", "Sphere", "Player", "Y", "N"],
                [f"{room}  /  {spot}" for room in ROOMS for spot in ("Centre", "Near", "Near-left")])
    label_crops(captures / "clearance.png", output / "cleaner.png", list(ROOMS),
                ["Near  0°  /  0.43", "Near  0°  /  0.55", "Near  180°  /  0.43",
                 "Near  180°  /  0.55", "Corner  45°  /  0.43", "Corner  45°  /  0.70"])

    with Image.open(captures / "empty-M.png") as empty, Image.open(BASELINE) as archived:
        delta = ImageChops.difference(archived.convert("RGB"), empty.convert("RGB"))
        r, g, b = delta.split()
        histogram = ImageChops.lighter(r, ImageChops.lighter(g, b)).histogram()
        result["empty_M_vs_archived_M"] = {
            "native_pixels": empty.width * empty.height,
            "identical_pixels": histogram[0],
            "max_channel_difference_at_least_8": sum(histogram[8:]),
            "changed_bounds_ltrb_exclusive": delta.getbbox(),
        }
    (output / "raster.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("captures", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    prepare(args.captures, args.output)
