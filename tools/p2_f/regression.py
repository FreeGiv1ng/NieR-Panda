"""Rerun the archived E.6 suite on the fixed P2-F starting tree."""
import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/p2_e"))
import review_phase

BASE = "b6dd82c5567a3b735a500474c667ea1585a0b0dc"

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    args = parser.parse_args()
    (ROOT / "build").mkdir(exist_ok=True)
    review_phase.FIXED = BASE
    review_phase.run(args.godot, ROOT / "docs/evidence/p2-f/regression.json")
