"""Prepare a clean public runtime and run A-E regressions against its locked index."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
RUNTIME = ["main.tscn","project.godot","assets","scenes","scripts","data","tools"]
P2 = "179aabf07e2377d2dc8e31219a9c37fba470a415"
ENV_KEYS = ("APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME","TEMP","TMP")


def git(cwd, *args, data=None):
    return subprocess.check_output(["git", *args], cwd=cwd, input=data, stderr=subprocess.PIPE)


def save(path, data):
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf8", newline="\n")


def public_index(project):
    rows = []
    for entry in git(project, "ls-files","-s","-z","--",*RUNTIME).decode().split("\0"):
        if entry:
            meta, name = entry.split("\t",1)
            content = (project/name).read_bytes()
            object_digest = hashlib.sha1(b"blob " + str(len(content)).encode() + b"\0" + content).hexdigest()
            blob = meta.split()[1]
            if object_digest != blob:
                raise ValueError("Execution bytes differ from public blob: " + name)
            rows.append({"path":name, "git_blob":blob,"sha256":hashlib.sha256(content).hexdigest()})
    return rows


def prepare(args, project, out):
    if project.exists():
        raise ValueError("Preparation needs a new project directory")
    git(ROOT,"clone","--shared","--no-checkout","--",str(ROOT),str(project))
    baseline = git(ROOT,"rev-parse",args.ref+"^{commit}").decode().strip()
    git(project,"-c","advice.detachedHead=false","checkout","--detach",baseline)
    if args.overlay:
        # Accept only explicit project-relative source files. Local tool settings,
        # project.godot and unrelated worktree edits cannot enter this overlay.
        for name in args.overlay:
            parts = Path(name).parts
            if (Path(name).is_absolute() or ".." in parts or not parts or parts[0] not in RUNTIME
                    or name == "project.godot" or not (ROOT/name).is_file()):
                raise ValueError("Unexpected overlay path: " + name)
            dest = project/name
            dest.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(ROOT/name,dest)
        git(project,"add","--",*args.overlay)
    # Materialize the reviewed blob bytes themselves. checkout-index can skip
    # a stat-clean Windows file even if its working copy still contains CRLF.
    index = git(project,"ls-files","-s","-z","--",*RUNTIME).decode().split("\0")
    items = [item.split("\t",1) for item in index if item]
    from io import BytesIO
    stream = BytesIO(git(project,"cat-file","--batch",data="".join(
        meta.split()[1]+"\n" for meta,_ in items).encode()))
    for meta,name in items:
        oid,kind,size = stream.readline().decode().split()
        assert oid == meta.split()[1] and kind == "blob"
        (project/name).write_bytes(stream.read(int(size)))
        assert stream.read(1) == b"\n"
    sources = public_index(project)
    assets = [row for row in sources if row["path"].startswith("assets/")]
    if git(project,"diff","--cached","--name-only",P2,"--","assets"):
        raise ValueError("P2 asset changes require review")
    save(out/"inputs.json",{"base":baseline,"project_godot":"public Git object",
                            "p2":P2,"unchanged_asset_count":len(assets),"sources":sources})


def execute(args, project, out, work, env, label, cmd, timeout=400):
    raw = work / (label + ".stdout")
    with raw.open("wb") as stream:
        p = subprocess.run(cmd, cwd=project, env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=timeout)
    log = re.sub(r"\x1b\[[0-9;]*m", "", raw.read_text(encoding="utf8",errors="replace"))
    for private in [project,out,work,ROOT,Path.home(),args.godot.parent]:
        for form in [str(private),private.as_posix()]:
            log = re.sub(re.escape(form),"<local>",log,flags=re.I)
    (out/(label+".log")).write_text(log,encoding="utf8",newline="\n")
    print(label, p.returncode, flush=True)
    if p.returncode or re.search(r"^(?:SCRIPT ERROR|ERROR|WARNING):",log,re.M):
        raise RuntimeError("Check "+label+".log")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",type=Path,required=True)
    parser.add_argument("--project",type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--prepare",action="store_true")
    parser.add_argument("--ref",default="HEAD")
    parser.add_argument("--overlay",nargs="+",default=[])
    parser.add_argument("--suite",nargs="+",choices=["abc","d","e"],default=[])
    args = parser.parse_args()
    project,out = args.project.resolve(),args.out.resolve()
    args.godot = args.godot.resolve()
    out.mkdir(parents=True,exist_ok=False)
    if args.prepare:
        prepare(args,project,out)
    else:
        save(out/"inputs.json",{"sources":public_index(project)})
    scratch = ROOT/"build"
    scratch.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=scratch,prefix="public-regression-") as tmp:
        work = Path(tmp)
        env = dict(os.environ)
        for key in ENV_KEYS:
            dest = work/key
            dest.mkdir()
            env[key] = str(dest)
        engine = [str(args.godot),"--headless","--path",str(project),"--log-file",str(work/"engine.log")]
        run = lambda label, cmd: execute(args,project,out,work,env,label,cmd)
        if args.prepare:
            run("clean-import",engine+["--import"])
            new = git(project,"ls-files","-o","--exclude-standard","--",*RUNTIME).decode().splitlines()
            save(out/"generated.json",{"generated_during_import":new})
        if "d" in args.suite:
            run("d-and-c-final",[sys.executable,"tools/p3_d/replay.py","--godot",str(args.godot),"--out",str(out/"d")])
        if "e" in args.suite:
            for case in ["grid_checks","timeline_trials"]:
                run(case, engine + ["--script",f"res://tools/p3_e/{case}.gd"])
            run("e-dual",[sys.executable,"tools/p3_e/run_trials.py","--godot",str(args.godot),
                          "--project",str(project),"--out",str(out/"e")])
            run("e-independent",[sys.executable,"tools/p3_e/audit_trials.py",str(out/"e"),"--out",str(out/"e-audit.json")])
        if "abc" in args.suite:
            run("abc",[sys.executable,"tools/p3_a/verify.py","--godot",str(args.godot),"--combat","--out",str(out/"abc")])
    assert public_index(project) == json.loads((out/"inputs.json").read_bytes())["sources"]


if __name__ == "__main__":
    main()
