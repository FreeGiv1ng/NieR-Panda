"""Run formal input routes with independent profiles and compare complete journals."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import gzip
import json
from pathlib import Path
import sys
import tempfile

sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parents[2]))
from tools.p4_c.run_routes import run

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project",type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--godot",required=True)
    parser.add_argument("--rates",nargs="+",type=int,default=[30,144])
    parser.add_argument("--modes",nargs="+",default=["five_kill","eight_kill","five_intercept","eight_intercept",
                        "five_mixed","eight_mixed","node_retry","skip_death"])
    args=parser.parse_args()
    args.project=args.project.resolve()
    folder=args.out.resolve()
    folder.mkdir(parents=True,exist_ok=False)
    def trial(pair):
        mode,rate=pair
        with tempfile.TemporaryDirectory(dir=folder.parent) as profile:
            return run(args,mode,rate,Path(profile),folder/f"{mode}-{rate}","res://tools/p4_e/route.gd")
    with ThreadPoolExecutor(max_workers=2) as pool:
        rows=list(pool.map(trial,[(mode,rate) for mode in args.modes for rate in args.rates]))
    pairs={}
    if set(args.rates)=={30,144}:
        for mode in args.modes:
            paths=[folder/f"{mode}-{rate}"/"trace.jsonl.gz" for rate in [30,144]]
            pairs[mode]=all(p.exists() for p in paths) and gzip.decompress(paths[0].read_bytes())==gzip.decompress(paths[1].read_bytes())
    passed=all(r["passed"] for r in rows) and all(pairs.values())
    (folder/"comparison.json").write_text(json.dumps(dict(runs=rows,exact_bytes_equal=pairs,passed=passed),
        indent=2,ensure_ascii=False)+"\n",encoding="utf8",newline="\n")
    return int(not passed)

if __name__=="__main__":
    raise SystemExit(main())
