"""Rebuild F.1 in an isolated fixed-tree export and run GPU evidence capture."""
import argparse
import io
import os
from pathlib import Path
import shutil
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[2]
BASE = "b6dd82c5567a3b735a500474c667ea1585a0b0dc"
RUN = ROOT / "build/f1-visual"
PROJECT = RUN / "project"
SCENES = Path("scenes/visual_tests/p2_f")
OUT = ROOT / "docs/evidence/p2-f/visual"

def execute(engine, label, args):
    env = os.environ.copy()
    for key in ["APPDATA", "LOCALAPPDATA"]:
        path = RUN / key.lower()
        path.mkdir(exist_ok=True)
        env[key] = str(path)
    log = RUN / (label + ".log")
    with log.open("w", encoding="utf-8") as stream:
        result = subprocess.run([engine,"--path",str(PROJECT),"--log-file",str(RUN/(label+"-engine.log")),*args],
            stdout=stream,stderr=subprocess.STDOUT,env=env,timeout=1800)
    data = log.read_text(encoding="utf-8",errors="replace")
    if result.returncode or any(w in data for w in ["ERROR:", "WARNING:", "leaked"]):
        raise RuntimeError(data[-3500:])

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot",required=True)
    parser.add_argument("task",choices=["prepare","capture","supplement","check"])
    opts = parser.parse_args()
    if opts.task == "prepare":
        PROJECT.mkdir(parents=True,exist_ok=True)
        raw = subprocess.check_output(["git","archive","--format=zip",BASE,"scenes","assets","project.godot","main.tscn"],cwd=ROOT)
        with zipfile.ZipFile(io.BytesIO(raw)) as archive:
            archive.extractall(PROJECT)
    (PROJECT/SCENES).mkdir(parents=True,exist_ok=True)
    for p in (ROOT/SCENES).iterdir():
        if p.stem.split(".")[0] in {"inspection","pressure","visual_capture","visual_supplement"}:
            shutil.copy2(p,PROJECT/SCENES/p.name)
    if opts.task == "prepare":
        execute(opts.godot,"import",["--headless","--import"])
        for p in (PROJECT/SCENES).glob("*.uid"):
            shutil.copy2(p,ROOT/SCENES/p.name)
    elif opts.task in ["capture","supplement"]:
        OUT.mkdir(parents=True,exist_ok=True)
        execute(opts.godot,opts.task,["--rendering-driver","vulkan","--resolution","1920x1080","--disable-vsync","--script",
            "res://"+SCENES.as_posix()+"/visual_"+opts.task+".gd","--",str(OUT),str(RUN/"raw")])
    else:
        execute(opts.godot,"check",["--headless","--quit-after","3","res://"+SCENES.as_posix()+"/inspection.tscn"])
if __name__ == "__main__":
    main()
