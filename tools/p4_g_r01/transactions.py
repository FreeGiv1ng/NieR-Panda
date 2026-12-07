"""Run both rates with real denied Windows publishes and isolated process readback."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import sys
import tempfile

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from tools.p4_g import checkpoint_trials as trial
from tools.p4_f_r01 import storage_trials as storage


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--suite", choices=("boss","optional"), required=True)
    args = parser.parse_args()
    args.project = args.project.resolve()
    root = args.out.resolve()
    trials = tuple(trial.SOURCES) if args.suite=="boss" else ("abandon02","abandon03","retry02")

    def execute(item):
        rate, scenario = item
        options = argparse.Namespace(**vars(args))
        options.rate = rate
        options.out = root / f"win{rate}"
        options.out.mkdir(parents=True, exist_ok=True)
        if args.suite=="boss":
            options.checkpoint_script = "res://tools/p4_g_r01/checkpoint.gd"
            trial.run_case(options,scenario)
            return
        with tempfile.TemporaryDirectory(dir=trial.ROOT/"build") as name:
            profile = Path(name)
            dest = options.out/scenario
            trial.run(options, profile, dest, scenario, "", True, "res://tools/p4_g_r01/optional_lock.gd")
            storage.archive_slots(profile/"slot",dest)

    with ThreadPoolExecutor(max_workers=2) as pool:
        list(pool.map(execute,[(rate,case) for rate in (30,144) for case in trials]))
    trial.compare(root,5 if args.suite=="boss" else 3)


if __name__ == "__main__":
    main()
