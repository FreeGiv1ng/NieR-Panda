"""Run each production route in a fresh profile and compare its complete journals."""
import argparse
import gzip
import json
from pathlib import Path
import sys
import tempfile

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "p4_c"))
from run_routes import run


def main(script="res://tools/p4_d/route.gd"):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--godot", required=True)
    p.add_argument("--rates", nargs="+", type=int, default=[30, 144])
    p.add_argument("--modes", nargs="+", default=["suppress", "shield", "budget", "skip_failure"])
    args = p.parse_args()
    args.project = args.project.resolve()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    runs = []
    for mode in args.modes:
        for rate in args.rates:
            with tempfile.TemporaryDirectory() as name:
                for branch in ([mode, "readback"] if mode == "suppress" else [mode]):
                    entry = run(args, branch, rate, Path(name), out / f"{branch}-{rate}",
                                script=script)
                    runs.append(entry)
                    if not entry["passed"]:
                        break
    pairs = {}
    if set(args.rates) == {30, 144}:
        for branch in sorted({r["mode"] for r in runs}):
            journals = [out / f"{branch}-{r}" / "trace.jsonl.gz" for r in [30, 144]]
            pairs[branch] = all(j.is_file() for j in journals) and (
                gzip.decompress(journals[0].read_bytes()) == gzip.decompress(journals[1].read_bytes()))
    passed = all(r["passed"] for r in runs) and all(pairs.values())
    (out / "comparison.json").write_text(json.dumps(dict(runs=runs, exact_bytes_equal=pairs,
        passed=passed), indent=2) + "\n", encoding="utf8", newline="\n")
    return int(not passed)


if __name__ == "__main__":
    raise SystemExit(main())
