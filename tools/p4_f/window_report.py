"""Summarize actual Windows frame intervals and physics samples for a P4-F route."""
import argparse
import csv
import json
import math
from pathlib import Path


def ranks(values):
    values = sorted(values)
    return [values[math.ceil(len(values) * p / 100) - 1] for p in (50, 95, 99, 100)]


def csv_rows(folder, name):
    with (folder / name).open(encoding="utf8", newline="") as handle:
        return list(csv.DictReader(handle))


def report(folder):
    window = json.loads((folder / "window.json").read_bytes())
    assert (window["driver"], window["renderer"], window["msaa"], window["cap"], window["physics_hz"]) == ("vulkan", "forward_plus", 2, 60, 60)
    assert window["display"] == "Windows" and window["size"] == window["texture"] == [1920, 1080]
    rows = csv_rows(folder, "frames-us.csv")
    groups = {"whole": [r for r in rows if int(r["route_tick"]) > window["warmup_steps"]]}
    for card, phase in [("R1", "reconstruct"), ("R4", "reconstruct"), ("R5", "battle"), ("R6", "prepare"),
                        ("R6", "battle"), ("R6", "extract"), ("ACCESS", "reconstruct")]:
        groups[card + "/" + phase] = [r for r in rows if r["card"] == card and r["phase"] == phase]
    # Include one frame on either side of the observed phase change. A draw
    # interval crossing the change may be labelled with its ending phase.
    groups["R6/entry-neighborhood"] = []
    groups["P03/arrival-neighborhood"] = []
    for i, r in enumerate(rows):
        if i == 0 or (r["card"], r["phase"]) == (rows[i-1]["card"], rows[i-1]["phase"]):
            continue
        group = {("R6", "battle"): "R6/entry-neighborhood",
                 ("ACCESS", "reconstruct"): "P03/arrival-neighborhood"}.get((r["card"], r["phase"]))
        if group:
            groups[group].extend(rows[max(0, i-1):i+2])
    stats = {}
    for name, records in groups.items():
        if not records:
            continue
        values = [int(row["interval_us"]) for row in records]
        stats[name] = dict(n=len(values), p50_p95_p99_max_ms=[v / 1000 for v in ranks(values)],
                           longest=max(records, key=lambda r: int(r["interval_us"])),
                           over_16670us=sum(v > 16670 for v in values), over_25ms=sum(v > 25000 for v in values))
    assert stats["whole"]["n"] == window["measured_intervals"]
    assert all(abs(x-window[f"p{k}_ms"])<1e-8 for x,k in zip(stats["whole"]["p50_p95_p99_max_ms"],(50,95,99,100)))
    load = [r for r in csv_rows(folder, "r6-load.csv") if r["phase"] == "battle"]
    combat = {key: ranks([int(row[key]) for row in load]) for key in
              ("enemy_shots", "n_shots", "white_shots", "collision_checks", "combat_us", "view_us", "copies", "required")}
    value = dict(frame_intervals=stats, r6_battle_steps=len(load), r6_p50_p95_p99_max=combat,
                 restores=json.loads((folder / "r4-events.json").read_bytes())["restores"])
    (folder / "summary.json").write_text(json.dumps(value, indent=2) + "\n", "utf8", newline="\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    report(parser.parse_args().folder)
