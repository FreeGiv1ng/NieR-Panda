"""Recompute selected mission invariants from the archived, losslessly encoded trace."""
import argparse
from collections import Counter
import gzip
import hashlib
import json
import math
from pathlib import Path


def occupancy(a, b):
    # Integrate by partitioning at all four rectangle edge crossings and classify
    # each interval's midpoint. The runtime instead uses interval clipping.
    cuts = {0.0, 1.0}
    for axis, bounds in [(0, (-6.0, 6.0)), (2, (1.0, 7.0))]:
        dx = b[axis] - a[axis]
        if dx:
            for edge in bounds:
                t = (edge - a[axis]) / dx
                if 0 < t < 1:
                    cuts.add(t)
    total = 0.0
    times = sorted(cuts)
    for lo, hi in zip(times, times[1:]):
        u = (hi + lo) / 2
        x, z = [a[k] + (b[k] - a[k]) * u for k in (0, 2)]
        if -6 <= x <= 6 and 1 <= z <= 7:
            total += hi - lo
    return total


def audit(directory):
    raw = gzip.decompress((directory / "30/trace.jsonl.gz").read_bytes())
    assert raw == gzip.decompress((directory / "144/trace.jsonl.gz").read_bytes())
    states, final, d05 = {}, {}, []
    supply_seconds = nominal = actual = 0.0
    events = Counter()
    ticks = 0
    for line in raw.splitlines():
        row = json.loads(line)
        if "d05_case" in row:
            d05.append(row)
        if "case" not in row:
            for entry in row.get("final_lifecycle", []):
                if "combat" in entry:
                    events[entry["combat"]["type"]] += 1
            continue
        ticks += 1
        label = row["case"]
        if "world_state" in row:
            states[label] = row["world_state"]
        zones = states[label]["zones"]
        r3 = {key.split(".")[1]: [len(zones[key]["remaining"]), zones[key]["infected"]]
              for key in ["R3." + ch for ch in "ABCDES"]}
        final[label] = dict(progress=row["progress"], hp=row["hp"], status=row["status"],
                            terminal_at=row["terminal_at"], integrity=row["integrity"], r3=r3)
        for e in row["events"]:
            if "combat" in e:
                events[e["combat"]["type"]] += 1
            if label == "supply_rect_integral" and e.get("resource", {}).get("kind") == "supply":
                nominal += e["resource"]["nominal"]
                actual += e["resource"]["actual"]
        if label == "supply_rect_integral":
            for segment in row["path"]:
                supply_seconds += (segment["t1"] - segment["t0"]) / 60 * occupancy(segment["from"], segment["to"])
    assert math.isclose(nominal, supply_seconds * 65, abs_tol=0.00003)
    rows = {}
    for index in range(1, 12):
        name = f"{index:02}"
        rows[name] = {}
        for candidate in ["A", "B"]:
            key = f"D04_{candidate}_{name}_rev_"
            f = final[key + "false"]
            assert f == final[key + "true"]
            assert f["progress"] == 20 * sum(f["r3"][key] == [0, False] for key in "ABCDE")
            rows[name][candidate] = f
    deadlines = {key: value for key, value in final.items() if key.startswith("deadline_")}
    for key, value in deadlines.items():
        offset = float(key.split("_")[1])
        assert value["status"] == ("failure" if offset <= 0 else "success")
        assert abs(value["terminal_at"] - (30.0 + min(offset, 0))) < 1e-7
    return dict(steps=ticks, cases=len(final), sha256=hashlib.sha256(raw).hexdigest(), events=events,
                d04=rows, deadlines=deadlines, d05=d05, supply=dict(seconds=supply_seconds,
                recomputed_nominal=supply_seconds * 65, journal_nominal=nominal, journal_actual=actual,
                overflow=nominal-actual))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dual_rate_directory", type=Path)
    parser.add_argument("--out", type=Path, required=True)
    options = parser.parse_args()
    options.out.write_text(json.dumps(audit(options.dual_rate_directory), indent=2) + "\n", encoding="utf8")
