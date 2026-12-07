"""Build an isolated project with canonical Git content and the current batch overlay."""
from pathlib import Path
import argparse
import hashlib
import io
import json
import os
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
PARENT = "2d3c8dba889b5c1f95a25333329fad6f254709f7"
P2 = "179aabf07e2377d2dc8e31219a9c37fba470a415"

def git(*args, data=None):
    return subprocess.check_output(["git", *args], input=data, cwd=ROOT)

def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False)+"\n", encoding="utf8", newline="\n")

def digest(value):
    return hashlib.sha256(value).hexdigest()

def make(project):
    previous = json.loads((ROOT / "docs/evidence/p4-b/inputs.json").read_bytes())
    paths = {row["path"] for row in previous["sources"]}
    paths.update(git("ls-tree","-r","--name-only",PARENT,"--","tools/p4_b_r01").decode().splitlines())
    changed = set(git("diff","--name-only",PARENT,"--","scripts","scenes","tools").decode().splitlines())
    changed.update(git("ls-files","--others","--exclude-standard","--","scripts","scenes","tools").decode().splitlines())
    paths.update(changed)
    file_list = sorted(paths)
    stream = io.BytesIO(git("cat-file","--batch",data=("".join(PARENT+":"+p+"\n" for p in file_list)).encode()))
    sources = []
    for p in file_list:
        header = stream.readline().rstrip().split()
        original = None
        if header[-1]!=b"missing":
            original = stream.read(int(header[-1]))
            assert stream.read(1)==b"\n"
        data = (ROOT/p).read_bytes().replace(b"\r\n",b"\n") if p in changed else original
        assert data is not None,p
        dest = project/p
        dest.parent.mkdir(parents=True,exist_ok=True)
        if not dest.exists() or dest.read_bytes()!=data:
            dest.write_bytes(data)
        blob = hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()
        sources.append(dict(path=p,git_blob=blob,sha256=digest(data),copy_sha256=digest(dest.read_bytes())))
    frozen = {x.split("\t")[1]:x.split()[2] for x in git("ls-tree","-r",P2,"--","assets").decode().splitlines()}
    assert len(frozen)==56 and frozen=={r["path"]:r["git_blob"] for r in sources if r["path"].startswith("assets/")}
    write(project.parent/"inputs.json",dict(parent=PARENT,p2=P2,frozen=frozen,sources=sources))
    print(len(sources),"inputs;",len(frozen),"frozen P2 objects",flush=True)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project",type=Path,required=True)
    parser.add_argument("--godot",help="import in the isolated project")
    args=parser.parse_args()
    project=args.project.resolve()
    make(project)
    if args.godot:
        profile=project.parent/"import-profile"
        profile.mkdir(exist_ok=True)
        env=dict(os.environ,APPDATA=str(profile),LOCALAPPDATA=str(profile))
        result=subprocess.run([args.godot,"--headless","--path",str(project),"--log-file",str(profile/"engine.log"),"--import"],env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
        (profile/"import.log").write_bytes(result.stdout)
        if result.returncode or b"SCRIPT ERROR:" in result.stdout or b"ERROR:" in result.stdout:
            sys.exit(result.returncode or 1)
