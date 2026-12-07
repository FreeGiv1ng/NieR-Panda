"""Compare every archived route record with its fixed P4-F counterpart."""
from collections import Counter
import gzip
import json
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from tools.p4_c.prepare import digest, write

ROOT = Path(__file__).resolve().parents[2] / "docs/evidence"


def indexed(path):
    counts = Counter()
    rows = {}
    with gzip.open(path, "rb") as f:
        for line in f:
            row = json.loads(line)
            key = (row["tick"], row["kind"])
            counts[key] += 1
            rows[(*key, counts[key])] = line
    return rows


def compare(old, new):
    left = indexed(old)
    right = indexed(new)
    groups = {}
    for key in sorted(left.keys() | right.keys()):
        a, b = left.get(key), right.get(key)
        group = groups.setdefault(key[1], {"same_bytes":0, "old_only":0, "new_only":0, "different":0, "fields":{}})
        if a == b:
            group["same_bytes"] += 1
            continue
        if a is None or b is None:
            group["new_only" if a is None else "old_only"] += 1
            continue
        group["different"] += 1
        x, y = json.loads(a)["data"], json.loads(b)["data"]
        if isinstance(x,dict) and isinstance(y,dict):
            fields = [k for k in sorted(x.keys() | y.keys()) if k not in x or k not in y or x[k]!=y[k]]
        elif isinstance(x,list) and isinstance(y,list):
            fields = [str(i) for i in range(max(len(x),len(y))) if i>=len(x) or i>=len(y) or x[i]!=y[i]]
        else:
            fields = ["value"]
        if not fields:
            fields = ["encoding"]
        for field in fields:
            v = group["fields"].setdefault(field, {"first_tick":key[0],"occurrences":0})
            v["occurrences"] += 1
    return groups


def main():
    current = ROOT/"p4-f-r01/routes"
    old = ROOT/"p4-f/routes"
    for mode in ("low", "capacity", "node_retry", "original", "skip_both", "skip_third"):
        name = mode+"-30/trace.jsonl.gz"
        write(current/"baseline-diff"/(mode+".json"), compare(old/name,current/name))
    metrics = {}
    for run in sorted(current.glob("*-30")):
        raw = gzip.decompress((run/"trace.jsonl.gz").read_bytes())
        second = gzip.decompress((current/(run.name[:-2]+"144")/"trace.jsonl.gz").read_bytes())
        assert raw == second, run.name
        selected = []
        for line in raw.splitlines():
            event = json.loads(line)
            kind = event["kind"]
            if kind in ("wave_result","r6_result","guard_end"):
                selected.append(event)
            elif kind == "decision":
                data = event["data"]
                selected.append({"tick":event["tick"], "kind":kind,
                                 "data":{k:data[k] for k in ("id","before","after")} |
                                 {"new_checkpoint":data["new"]["snapshot"]["checkpoint"]}})
        metrics[run.name[:-3]] = dict(lines=raw.count(b"\n"), bytes=len(raw), sha256=digest(raw), milestones=selected)
    write(current/"milestones.json", metrics)


if __name__ == "__main__":
    main()
