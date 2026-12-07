"""Run the two full campaigns and sequential deaths from an actual CP-BOSS binary."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import gzip
import hashlib
import json
from pathlib import Path
import sys
import tempfile

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from tools.p4_c.run_routes import run
from tools.p4_c.prepare import write


def seed(profile, record):
    import re
    match = re.search(r"(\d{16})", record.name)
    if not match:
        raise ValueError("CP-BOSS input name must contain its 16-digit generation")
    path = profile / "slot" / ("commit-" + match[1]) / "checkpoint.bin"
    path.parent.mkdir(parents=True)
    data = record.read_bytes()
    path.write_bytes(gzip.decompress(data) if record.suffix == ".gz" else data)


def equal_pair(a, b):
    with gzip.open(a, "rb") as left, gzip.open(b, "rb") as right:
        while True:
            chunk = left.read(1024 * 1024)
            if chunk != right.read(1024 * 1024): return False
            if not chunk: return True


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--godot", required=True)
    p.add_argument("--modes", nargs="+", default=["low", "capacity", "retries"])
    p.add_argument("--rates", type=int, nargs="+", default=[30, 144])
    p.add_argument("--seed", type=Path)
    p.add_argument("--workers", type=int, default=2)
    p.add_argument("--route-script", default="res://tools/p4_g/route.gd")
    args = p.parse_args()
    args.project = args.project.resolve()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)

    def trial(pair):
        mode, rate = pair
        with tempfile.TemporaryDirectory(dir=out.parent) as path:
            scratch = Path(path)
            if mode in ["retries", "resume", "floors", "floors-local"]:
                origin = "low" if "low" in args.modes else "omit"
                record = args.seed or next((out / f"{origin}-{rate}").glob("cp-*.bin.gz"))
                seed(scratch, record)
            dest = out / f"{mode}-{rate}"
            script = "res://tools/p4_g/floors.gd" if mode in ["floors", "floors-local"] else args.route_script
            row = run(args, mode, rate, scratch, dest, script)
            for binary in [*dest.glob("cp-*.bin"), *dest.glob("completed-*.bin")]:
                data = binary.read_bytes()
                binary.with_suffix(".bin.gz").write_bytes(gzip.compress(data,mtime=0))
                binary.unlink()
                label = "cp_boss_sha256" if binary.name.startswith("cp-") else "completed_sha256"
                row[label] = hashlib.sha256(data).hexdigest()
            return row

    results = []
    seeded = {"resume", "retries", "floors", "floors-local"}
    with ThreadPoolExecutor(max_workers=args.workers) as pool:
        for needs_seed in (False, True):
            pairs = [(m,r) for m in args.modes if (m in seeded) == needs_seed for r in args.rates]
            results.extend(pool.map(trial, pairs))
            if not all(r["passed"] for r in results) and args.seed is None:
                break
    same = {}
    if set(args.rates) == {30,144}:
        for mode in {r["mode"] for r in results}:
            paths = [out/f"{mode}-{rate}"/"trace.jsonl.gz" for rate in (30,144)]
            same[mode] = all(p.is_file() for p in paths) and equal_pair(*paths)
    passed = all(r["passed"] for r in results) and all(same.values()) and len(results)==len(args.rates)*len(args.modes)
    write(out/"comparison.json", dict(runs=results, exact_bytes_equal=same, passed=passed))
    return int(not passed)


if __name__ == "__main__":
    sys.exit(main())
