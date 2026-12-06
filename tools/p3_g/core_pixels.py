"""Measure both four-image comparisons of the native, frozen-size crops."""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageChops


def mask(a, b):
    rgb = ImageChops.difference(a, b).split()
    return ImageChops.lighter(ImageChops.lighter(rgb[0],rgb[1]),rgb[2]).point(
        lambda value: 255 if value >= 8 else 0
    )


def count(image):
    return image.histogram()[255]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--fire", action="store_true")
    args = parser.parse_args()
    directory = args.directory
    report = {}
    for row in json.loads((directory / "results.json").read_bytes())["frames"]:
        key = row["key"]
        images = {}
        for flag in ((2,3,6,7) if args.fire else (1, 2, 3, 5, 6, 7)):
            with Image.open(directory / f"{key}-{flag}.png") as im:
                images[flag] = im.convert("RGB")
        sample = {}
        actors = (("white",2),) if args.fire else (("player", 2), ("hazard", 1))
        for name, absent in actors:
            reference = mask(images[3], images[absent])
            actual = mask(images[7], images[4 + absent])
            total = count(reference)
            visible = count(ImageChops.multiply(actual, reference))
            if not total:
                raise ValueError("empty comparison mask at " + key)
            sample[name] = {"baseline_pixels":total, "visible_pixels":visible,
                            "visible_ratio":visible/total,"occluded_ratio":1-visible/total}
        report[key] = sample
    (directory / "pixels.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    for name, row in report.items():
        print(name, {actor:f"{values['visible_pixels']}/{values['baseline_pixels']}"
                     for actor, values in row.items()})


if __name__ == "__main__":
    main()
