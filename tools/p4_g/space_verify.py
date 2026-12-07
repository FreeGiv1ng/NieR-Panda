"""Run the CORE geometry pairs, optionally retaining native occlusion comparison frames."""
import argparse
import gzip
import json
import os
from pathlib import Path
import subprocess
import sys

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from tools.p4_c.prepare import digest, write


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--render", action="store_true")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    rows = []
    for mode in (["native"] if args.render else ["30","144"]):
        folder = out/mode
        folder.mkdir()
        profile = out.parent/(out.name+"-profile-"+mode)
        profile.mkdir(exist_ok=True)
        flags = ["--rendering-driver","vulkan","--rendering-method","forward_plus","--resolution","1920x1080"] if args.render else ["--headless"]
        command = [args.godot,*flags,"--fixed-fps","60" if args.render else mode,"--path",str(args.project.resolve()),
                   "--log-file",str(profile/"engine.log"),"--script","res://tools/p4_g/geometry.gd","--",folder.as_posix()]
        if args.render:
            command.append("render")
        r = subprocess.run(command, capture_output=True, timeout=180,
                           env=dict(os.environ,APPDATA=str(profile),LOCALAPPDATA=str(profile)))
        log = (r.stdout+r.stderr).decode("utf8","replace")
        (folder/"engine.log").write_text(log.replace("\r\n","\n"),"utf8",newline="\n")
        raw = folder/"trace.jsonl"
        data = raw.read_bytes()
        (folder/"trace.jsonl.gz").write_bytes(gzip.compress(data,mtime=0))
        raw.unlink()
        report = json.loads((folder/"results.json").read_bytes())
        rows.append(dict(mode=mode,exit=r.returncode,checks=len(report["checks"]),failures=report["failures"],
                         rows=len(data.splitlines()),bytes=len(data),sha256=digest(data)))
        if args.render:
            subprocess.run([sys.executable,str(ROOT/"tools/p3_g/core_pixels.py"),str(folder)],check=True)
    equal = None if args.render else gzip.decompress((out/"30/trace.jsonl.gz").read_bytes()) == gzip.decompress((out/"144/trace.jsonl.gz").read_bytes())
    passed = all(r["exit"]==0 and not r["failures"] for r in rows) and equal is not False
    write(out/"comparison.json",dict(runs=rows,exact_bytes_equal=equal,passed=passed))
    return int(not passed)


if __name__ == "__main__":
    sys.exit(main())
