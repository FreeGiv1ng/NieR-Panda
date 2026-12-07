"""Run the R4 contact probes and the five F5 checkpoint processes on an isolated copy."""
import argparse
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile


def run(args, directory, script, arguments, private):
    directory.mkdir(parents=True)
    profile = private / directory.name
    profile.mkdir()
    env = dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile))
    command = [args.godot, "--headless", "--fixed-fps", "60", "--path", str(args.project),
               "--log-file", str(profile / "engine.log"), "--script", "res://tools/p4_d/" + script,
               "--", directory.as_posix(), *arguments]
    process = subprocess.run(command, env=env, capture_output=True, timeout=120)
    log = (process.stdout + process.stderr).decode("utf-8", "replace").replace("\r\n", "\n")
    for path in (private, args.project, Path.home()):
        for variant in (str(path), path.as_posix()):
            log = re.sub(re.escape(variant), "<local>", log, flags=re.I)
    (directory / "engine.log").write_text(log, encoding="utf-8", newline="\n")
    result = json.loads((directory / "results.json").read_bytes())
    if process.returncode or result.get("failed") or result.get("failures") or re.search(r"^(SCRIPT ERROR|ERROR):", log, re.M):
        raise RuntimeError(f"{directory.name} failed: {log}")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    args.project = args.project.resolve()
    args.out = args.out.resolve()
    with tempfile.TemporaryDirectory(prefix="panda-r4-checks-") as name:
        private = Path(name)
        combat = args.out / "combat"
        combat_result = run(args, combat, "combat.gd", [], private)
        raw = combat / "events.jsonl"
        data = raw.read_bytes()
        (combat / "events.jsonl.gz").write_bytes(gzip.compress(data, mtime=0))
        assert gzip.decompress((combat / "events.jsonl.gz").read_bytes()) == data
        raw.unlink()
        info = {"combat": len(combat_result["checks"]), "events": len(data.splitlines()),
                "events_sha256": hashlib.sha256(data).hexdigest(), "storage": {}}
        slots = {}
        for mode in ("low", "read-low", "skip", "read-skip", "full"):
            group = mode.removeprefix("read-")
            result = run(args, args.out / "storage" / mode, "storage.gd",
                         [(private / ("slot-" + group)).as_posix(), mode], private)
            if mode.startswith("read-"):
                assert slots[group] == result["final_slot"]
            else:
                slots[group] = result["final_slot"]
            info["storage"][mode] = len(result["checks"])
        print(json.dumps(info, indent=2))


if __name__ == "__main__":
    main()
