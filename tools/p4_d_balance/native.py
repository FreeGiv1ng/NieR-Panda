"""Capture the real campaign window with an isolated user profile for each run."""
import argparse
import os
from pathlib import Path
import re
import subprocess

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot", "project", "out", "route"):
        parser.add_argument("--" + name, required=True)
    parser.add_argument("--script", default="res://tools/p4_d_balance/route.gd")
    parser.add_argument("--screens", action="store_true")
    args = parser.parse_args()
    out = Path(args.out).resolve()
    out.mkdir(parents=True, exist_ok=False)
    profile = out.parent / (out.name + "-profile")
    profile.mkdir()
    mode = "screens" if args.screens else "window"
    project = Path(args.project).resolve()
    command = [args.godot, "--path", str(project), "--rendering-driver", "vulkan",
               "--rendering-method", "forward_plus", "--resolution", "1920x1080", "--max-fps", "60",
               "--log-file", str(profile / "engine.log"), "--script", args.script, "--",
               out.as_posix(), (profile / "slot").as_posix(), mode, args.route]
    env = dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile))
    process = subprocess.run(command, capture_output=True, env=env, timeout=340)
    log = (process.stdout + process.stderr).decode("utf8", "replace").replace("\r\n", "\n")
    log = re.sub(r"\x1b\[[0-9;]*m", "", log)
    for private in (project, out, profile, Path.cwd(), Path.home()):
        for spelling in (str(private), private.as_posix()):
            log = re.sub(re.escape(spelling), "<local>", log, flags=re.I)
    (out / "engine.log").write_text(log, encoding="utf8", newline="\n")
    return process.returncode or int(bool(re.search(r"^(SCRIPT ERROR|ERROR|WARNING):", log, re.M)))

if __name__ == "__main__":
    raise SystemExit(main())
