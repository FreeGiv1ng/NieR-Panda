"""Run both display rates with separate empty disk slots and compare the entire logical journal."""
import argparse
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


def main():
    root = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", type=Path, default=root)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--script", default="res://tools/p3_f/chain_checks.gd")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    runs = []
    work = root / "build"
    work.mkdir(exist_ok=True)
    for rate in (30, 144):
        dest = out / str(rate)
        dest.mkdir()
        with tempfile.TemporaryDirectory(dir=work, prefix="panda-chain-") as temp:
            scratch = Path(temp)
            env = dict(os.environ, APPDATA=temp, LOCALAPPDATA=temp)
            cmd = [args.godot, "--headless", "--path", str(args.project.resolve()),
                   "--log-file", str(scratch / "engine.log"), "--fixed-fps", str(rate),
                   "--script", args.script, "--", dest.as_posix(), scratch.as_posix()]
            try:
                proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                      env=env, timeout=160)
                log, code = proc.stdout, proc.returncode
            except subprocess.TimeoutExpired as exc:
                log, code = (exc.stdout or b"") + b"\nTIMEOUT\n", 124
            log = re.sub(r"\x1b\[[0-9;]*m", "", log.decode("utf8","replace").replace("\r\n","\n"))
            for path in (scratch, root, args.project.resolve(), Path.home()):
                for spelling in (str(path),path.as_posix()):
                    log = re.sub(re.escape(spelling), "<local>", log, flags=re.I)
            (dest/"engine.log").write_text(log,encoding="utf8",newline="\n")
        row = {"fps":rate,"exit":code,"issues":re.findall(r"^.*(?:ERROR:|WARNING:|leaked|still in use at exit).*$",log,re.M)}
        source = dest/"trace.jsonl"
        if source.exists():
            row["sha256"] = hashlib.sha256(source.read_bytes()).hexdigest()
            with source.open("rb") as src, gzip.GzipFile(str(source)+".gz","wb",mtime=0) as gz:
                shutil.copyfileobj(src,gz)
            source.unlink()
        if (dest/"results.json").exists():
            data = json.loads((dest/"results.json").read_bytes())
            row.update(checks=len(data["checks"]),failures=data["failures"],steps=data["steps"],frames=data["display_frames"])
        runs.append(row)
        print(row, flush=True)
        if row["issues"] or code:
            break
    ok = len(runs)==2 and all(r.get("checks") and not r["failures"] and not r["issues"] and not r["exit"] for r in runs) and runs[0]["sha256"]==runs[1]["sha256"] and runs[0]["frames"]!=runs[1]["frames"]
    (out/"comparison.json").write_text(json.dumps({"runs":runs,"passed":ok},indent=2,ensure_ascii=False)+"\n",encoding="utf8",newline="\n")
    return int(not ok)


if __name__ == "__main__":
    raise SystemExit(main())
