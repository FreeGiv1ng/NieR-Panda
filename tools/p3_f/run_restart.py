"""Start three independent Godot processes against one fresh, isolated profile."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import tempfile


def main():
    project = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=False)
    with tempfile.TemporaryDirectory(prefix="tutorial-", dir=project / "build") as temp:
        env = dict(os.environ, APPDATA=temp, LOCALAPPDATA=temp)
        for phase in ("uncompleted", "teach-again", "continue"):
            command = [args.godot, "--headless", "--path", str(project),
                       "--log-file", str(Path(temp) / "engine.log"), "--fixed-fps", "60",
                       "--script", "res://tools/p3_f/restart_check.gd", "--", phase, temp]
            process = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                     env=env, timeout=30)
            log = process.stdout.decode("utf-8", "replace").replace("\r\n", "\n")
            for local in (Path(temp), project, Path.home()):
                for spelling in (str(local), local.as_posix()):
                    log = re.sub(re.escape(spelling), "<local>", log, flags=re.I)
            (args.out / (phase + ".log")).write_text(log, encoding="utf-8", newline="\n")
            print(phase, process.returncode)
            if process.returncode or "ERROR:" in log or "WARNING:" in log:
                return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
