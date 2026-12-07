"""Summarize original per-draw intervals by room and phase using the P3-A nearest rank."""
import argparse
import csv
import json
import math
from pathlib import Path

def analyze(folder):
    window = json.loads((folder/"window.json").read_bytes())
    assert window["size"] == window["texture"] == [1920, 1080]
    assert (window["display"], window["renderer"], window["driver"], window["msaa"],
            window["physics_hz"], window["cap"]) == ("Windows", "forward_plus", "vulkan", 2, 60, 60)
    with (folder/"frames-us.csv").open(encoding="utf8", newline="") as fp:
        frames = list(csv.DictReader(fp))
    groups = {"all": [row for row in frames if int(row["route_tick"]) > window["warmup_steps"]]}
    for card, phase in [("R1","reconstruct"), ("R4","reconstruct"), ("R4","battle"), ("R5","battle")]:
        group = [row for row in frames if (row["card"],row["phase"]) == (card,phase)]
        if group:
            groups[card+"/"+phase] = group
    summary = {}
    for name, rows in groups.items():
        values = sorted(int(r["interval_us"]) for r in rows)
        summary[name] = {"samples": len(rows), **{
            f"p{p}_ms": values[math.ceil(len(values)*p/100)-1] / 1000 for p in [50,95,99,100]},
            "over_16_67_ms": sum(v>16670 for v in values), "over_25_ms": sum(v>25000 for v in values),
            "longest": max(rows,key=lambda r:int(r["interval_us"]))}
    assert all(math.isclose(window[k],summary["all"][k]) for k in ["p50_ms","p95_ms","p99_ms","p100_ms"])
    (folder/"summary.json").write_text(json.dumps(summary, indent=2)+"\n", encoding="utf8",newline="\n")
    return summary

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    print(analyze(parser.parse_args().folder))
