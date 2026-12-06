"""Compare the final regression journals with the reviewed G commit, allowing only checkpoint receipts."""
import argparse
from collections import Counter
import gzip
import hashlib
import json
from pathlib import Path
import subprocess


ROOT = Path(__file__).resolve().parents[2]
BASE = "c7cb3cda34f13ef5b00180cd0f81d6f413374521"
HISTORY = {
    "f-chain": "regression/delivery/f-chain",
    "f-edges": "regression/delivery/f-edges",
    "f-dash": "regression/delivery/f-dash",
    "g-chain": "chain/final",
}


def compare_checkpoint_journal(original, latest, label):
    """Keep every historical field, permitting one reset per actual saved transaction."""
    skipped = Counter()
    receipts = {}
    links = {}
    saves = {}
    sequences = {}
    rows = 0
    for rows, (before, after) in enumerate(zip(original.splitlines(), latest.splitlines(), strict=True), 1):
        row = json.loads(after)
        data = row["data"]
        if row["kind"] == "transaction" and data["name"].endswith(" saved"):
            cp = data["snapshot"]["checkpoint"]
            saves[(data["generation"], cp)] = (data["fingerprint"], data["snapshot"]["energy"])
        if row["kind"] == "recovery" and data["event"] == "checkpoint_committed":
            detail = data["detail"]
            links[(data["generation"], detail["id"])] = (
                detail.pop("fingerprint"), detail.pop("resource_sequence"), data["time"])
        for key in ("history", "events"):
            if key not in data:
                continue
            prior = []
            for event in data[key]:
                if isinstance(event, dict) and "sequence" in event and "balance" in event:
                    generation = event["generation"]
                    if event["sequence"] != sequences.get(generation, 0) + 1:
                        raise ValueError(f"{label}: resource sequence gap at line {rows}")
                    sequences[generation] = event["sequence"]
                    if event["kind"] == "checkpoint_reset":
                        identity = generation, event["checkpoint"]
                        if (identity in receipts or event["accepted"] is not True or event["reason"]
                                or event["target"] != 100 or event["balance"] != event["target"]
                                or not 0 <= event["before"] <= 100 or event["overflow"] != 0
                                or event["actual"] != event["target"] - event["before"]
                                or event["nominal"] != event["actual"]):
                            raise ValueError(f"{label}: invalid checkpoint reset at line {rows}")
                        receipts[identity] = event
                        skipped[generation] += 1
                        continue
                    event["sequence"] -= skipped[generation]
                prior.append(event)
            data[key] = prior
        if json.dumps(row, sort_keys=True) != json.dumps(json.loads(before), sort_keys=True):
            raise ValueError(f"{label} differs at journal line {rows}")
    if saves.keys() != receipts.keys():
        raise ValueError(f"{label}: checkpoint receipts differ from committed snapshots")
    for key, receipt in receipts.items():
        if (receipt["fingerprint"], receipt["target"]) != saves[key]:
            raise ValueError(f"{label}: receipt does not match saved snapshot {key}")
    for key, link in links.items():
        receipt = receipts[key]
        if link != (receipt["fingerprint"], receipt["sequence"], receipt["time"]):
            raise ValueError(f"{label}: commit event does not match receipt {key}")
    return {"identical_gameplay_rows":rows,"new_checkpoint_receipts":sum(skipped.values()),
            "linked_recovery_events":len(links)}


def compare(out, name, rate):
    old_path = f"docs/evidence/p3-g/{HISTORY[name]}/{rate}/trace.jsonl.gz"
    original = gzip.decompress(subprocess.check_output(["git", "show", f"{BASE}:{old_path}"], cwd=ROOT))
    latest = gzip.decompress((out/name/str(rate)/"trace.jsonl.gz").read_bytes())
    comparison = compare_checkpoint_journal(original, latest, f"{name}/{rate}")
    return {"name":name, "rate":rate, "original":old_path, **comparison,
            "original_sha256":hashlib.sha256(original).hexdigest(), "final_sha256":hashlib.sha256(latest).hexdigest()}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("runs", type=Path)
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()
    rows = [compare(args.runs, name, rate) for name in HISTORY for rate in (30,144)]
    args.out.write_text(json.dumps({"base":BASE, "traces":rows}, indent=2)+"\n", encoding="utf-8", newline="\n")
    print("Compared",sum(row["identical_gameplay_rows"] for row in rows),"journal rows")
