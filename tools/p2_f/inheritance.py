"""Audit frozen runtime, local F.1-F.5 overlays, and fixed-version history separately."""
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
BASE = "b6dd82c5567a3b735a500474c667ea1585a0b0dc"
E6 = "1e2497c73dec7cf669f8b125503c1c05658010b1"
E5 = "861605169e832e5f0d4b4a63a4f570442d0046d7"

def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)

def runtime(ref):
    entries = git("ls-tree", "-r", ref, "assets", "scenes", "main.tscn", "project.godot")
    return {parts[1]: parts[0].split()[-1] for line in entries.decode().splitlines() if (parts:=line.split("\t",1))}

def main():
    tree = runtime(BASE)
    assert tree == runtime(E6) == runtime(E5) and len(tree)==206
    modified = git("diff","--name-only",BASE,"--","assets","scenes","main.tscn","project.godot").decode().splitlines()
    assert modified==["project.godot"], modified
    ids = {}
    for p in sorted((ROOT/"scenes").rglob("*.gd.uid"))+sorted((ROOT/"tools").rglob("*.gd.uid")):
        uid=p.read_text(encoding="utf8").strip()
        ids.setdefault(uid,[]).append(p.relative_to(ROOT).as_posix())
    duplicates = [lst for lst in ids.values() if len(lst)>1 and any("p2_f/" in n for n in lst)]
    assert not duplicates,duplicates
    out=ROOT/"docs/evidence/p2-f"
    regression=json.loads((out/"regression.json").read_bytes())
    assert regression["fixed_commit"]==BASE and len(regression["checks"])==38 and not regression["altered_fixed_runtime_files"]
    report = {"start":BASE,"E6":E6,"E5":E5,"fixed_count":len(tree),"identical_fixed_git_trees":True,
        "workspace_tracked_runtime_differences_from_start":modified,"workspace_config_note":"Pre-existing local editor plugin setting; clean exports use fixed project.godot.",
        "local_F_UID_collisions":duplicates,"regression":{"checks":len(regression["checks"]),"changed_fixed_files":[]},
        "fixed_files_git_blob":tree}
    (out/"inheritance.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n",encoding="utf8")

if __name__=="__main__":
    main()

