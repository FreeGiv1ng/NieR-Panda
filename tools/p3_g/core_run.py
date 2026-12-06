"""Measure the two PANDA CORE movement bodies in the authored XL room."""
import argparse
import gzip
import hashlib
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import zipfile


BASE = "8f546ecd8a034a93d7516a993cc42b97fce2218a"
ROOT = Path(__file__).resolve().parents[2]
ADDITIONS = ("scripts/world/core_body.gd", "tools/p3_g/core_probe.gd", "tools/p3_g/core_fire.gd")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--render", action="store_true")
    parser.add_argument("--rate", type=int, choices=[30,60,144],default=60)
    parser.add_argument("--fire", action="store_true", help="Capture the first drawn frame of two opposite paid shots")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    project = ROOT / "build" / "p3g-core-probe"
    project.mkdir(parents=True, exist_ok=True)
    data = subprocess.check_output(["git","archive","--format=zip",BASE,"assets","data",
                                    "scenes","scripts","project.godot","main.tscn"], cwd=ROOT)
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        if not (project / "project.godot").exists():
            archive.extractall(project)
        inventory = {}
        for path in archive.namelist():
            if not path.endswith("/"):
                base_data = archive.read(path)
                if (project/path).read_bytes() != base_data:
                    raise ValueError("fixed F runtime input changed: " + path)
                inventory[path] = hashlib.sha256(base_data).hexdigest()
    for path in ADDITIONS:
        (project/path).parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(ROOT/path,project/path)
        inventory[path] = hashlib.sha256((project/path).read_bytes()).hexdigest()
    (out/"sources.json").write_text(json.dumps(inventory,sort_keys=True,indent=2)+"\n",encoding="utf-8")
    sandbox = project.parent / "core-probe-profile"
    sandbox.mkdir(exist_ok=True)
    env = dict(os.environ,APPDATA=str(sandbox),LOCALAPPDATA=str(sandbox))
    for stage, options in [
        ("import", ["--headless","--import"]),
        ("engine", (["--rendering-driver","vulkan","--resolution","1920x1080"] if args.render or args.fire else ["--headless"])
         + ["--fixed-fps",str(args.rate),"--script","res://tools/p3_g/core_fire.gd" if args.fire else "res://tools/p3_g/core_probe.gd","--",out.as_posix()]
         + (["render"] if args.render else [])),
    ]:
        p = subprocess.run([args.godot,"--path",str(project),"--log-file",str(sandbox/"engine.log"),*options],
                           env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=160)
        log = re.sub(r"\x1b\[[0-9;]*m","",p.stdout.decode("utf-8","replace").replace("\r\n","\n"))
        for path in (ROOT,sandbox,project,Path.home()):
            for spelling in (str(path),path.as_posix()):
                log = re.sub(re.escape(spelling),"<local>",log,flags=re.I)
        (out/(stage+".log")).write_text(log,encoding="utf-8",newline="\n")
        print(stage,p.returncode,flush=True)
        issues = re.search(r"^(?:SCRIPT ERROR:|ERROR:|WARNING:)",log,re.M)
        if p.returncode or issues:
            print(log[-2000:],flush=True)
            return 1
    trace = out/"trace.jsonl"
    with trace.open("rb") as src, gzip.GzipFile(str(trace)+".gz","wb",mtime=0) as dst:
        shutil.copyfileobj(src,dst)
    trace.unlink()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
