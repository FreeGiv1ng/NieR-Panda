"""Run and compare both full journals of the R5 directed contact and deployment suite."""
import argparse
import gzip
import json
from pathlib import Path
import sys
import tempfile

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from tools.p4_c.run_routes import run


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--rates", type=int, nargs="+", default=[30, 144])
    args = parser.parse_args()
    args.project = args.project.resolve()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    rows = []
    for rate in args.rates:
        with tempfile.TemporaryDirectory(prefix="r5-guard-") as name:
            row = run(args, "guard", rate, Path(name), out / str(rate), "res://tools/p4_e/guard_checks.gd")
            rows.append(row)
    traces = [out / str(rate) / "trace.jsonl.gz" for rate in args.rates]
    equal = False
    if len(traces) == 2 and all(path.is_file() for path in traces):
        equal = gzip.decompress(traces[0].read_bytes()) == gzip.decompress(traces[1].read_bytes())
    passed = all(row["passed"] for row in rows) and (len(rows) == 1 or equal)
    report = {"runs": rows, "pair_bytes_equal": equal, "passed": passed}
    (out / "comparison.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf8", newline="\n")
    return int(not passed)


if __name__ == "__main__":
    raise SystemExit(main())
