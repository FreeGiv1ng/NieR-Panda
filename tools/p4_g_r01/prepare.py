"""Assemble the public Godot project for the R01/H drivers."""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from tools.p4_c.prepare import ROOT, git, write

BASE = "0f134d2080241ef2a7758c75b3fb121b0c1a7733"


def prepare(project, stage_parent):
    old = json.loads(git("show", BASE + ":docs/evidence/p4-g/inputs.json"))
    scope = ("scripts", "scenes/game", "tools/p4_f_r01", "tools/p4_g", "tools/p4_g_r01", "tools/p4_h")
    paths = {r["path"] for r in old["sources"]}
    overlay = set(git("diff", "--name-only", BASE, "--", *scope).decode().splitlines())
    overlay.update(git("ls-files", "--others", "--exclude-standard", "--", *scope).decode().splitlines())
    overlay = {path for path in overlay if "__pycache__" not in Path(path).parts and (ROOT/path).is_file()}
    seeds = set()
    if (ROOT/"tools/p4_h/playtest_checkpoint.gd").is_file():
        seeds.add("docs/evidence/p4-g-r01/checkpoint/win30/lock-six/write/commit-0000000000000003.bin.gz")
    paths = sorted(paths | overlay | seeds)
    blobs = io.BytesIO(git("cat-file", "--batch", data="".join(BASE+":"+p+"\n" for p in paths).encode()))
    inputs = []
    for path in paths:
        header = blobs.readline().split()
        data = None
        if header[-1] != b"missing":
            data = blobs.read(int(header[-1]))
            assert blobs.read(1) == b"\n"
        if path in overlay:
            data = (ROOT/path).read_bytes().replace(b"\r\n",b"\n")
        elif path in seeds:
            data = (ROOT/path).read_bytes()
        assert data is not None, path
        target = project/path
        target.parent.mkdir(parents=True, exist_ok=True)
        if not target.is_file() or target.read_bytes() != data:
            target.write_bytes(data)
        sha = hashlib.sha256(data).hexdigest()
        blob = hashlib.sha1(f"blob {len(data)}".encode()+b"\0"+data).hexdigest()
        inputs.append(dict(path=path, git_blob=blob, sha256=sha,
                           copy_sha256=hashlib.sha256(target.read_bytes()).hexdigest()))
    frozen = {r["path"]:r["git_blob"] for r in inputs if r["path"].startswith("assets/")}
    assert len(frozen) == 56 and frozen == old["frozen"]
    assert all(r["sha256"] == r["copy_sha256"] for r in inputs)
    write(project.parent/"inputs.json",dict(base=BASE,stage_parent=stage_parent,
                                          p2=old["p2"],frozen=frozen,sources=inputs))
    print(len(inputs), "runtime inputs, 56 frozen assets", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    parser.add_argument("--godot", type=Path)
    parser.add_argument("--stage-parent",default=BASE)
    args = parser.parse_args()
    project = args.project.resolve()
    prepare(project,args.stage_parent)
    if args.godot:
        profile = project.parent/"import-profile"
        profile.mkdir(exist_ok=True)
        proc = subprocess.run([str(args.godot),"--headless","--path",str(project),
                               "--log-file",str(profile/"engine.log"),"--import"],capture_output=True,
                              env=dict(os.environ,APPDATA=str(profile),LOCALAPPDATA=str(profile)))
        log = proc.stdout+proc.stderr
        (profile/"import.log").write_bytes(log)
        raise SystemExit(proc.returncode or int(b"ERROR:" in log))
