"""Run the real-session resource and ability trace at two simulated display rates."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[2]
SOURCES = ["assets", "scenes", "scripts", "data", "tools", "main.tscn", "project.godot"]


def write(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf8")


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--worktree", action="store_true", help="Use a previously imported development tree")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    scratch = ROOT / "build"
    scratch.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="p3d-session-", dir=scratch) as tmp:
        work = Path(tmp)
        env = os.environ.copy()
        for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
            folder = work / key
            folder.mkdir()
            env[key] = str(folder)
        project = ROOT
        if not args.worktree:
            project = work / "project"
            project.mkdir()
            paths = subprocess.check_output(["git", "ls-files", "-z", "--", *SOURCES], cwd=ROOT)
            subprocess.run(["git", "checkout-index", "-z", "--stdin", "--prefix=" + project.as_posix() + "/"],
                           cwd=ROOT, input=paths, check=True)
            write(out / "sources.json", {p: hashlib.sha256((project / p).read_bytes()).hexdigest()
                                         for p in paths.decode().split("\0") if p})

        def execute(label, flags):
            cmd = [args.godot, "--path", str(project), "--headless", "--log-file", str(work / "engine.log"), *flags]
            result = subprocess.run(cmd, env=env, capture_output=True, timeout=120)
            log = (result.stdout + result.stderr).decode("utf8", "replace")
            for local in (project, work, Path.home()):
                for spelling in (str(local), local.as_posix()):
                    log = re.sub(re.escape(spelling), "<local>", log, flags=re.I)
            log = re.sub(r"\x1b\[[0-9;]*m", "", log).replace("\r\n","\n")
            (out / (label + ".log")).write_text(log, encoding="utf8", newline="\n")
            issues = re.findall(r"^.*(?:ERROR:|WARNING:|leaked|still in use at exit).*$", log, re.M)
            return {"exit":result.returncode, "issues":issues}

        if not args.worktree:
            imported = execute("import", ["--import"])
            if imported["exit"] or imported["issues"]:
                print(imported)
                return 1
        rows = []
        for fps in (30, 144):
            side = out / str(fps)
            side.mkdir()
            row = execute(str(fps), ["--fixed-fps", str(fps), "--script", "res://tools/p3_d/session_test.gd",
                                     "--", side.as_posix()])
            row["fps"] = fps
            if (side / "results.json").exists():
                result = json.loads((side / "results.json").read_bytes())
                row.update(steps=result["steps"], display_frames=result["display_frames"],
                           assertions=len(result["checks"]), failures=result["failures"],
                           trace_sha256=hashlib.sha256((side/"trace.jsonl").read_bytes()).hexdigest())
            rows.append(row)
        passed = (all(r.get("steps",0) and not r["exit"] and not r["issues"] and not r["failures"] for r in rows)
                  and rows[0]["display_frames"] != rows[1]["display_frames"]
                  and rows[0]["trace_sha256"] == rows[1]["trace_sha256"])
        extra = {}
        if not args.worktree:
            for name, script, fps in (("contacts","contacts",60), ("pulse-view","pulse_view_test",60),
                                     ("input-edges","dash_input_edges",60), ("dash-30","dash_curves",30),
                                     ("dash-144","dash_curves",144)):
                folder = out / name
                folder.mkdir()
                extra[name] = execute(name, ["--fixed-fps",str(fps),"--script","res://tools/p3_d/"+script+".gd",
                                             "--",folder.as_posix()])
                passed = passed and not extra[name]["issues"] and extra[name]["exit"] == 0
            dashed = [(out / f"dash-{fps}" / "curves.jsonl") for fps in (30,144)]
            extra["dash_identical"] = all(p.is_file() for p in dashed) and dashed[0].read_bytes()==dashed[1].read_bytes()
            c = subprocess.run([sys.executable,str(project/"tools/p3_c_final/finite_height.py"),
                                "--project",str(project),"--godot",args.godot,"--out",str(out/"c-final")],
                               cwd=project, env=env, capture_output=True, timeout=120)
            extra["finite_height_exit"] = c.returncode
            passed = passed and extra["dash_identical"] and c.returncode == 0
        write(out / "comparison.json", {"source":"worktree" if args.worktree else "public index",
                                        "runs":rows, "additional_checks":extra, "passed":passed})
        for r in rows:
            print({k:v for k,v in r.items() if k!="issues"}, r["issues"][:3])
        return int(not passed)


if __name__ == "__main__":
    raise SystemExit(run())
