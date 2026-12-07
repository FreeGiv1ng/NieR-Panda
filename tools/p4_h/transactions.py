"""Replay final-publish denial and reopen real completed artifacts from both routes."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import gzip
from pathlib import Path
import re
import sys
import tempfile

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from tools.p4_g import checkpoint_trials as trial
from tools.p4_f_r01 import storage_trials as storage


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--project",type=Path,required=True)
    p.add_argument("--godot",type=Path,required=True)
    p.add_argument("--routes",type=Path,required=True)
    p.add_argument("--out",type=Path,required=True)
    args = p.parse_args()
    args.project = args.project.resolve()
    root = args.out.resolve()
    root.mkdir(parents=True)

    def test(rate):
        options = argparse.Namespace(**vars(args))
        options.rate = rate
        options.out = root/f"win{rate}"
        options.out.mkdir()
        five = args.routes/f"omit-{rate}"
        options.completion_source = next(five.glob("cp-*.bin.gz"))
        trial.run_completion(options)
        for case,capacity in (("omit",5),("all",6)):
            file = next((args.routes/f"{case}-{rate}").glob("completed-*.bin.gz"))
            payload = gzip.decompress(file.read_bytes())
            generation = int(re.search(r"(\d{16})",file.name)[1])
            dest = options.out/f"{case}-readback"
            with tempfile.TemporaryDirectory(dir=trial.ROOT/"build") as tmp:
                profile = Path(tmp)
                fingerprint = storage.restore_file(profile/"slot",payload,generation)
                trial.run(options,profile,dest,str(capacity),fingerprint,script="res://tools/p4_h/readback.gd")
    with ThreadPoolExecutor(max_workers=2) as pool:
        list(pool.map(test,(30,144)))
    trial.compare(root,5)


if __name__=="__main__":
    main()
