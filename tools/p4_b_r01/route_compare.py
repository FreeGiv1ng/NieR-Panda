"""Compare complete P4-B route journals, including every input and event."""
import argparse
from collections import Counter, defaultdict
import gzip
import hashlib
import json
from pathlib import Path


def read_run(folder):
    raw = gzip.decompress((folder / "trace.jsonl.gz").read_bytes())
    records = {}
    counts = Counter()
    for line in raw.splitlines():
        row = json.loads(line)
        group = (row["tick"], row["kind"])
        key = (*group, counts[group])
        records[key] = (line, row)
        counts[group] += 1
    return records, {"rows": len(records), "bytes": len(raw),
                     "sha256": hashlib.sha256(raw).hexdigest()}


def changed_values(old, new, path):
    if old == new and type(old) is type(new):
        return
    if isinstance(old, dict) and isinstance(new, dict) and old.keys() == new.keys():
        for key in old:
            yield from changed_values(old[key], new[key], f"{path}.{key}")
    elif isinstance(old, list) and isinstance(new, list) and len(old) == len(new):
        for i, (a, b) in enumerate(zip(old, new)):
            yield from changed_values(a, b, f"{path}[{i}]")
    else:
        yield path, old, new


def compare(before, after):
    old, old_hash = read_run(before)
    new, new_hash = read_run(after)
    changed = Counter()
    input_observations = {"held_primary": 0, "changed_while_held": 0,
                          "changed_pointer_outside_1920x1080": 0}
    fields = {}
    phases = defaultdict(Counter)
    phase = None
    same_order = list(old) == list(new)
    for key in new:
        tick, kind, ordinal = key
        line, row = new[key]
        if kind == "step":
            phase = row["data"]["card"] + "/" + row["data"]["phase"]
        if kind == "input" and row["data"][3]:
            input_observations["held_primary"] += 1
        if key not in old or line == old[key][0]:
            continue
        if kind == "input":
            if row["data"][3]:
                input_observations["changed_while_held"] += 1
            if old[key][1]["data"][1] != row["data"][1]:
                x, y = row["data"][1]
                if not (0 <= x < 1920 and 0 <= y < 1080):
                    input_observations["changed_pointer_outside_1920x1080"] += 1
        changed[kind] += 1
        phases[kind][phase] += 1
        changes = list(changed_values(old[key][1], row, kind))
        if not changes:
            changes = [(f"{kind}.serialization", None, None)]
        for path, a, b in changes:
            field = fields.setdefault(path, {"rows": 0, "first_tick": tick, "last_tick": tick})
            field["rows"] += 1
            field["last_tick"] = tick
            if isinstance(a, (int, float)) and isinstance(b, (int, float)):
                delta = abs(b - a)
                if "max_delta" not in field or delta > field["max_delta"]:
                    field.update(max_delta=delta, example=[tick, ordinal, a, b])
    old_result = json.loads((before / "results.json").read_bytes())
    new_result = json.loads((after / "results.json").read_bytes())
    result_fields = [path for path, a, b in changed_values(old_result, new_result, "results")]
    return {"before": old_hash, "after": new_hash, "ordered_tick_kind_ordinal_identical": same_order,
            "removed": sorted(old.keys() - new.keys()), "added": sorted(new.keys() - old.keys()),
            "changed_rows": sum(changed.values()), "changed_by_kind": changed,
            "changed_by_phase": dict(phases), "all_changed_leaf_paths": fields,
            "results_changed_leaf_paths": result_fields, "input_observations": input_observations}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    routes = ["main-30", "main-144", "readback-30", "readback-144", "branches-60"]
    report = {name: compare(args.before / name, args.after / name) for name in routes}
    args.output.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n",
                           encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
