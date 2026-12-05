"""从 check_projectiles.gd 的 50 张原生像素裁片编码一秒循环，并检查两球间隙。"""

import argparse
import json
from pathlib import Path

from PIL import Image


def measure(frame, empty=None):
    # 取两球中央 3 行。忽略贴近地板色的抗锯齿过渡像素。
    # 橙色和紫色的主色差异可定位球心。初轮彩帧仍可按原口径复测。
    orange, purple = [], []
    pixels = frame.load()
    for row in range(74, 77):
        for x in range(frame.width):
            r, g, b = pixels[x, row]
            if r - g > 45 and r - b > 75:
                orange.append(x)
            if b - g > 22 and b - r > 12:
                purple.append(x)
    if not orange or not purple:
        raise ValueError("one of the two visible bodies is missing")
    sample = {
        "clear_columns": min(purple) - max(orange) - 1,
        "y_center_x": (min(orange) + max(orange)) / 2,
        "n_center_x": (min(purple) + max(purple)) / 2,
    }
    if empty is not None:
        # 在两球中心之间寻找三个采样行均接近空场的最长连续区间。
        # 除暗角与抗锯齿外，新版辉光的可见部分也计入前景。
        left = int(sample["y_center_x"])
        right = int(sample["n_center_x"])
        longest = run = 0
        for x in range(left, right + 1):
            delta = max(
                abs(a - b)
                for row in range(74, 77)
                for a, b in zip(pixels[x, row], empty.getpixel((x, row)))
            )
            run = run + 1 if delta < 8 else 0
            longest = max(longest, run)
        sample["background_columns_delta_lt_8"] = longest
    return sample


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    frames = []
    samples = []
    baseline = args.frames / "empty.png"
    empty = None
    if baseline.is_file():
        with Image.open(baseline) as source:
            empty = source.convert("RGB")
    for index in range(50):
        with Image.open(args.frames / f"motion-{index:02}.png") as source:
            frame = source.convert("RGB")
        if frame.size != (860, 108):
            raise ValueError("expected a 1:1 860 × 108 crop")
        samples.append(measure(frame, empty))
        frames.append(frame.quantize(colors=256, dither=Image.Dither.NONE))

    destination = args.output / "motion.gif"
    frames[0].save(destination, save_all=True, append_images=frames[1:],
                   duration=20, loop=0, optimize=False)
    with Image.open(destination) as encoded:
        if encoded.n_frames != 50 or encoded.info["duration"] != 20:
            raise ValueError("unexpected animation timing")
    gaps = [s["clear_columns"] for s in samples]
    geometry_file = args.frames / "pair-geometry.json"
    if geometry_file.exists():
        geometry = json.loads(geometry_file.read_text(encoding="utf-8"))
    else:
        # Historical P2-C frame sequences predate capture-side geometry metadata.
        geometry = {"spacing": 0.60, "diameter": 0.40}
    surface_gap = geometry["spacing"] - geometry["diameter"]
    report = {
        "seconds": 1, "samples_per_second": 50,
        "world_speed_player_y_n": [16, 5, 5],
        "center_spacing_y_to_n": geometry["spacing"], "geometric_gap": surface_gap,
        "measured_clear_columns_min_max": [min(gaps), max(gaps)],
        "sampled_rows_in_crop": [74, 75, 76],
        "first_sample": samples[0], "last_sample": samples[-1],
        "pixel_measurement_source": "Original RGB frames before GIF quantization"
    }
    if (surface_gap > 0 and min(gaps) <= 0) or any(samples[i]["y_center_x"] <= samples[i - 1]["y_center_x"]
                             for i in range(1, len(samples))):
        raise ValueError("unexpected pair spacing or motion")
    if empty is not None:
        clear = [s["background_columns_delta_lt_8"] for s in samples]
        report["background_columns_delta_lt_8_min_max"] = [min(clear), max(clear)]
        if surface_gap > 0 and min(clear) == 0:
            raise ValueError("no continuous background gap between the two spheres")
    (args.output / "motion.json").write_text(
        json.dumps(report, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
