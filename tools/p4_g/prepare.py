"""Materialize the public campaign, excluding workstation overrides and import sidecars."""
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
from tools.p4_c.prepare import ROOT, digest, git, write

BASE = "3bf0168b825e6bbec244a2e24517d1614b07c6ec"


def prepare(project):
    manifest = json.loads(git("show", BASE + ":docs/evidence/p4-f-r01/inputs.json"))
    paths = {entry["path"] for entry in manifest["sources"]}
    scope = ["scripts", "scenes/game", "tools/p4_g"]
    overlay = set(git("diff", "--name-only", BASE, "--", *scope).decode().splitlines())
    overlay.update(git("ls-files", "--others", "--exclude-standard", "--", *scope).decode().splitlines())
    overlay = {p for p in overlay if "__pycache__" not in Path(p).parts and not p.endswith(".pyc")}
    records = {f"docs/evidence/p4-g/checkpoint/win30/{case}/write/commit-0000000000000004.bin.gz"
               for case in ("old-five", "lock-six")}
    paths = sorted(paths | overlay | records)
    blobs = io.BytesIO(git("cat-file", "--batch", data="".join(BASE + ":" + p + "\n" for p in paths).encode()))
    sources = []
    for name in paths:
        header = blobs.readline().split()
        data = None
        if header[-1] != b"missing":
            data = blobs.read(int(header[-1]))
            assert blobs.read(1) == b"\n"
        if name in overlay:
            data = (ROOT / name).read_bytes().replace(b"\r\n", b"\n")
        elif name in records:
            data = (ROOT / name).read_bytes()
        assert data is not None, name
        dest = project / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        if not dest.exists() or dest.read_bytes() != data:
            dest.write_bytes(data)
        oid = hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()
        sources.append(dict(path=name, git_blob=oid, sha256=digest(data), copy_sha256=digest(dest.read_bytes())))
    assert all(r["sha256"] == r["copy_sha256"] for r in sources)
    frozen = {r["path"]: r["git_blob"] for r in sources if r["path"].startswith("assets/")}
    assert len(frozen) == 56 and frozen == manifest["frozen"]
    write(project.parent / "inputs.json", dict(parent=BASE, p2=manifest["p2"], frozen=frozen, sources=sources))
    print(len(sources), "runtime inputs, 56 frozen assets", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    parser.add_argument("--godot", type=Path)
    args = parser.parse_args()
    project = args.project.resolve()
    prepare(project)
    if args.godot:
        profile = project.parent / "import-profile"
        profile.mkdir(exist_ok=True)
        result = subprocess.run([str(args.godot), "--headless", "--path", str(project),
                                 "--log-file", str(profile / "engine.log"), "--import"], capture_output=True,
                                env=dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile)))
        log = result.stdout + result.stderr
        (profile / "import.log").write_bytes(log)
        sys.exit(result.returncode or int(b"SCRIPT ERROR:" in log or b"ERROR:" in log))
