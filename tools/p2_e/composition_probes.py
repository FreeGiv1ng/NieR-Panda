"""Measure paired E.5 GPU frames and prepare unscaled crops for visual review."""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

from review_functions import sheet, write_json


THRESHOLD = 24
ROOM_LABELS = {"B":"B", "T1":"T1", "R1":"R1", "R3":"R3", "R5":"R5",
               "H":"修复侧舱", "CP03":"紧凑检查点", "REST":"休整区", "CORE":"战前区"}
PLACEMENTS = ["部署", "参考", "人工"]


def screenshot(raw, name):
    with Image.open(raw / (name + ".png")) as image:
        assert image.size == (1920, 1080)
        return image.convert("RGB")


def differences(a, b):
    red, green, blue = ImageChops.difference(a, b).split()
    greatest = ImageChops.lighter(red, ImageChops.lighter(green, blue))
    return greatest.point(lambda v: 255 if v >= THRESHOLD else 0)


def count(mask):
    return mask.histogram()[255]


def local_box(point, size, dy=0):
    width, height = size
    x = min(max(0, round(point[0] - width / 2)), 1920 - width)
    y = min(max(0, round(point[1] + dy - height / 2)), 1080 - height)
    return x, y, x + width, y + height


def stack(on, off, box, font):
    width = box[2] - box[0]
    height = box[3] - box[1]
    canvas = Image.new("RGB", (width, height * 2 + 46), "#282b2d")
    draw = ImageDraw.Draw(canvas)
    for i, (name, image) in enumerate([("显示", on), ("隐藏同一对象", off)]):
        top = i * (height + 23)
        draw.text((0, top), name, font=font, fill="#b9c8c6")
        canvas.paste(image.crop(box), (0, top + 23))
    return canvas


def occlusion(raw, out, data, font):
    records, panels = {}, {}
    for name, note in data["pairs"].items():
        on = screenshot(raw, name + "-on")
        off = screenshot(raw, name + "-off")
        mask = differences(on, off)
        # The same 268 × 184 window is anchored to the target's projected root in both frames.
        box = local_box(note["px"], (268, 184), 14 if name.startswith("B-") else -12)
        local = count(mask.crop(box))
        records[name] = {**note, "crop_ltrb": box, "rgb8_delta_pixels_local": local,
                         "rgb8_delta_pixels_full": count(mask), "changed_full_bounds": mask.getbbox()}
        if name == "R3-black-sphere":
            label = "R3 · 人工黑球"
        else:
            key, suffix = name.split("-probe")
            label = f"{ROOM_LABELS[key]} · {PLACEMENTS[int(suffix)]}"
        panels[name] = (f"{label}　{local} px", stack(on, off, box, font))
    for filename, rooms in [("occlusion.png", ["B", "T1", "R3", "R5"]),
                            ("function-visibility.png", ["R1", "H", "CP03", "REST", "CORE"])]:
        rows = []
        for room in rooms:
            row = [panels[f"{room}-probe{i}"] for i in range(3)]
            if room == "R3":
                row.append(panels["R3-black-sphere"])
            rows.append(row)
        sheet(out / filename, rows, font)
    return records


def changed_window(mask):
    # Compare sampled windows on a 32-pixel grid. This locates detail changes without
    # rescaling the actual comparison image or treating a few outlying pixels as a focus.
    best, best_box = -1, None
    for y in [*range(0, 1080 - 144, 32), 1080 - 144]:
        for x in range(0, 1920 - 256 + 1, 32):
            box = (x, y, x + 256, y + 144)
            hits = count(mask.crop(box))
            if hits > best:
                best, best_box = hits, box
    bounds = mask.crop(best_box).getbbox()
    left, top, _, _ = best_box
    center = (left + (bounds[0] + bounds[2]) / 2, top + (bounds[1] + bounds[3]) / 2)
    centered = local_box(center, (256, 144))
    return centered, count(mask.crop(centered))


def priority(raw, out, data, font):
    records = {}
    for key, cue in data["priority"].items():
        all_fx = screenshot(raw, key + "-all")
        reduced = screenshot(raw, key + "-reduced")
        mask = differences(all_fx, reduced)
        total = count(mask)
        box, hits = changed_window(mask) if total else (None, 0)
        records[key] = {**cue, "rgb8_delta_pixels_full": total, "changed_full_bounds": mask.getbbox(),
                        "focus_crop_ltrb": box, "rgb8_delta_pixels_local": hits}
    selected = []
    for room, candidates in [("R3", [k for k in records if k.startswith("R3-")]),
                             ("R5", ["R5-priority02", "R5-priority03", "R5-priority04"])]:
        if room == "R3":
            selected.append(max(candidates, key=lambda k: records[k]["rgb8_delta_pixels_local"]))
        else:
            selected.extend(k for k in candidates if records[k]["rgb8_delta_pixels_local"] > 0)
    rows = []
    for key in selected:
        info = records[key]
        box = info["focus_crop_ltrb"]
        if not box:
            continue
        on = screenshot(raw, key + "-all").crop(box)
        off = screenshot(raw, key + "-reduced").crop(box)
        mask = differences(on, off)
        label = f"{info['room']}　{info['t']:.2f} s"
        rows.append([(label + "　完整", on), ("同帧 · 关闭碎片", off),
                     (f"差分 ≥24　{count(mask)} px", mask.convert("RGB"))])
        info["included_in_priority_sheet"] = True
    if not rows:
        raise ValueError("No visible low-priority effect or pollution change in the sampled frames")
    sheet(out / "priority.png", rows, font)
    return records


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("raw", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--font", required=True)
    args = parser.parse_args()
    args.out.mkdir(exist_ok=True, parents=True)
    data = json.loads((args.raw / "stills.json").read_text(encoding="utf-8"))
    assert not data["errors"]
    font = ImageFont.truetype(args.font, 16)
    result = {
        "viewport": [1920, 1080], "renderer": data["renderer"], "device": data["device"],
        "sample_rule": "Count a pixel if the largest absolute RGB8 channel change is >=24. "
                       "Shadows, halos and MSAA are included. Counts are screen signal, not an exposed-body percentage.",
        "occlusion_rule": "The room, walls, source, camera and clock are held fixed. Only the named target is hidden. "
                          "Placement categories distinguish deployment/display, estimated positions and artificial overlaps. "
                          "Left,top,right,bottom crops use exclusive right/bottom bounds and retain native pixels.",
        "priority_rule": "Matched full-frame captures with low-priority fragments and pollution debris visible / omitted. "
                         "The two layers are toggled together. A white difference-mask pixel meets the same threshold.",
        "pairs": occlusion(args.raw, args.out, data, font),
        "priority": priority(args.raw, args.out, data, font),
    }
    write_json(args.out / "probes.json", result)


if __name__ == "__main__":
    main()
