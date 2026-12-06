"""Independently compare both ordered, decompressed G-I physics journals."""
import argparse
import gzip
import hashlib
import itertools
import json
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("rates_directory", type=Path)
    base = parser.parse_args().rates_directory
    report = {}
    reference = b""
    for rate in (30,144):
        folder = base/str(rate)
        data = gzip.decompress((folder/"trace.jsonl.gz").read_bytes())
        result = json.loads((folder/"results.json").read_bytes())
        rows = [json.loads(line) for line in data.splitlines()]
        if reference and data != reference:
            raise ValueError("ordered G-I trajectories differ")
        reference = data
        if len(rows) != result["physical_steps"] or result["failed"]:
            raise ValueError("incomplete physics trajectory")
        report[str(rate)] = {"frames":result["display_frames"],"physics_steps":len(rows),
                             "assertions":len(result["checks"]),"sha256":hashlib.sha256(data).hexdigest()}
    for radius in (1.2,1.5):
        arena = [row for row in rows if row["case"]=="arena" and row["r"]==radius]
        payments = [e["resource"] for row in arena for e in row["events"]
                    if "resource" in e and e["resource"]["kind"]=="dash"]
        if len(payments)!=4 or not all(row["accepted"] and row["actual"] == -20 for row in payments):
            raise ValueError("missing directional dash payment")
        report[str(radius)] = {"center_gap_min":min(row["gap"] for row in arena),
                               "contact_steps":sum(row["body_contact"] for row in arena),
                               "longest_contact_steps":max(len(list(group)) for touch,group in
                                        itertools.groupby(arena,key=lambda row: row["body_contact"]) if touch),
                               "paid_dashes":[row["time"] for row in payments],
                               "min_hp":min(row["hp"] for row in arena)}
    (base/"comparison.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(report))


if __name__ == "__main__":
    main()
