"""Summarize parent and R01 observations while preserving complete journals."""
import argparse
from collections import Counter
import gzip
import json
from pathlib import Path


def extract(folder):
    counts = Counter()
    decisions = []
    scans = []
    phases = []
    active_scan_ids = set()
    peak_scan = 0
    with gzip.open(folder/"trace.jsonl.gz","rt",encoding="utf8") as stream:
        for line in stream:
            row = json.loads(line)
            kind, data = row["kind"], row["data"]
            if kind in ("key", "button"):
                counts[f"{kind}/{data}"] += 1
            elif kind=="recovery" and data[0] in ("checkpoint_skipped","checkpoint_committed","checkpoint_restored","transfer_arrival","battle_started"):
                decisions.append([row["tick"],*data])
            elif kind=="combat":
                typ = data["type"]
                if typ=="boss_action" and data["module"]=="B05":
                    scans.append({"tick":row["tick"],**data})
                    active_scan_ids.update(data["shots"])
                    peak_scan = max(peak_scan,len(active_scan_ids))
                if typ=="exit":
                    active_scan_ids.discard(data["id"])
                if typ=="boss_phase":
                    phases.append(data)
    outcome = json.loads((folder/"boss.json").read_bytes())
    return dict(inputs=dict(counts),decisions=decisions,scan_rounds=len(scans),
                real_scan_projectiles=sum(len(row["shots"]) for row in scans),
                peak_inflight_scan=peak_scan,scan_releases=scans,phases=phases,
                result=outcome["state"],recoveries=outcome["recoveries"])


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("parent", type=Path)
    p.add_argument("revised", type=Path)
    p.add_argument("report", type=Path)
    args = p.parse_args()
    results = {mode:{name:extract(root/f"{mode}-30") for name,root in
                     (("parent",args.parent),("r01",args.revised))}
               for mode in ("low","capacity","retries")}
    args.report.write_text(json.dumps(results,ensure_ascii=False,indent=2)+"\n",encoding="utf8",newline="\n")
