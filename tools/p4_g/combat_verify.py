"""Run both Boss boundary rates and compare inherited fixtures to P4-F-R01."""
import argparse
import gzip
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from tools.p4_f_r01.waves_verify import verify, write


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--only-boss", action="store_true")
    parser.add_argument("--boss-script", default="p4_g/boss_checks")
    args = parser.parse_args()
    rows = [verify(args, f"boss-{hz}", args.boss_script, hz, {}) for hz in (30, 144)]
    if not args.only_boss:
        baseline = ROOT / "docs/evidence/p4-f-r01/waves/checks.json"
        for old in json.loads(baseline.read_bytes()):
            hashes = {f["file"]: f["sha256"] for f in old["files"]}
            rows.append(verify(args, old["case"], old["script"], old["rate"], hashes,
                               old["case"] in {"boundaries", "r01", "r02"}))
    pair = [gzip.decompress((args.out / f"boss-{hz}/trace.jsonl.gz").read_bytes())
            for hz in (30, 144)]
    write(args.out / "checks.json", rows)
    write(args.out / "rates.json", {"all_trace_bytes_equal": pair[0] == pair[1],
                                    "bytes": len(pair[0]), "rows": len(pair[0].splitlines()),
                                    "sha256": hashlib.sha256(pair[0]).hexdigest()})
    if pair[0] != pair[1] or not all(row["ok"] for row in rows):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
