"""Run the R4 balance routes with the historical P4-D comparison protocol."""
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from tools.p4_d.run_routes import main

if __name__ == "__main__":
    raise SystemExit(main("res://tools/p4_d_balance/route.gd"))
