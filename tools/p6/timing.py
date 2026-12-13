"""Recompute frame statistics. Input can be raw CSV or the archived gzip."""
from collections import defaultdict
import csv
import gzip
import json
from pathlib import Path
import sys


def stats(rows):
    intervals = sorted(int(row["us"]) for row in rows)
    total = sum(intervals)
    n = len(rows)
    return dict(n=n, seconds=total/1e6, fps=round(n*1e6/total, 6),
                **{f"p{p}_us": intervals[(n*p-1)//100] for p in (50, 95, 99, 100)},
                gt16670=sum(t > 16670 for t in intervals), gt25000=sum(t > 25000 for t in intervals),
                peak_shots=max(int(r["shots"]) for r in rows),
                max_orphans=max(int(float(r["orphans"])) for r in rows))


def analyze(path):
    with (gzip.open if path.suffix == ".gz" else open)(path, "rt", encoding="utf8") as f:
        rows = list(csv.DictReader(f))
    groups = defaultdict(list)
    transfers = []
    stalls = []
    for i, row in enumerate(rows):
        state, card = row["state"], row["card"]
        groups["all"].append(row)
        groups["card/"+card].append(row)
        if state == "battle":
            groups["battle"].append(row)
            if card == "B":
                groups["boss"].append(row)
                groups["phase/"+row["phase"]].append(row)
                if row["b05"] == "1":
                    groups["B05"].append(row)
        if state in ("extract", "reconstruct"):
            if not i or rows[i-1]["state"] not in ("extract", "reconstruct"):
                transfers.append(dict(start=i+1, origin=card, elapsed_us=0))
            transfers[-1]["destination"] = card
            if i+1 < len(rows):
                transfers[-1]["elapsed_us"] += int(rows[i+1]["us"])
                if rows[i+1]["state"] not in ("extract", "reconstruct"):
                    transfers[-1]["next"] = rows[i+1]["state"]
                    transfers[-1]["suspended"] = rows[i+1]["suspended"]
        if int(row["us"]) > 25000:
            stalls.append(dict(interval=i+1, **row))
    assert len(transfers) == 3 and all("next" in t for t in transfers)
    assert {"phase/1", "phase/2", "phase/3", "B05"} <= groups.keys()
    return dict(groups={k: stats(v) for k, v in groups.items()}, transfers=transfers,
                music_frames=sum(int(r["music"]) for r in rows),
                muted_frames=sum(int(r["muted"]) for r in rows), stalls=stalls)


if __name__ == "__main__":
    print(json.dumps(analyze(Path(sys.argv[1])), indent=2))
