"""Prepare a clean P4-E project from the fixed balance inputs and this stage's sources."""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parents[2]))
from tools.p4_c.prepare import ROOT, digest, git, write

PARENT = "82f66d56321067a09ed9a726d232161b608accda"

def prepare(project):
    prior = json.loads(git("show",PARENT+":docs/evidence/p4-d-balance/inputs.json"))
    names = {r["path"] for r in prior["sources"]}
    scope = ["scripts","scenes","tools"]
    changed = set(git("diff","--name-only",PARENT,"--",*scope).decode().splitlines())
    for path in (ROOT/"tools/p4_e").glob("*"):
        if path.is_file() and path.suffix in (".gd",".uid",".py"):
            changed.add(path.relative_to(ROOT).as_posix())
    for path in (ROOT/"scripts/levels").glob("p4_e*"):
        if path.is_file():
            changed.add(path.relative_to(ROOT).as_posix())
    paths = sorted(names | changed)
    stream = io.BytesIO(git("cat-file","--batch",data="".join(PARENT+":"+p+"\n" for p in paths).encode()))
    rows = []
    for path in paths:
        hdr = stream.readline().split()
        value = None
        if hdr[-1]!=b"missing":
            value = stream.read(int(hdr[-1]))
            assert stream.read(1)==b"\n"
        if path in changed:
            value = (ROOT/path).read_bytes().replace(b"\r\n",b"\n")
        assert value is not None,path
        target = project/path
        target.parent.mkdir(parents=True,exist_ok=True)
        if not target.is_file() or target.read_bytes()!=value:
            target.write_bytes(value)
        blob = hashlib.sha1(b"blob "+str(len(value)).encode()+b"\0"+value).hexdigest()
        rows.append(dict(path=path,git_blob=blob,sha256=digest(value),copy_sha256=digest(target.read_bytes())))
    assert all(r["sha256"]==r["copy_sha256"] for r in rows)
    assert len(prior["frozen"])==56 and prior["frozen"]=={r["path"]:r["git_blob"] for r in rows if r["path"].startswith("assets/")}
    write(project.parent/"inputs.json",dict(parent=PARENT,p2=prior["p2"],frozen=prior["frozen"],sources=rows))
    print(len(rows),"inputs, 56 P2 assets",flush=True)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project",type=Path)
    parser.add_argument("--godot")
    args=parser.parse_args()
    project=args.project.resolve()
    prepare(project)
    if args.godot:
        profile=project.parent/"import-profile"
        profile.mkdir(exist_ok=True)
        proc=subprocess.run([args.godot,"--headless","--path",str(project),"--log-file",str(profile/"engine.log"),"--import"],
                            env=dict(os.environ,APPDATA=str(profile),LOCALAPPDATA=str(profile)),capture_output=True)
        log=proc.stdout+proc.stderr
        (profile/"import.log").write_bytes(log)
        raise SystemExit(proc.returncode or int(b"SCRIPT ERROR:" in log or b"ERROR:" in log))
