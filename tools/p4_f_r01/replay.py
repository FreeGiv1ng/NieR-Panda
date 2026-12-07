"""Drive R01 at independent display rates; compare entire physics journals."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import gzip
import json
from pathlib import Path
import sys
import tempfile

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from tools.p4_c.run_routes import run
from tools.p4_c.prepare import write

SCRIPT = "res://tools/p4_f_r01/route.gd"
MODES = ["low", "capacity", "unclaimed", "node_retry", "skip_third", "skip_both", "original", "side_retry"]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--godot", required=True)
    p.add_argument("--modes", nargs="+", default=MODES)
    p.add_argument("--rates", nargs="+", type=int, default=[30, 144])
    args = p.parse_args()
    args.project = args.project.resolve()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)

    def trial(pair):
        mode, rate = pair
        with tempfile.TemporaryDirectory(dir=out.parent) as scratch:
            return run(args, mode, rate, Path(scratch), out/f"{mode}-{rate}", SCRIPT)

    with ThreadPoolExecutor(max_workers=2) as pool:
        rows = list(pool.map(trial, [(m,r) for m in args.modes for r in args.rates]))
    same = {}
    if set(args.rates) == {30, 144}:
        for m in args.modes:
            files = [out/f"{m}-{r}"/"trace.jsonl.gz" for r in (30,144)]
            same[m] = all(f.exists() for f in files) and gzip.decompress(files[0].read_bytes()) == gzip.decompress(files[1].read_bytes())
    passed = all(r["passed"] for r in rows) and all(same.values())
    write(out/"comparison.json", dict(runs=rows, exact_bytes_equal=same, passed=passed))
    return int(not passed)


if __name__ == "__main__":
    sys.exit(main())
