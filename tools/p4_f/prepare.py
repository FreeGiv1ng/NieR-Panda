"""Assemble an isolated P4-F runtime from the archived inputs and batch sources."""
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

PARENT = "f3d52a138616bc20d407096a6d59631e51ea2446"


def prepare(project):
    history = json.loads(git("show", PARENT + ":docs/evidence/p4-e/inputs.json"))
    names = {row["path"] for row in history["sources"]}
    changed = set(git("diff", "--name-only", PARENT, "--", "scripts", "scenes", "tools").decode().splitlines())
    for scope in ("tools/p4_f", "scripts/levels"):
        for path in (ROOT / scope).rglob("*"):
            if path.is_file() and path.suffix in (".gd", ".py", ".uid") and path.relative_to(ROOT).as_posix() not in names:
                changed.add(path.relative_to(ROOT).as_posix())
    paths = sorted(names | changed)
    stream = io.BytesIO(git("cat-file", "--batch", data="".join(PARENT + ":" + p + "\n" for p in paths).encode()))
    rows = []
    for path in paths:
        header = stream.readline().split()
        value = None
        if header[-1] != b"missing":
            value = stream.read(int(header[-1]))
            assert stream.read(1) == b"\n"
        if path in changed:
            value = (ROOT / path).read_bytes().replace(b"\r\n", b"\n")
        assert value is not None, path
        target = project / path
        target.parent.mkdir(parents=True, exist_ok=True)
        if not target.is_file() or target.read_bytes() != value:
            target.write_bytes(value)
        blob = hashlib.sha1(b"blob " + str(len(value)).encode() + b"\0" + value).hexdigest()
        rows.append(dict(path=path, git_blob=blob, sha256=digest(value), copy_sha256=digest(target.read_bytes())))
    assert all(r["copy_sha256"] == r["sha256"] for r in rows)
    assert len(history["frozen"]) == 56 and history["frozen"] == {r["path"]: r["git_blob"] for r in rows if r["path"].startswith("assets/")}
    write(project.parent / "inputs.json", dict(parent=PARENT, p2=history["p2"], frozen=history["frozen"], sources=rows))
    print(len(rows), "inputs, 56 frozen assets", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    parser.add_argument("--godot")
    args = parser.parse_args()
    target = args.project.resolve()
    prepare(target)
    if args.godot:
        profile = target.parent / "import-profile"
        profile.mkdir(exist_ok=True)
        result = subprocess.run([args.godot, "--headless", "--path", str(target), "--log-file",
                                 str(profile / "engine.log"), "--import"], capture_output=True,
                                env=dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile)))
        log = result.stdout + result.stderr
        (profile / "import.log").write_bytes(log)
        raise SystemExit(result.returncode or int(b"SCRIPT ERROR:" in log or b"ERROR:" in log))
