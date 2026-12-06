"""Compare the new traces with the accepted P3-D public evidence."""
import collections
import hashlib
import json
from pathlib import Path
import sys

BASE = Path(__file__).resolve().parents[2] / "p3-d"
HERE = Path(__file__).resolve().parent

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def records(path):
    return [json.loads(line) for line in path.read_bytes().splitlines()]

def compare(abc, d):
    runs = {}
    for fps in ("30", "144"):
        before = BASE / "final" / fps / "trace.jsonl"
        after = d / fps / "trace.jsonl"
        old = records(before)
        new = records(after)
        added = collections.Counter()
        differences = []
        for index, (a, b) in enumerate(zip(old, new)):
            retained = []
            for event in b["events"]:
                kind = event.get("combat", {}).get("type")
                if kind in ("infection_pulse", "mission_terminal"):
                    added[kind] += 1
                else:
                    retained.append(event)
            b["events"] = retained
            if a != b:
                differences.append(index)
        runs[fps] = {
            "baseline_sha256": digest(before), "new_sha256": digest(after),
            "baseline_rows": len(old), "new_rows": len(new),
            "new_event_counts": dict(added), "different_rows_after_filter": differences,
        }
        assert len(old) == len(new) == 502 and not differences
        assert added == {"infection_pulse": 7, "mission_terminal": 2}

    matches = {}
    for name, current, previous in [
        ("dash", d/"dash-30/curves.jsonl", BASE/"final/dash-30/curves.jsonl"),
        ("combat", abc/"combat-30/trace.jsonl", BASE/"regression/combat-30/trace.jsonl"),
        ("move", abc/"motion/30/trace.csv", BASE/"regression/motion/30/trace.csv"),
    ]:
        matches[name] = {"current": digest(current), "baseline": digest(previous)}
        assert matches[name]["current"] == matches[name]["baseline"]
    return {"d_session_by_simulated_fps": runs, "unchanged_files_sha256": matches}

if __name__ == "__main__":
    print(json.dumps(compare(HERE / sys.argv[1], HERE / sys.argv[2]), indent=2))
