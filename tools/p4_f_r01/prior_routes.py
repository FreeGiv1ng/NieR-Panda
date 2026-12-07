"""Run the two unchanged P4-F pilots and preserve their first superseded expectations."""
import argparse
from pathlib import Path
import sys
import tempfile

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parents[2]))
from tools.p4_c.prepare import write
from tools.p4_c.run_routes import run


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project",type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--godot",required=True)
    args = parser.parse_args()
    args.project = args.project.resolve()
    out = args.out.resolve()
    out.mkdir(parents=True,exist_ok=False)
    trials = []
    for mode in ("low","capacity"):
        with tempfile.TemporaryDirectory(dir=out.parent) as profile:
            trials.append(run(args, mode, 30, Path(profile), out/mode, "res://tools/p4_f/route.gd"))
    write(out/"checks.json",trials)
    assert all(r["exit"]==1 and r["failures"] for r in trials)


if __name__=="__main__":
    main()
