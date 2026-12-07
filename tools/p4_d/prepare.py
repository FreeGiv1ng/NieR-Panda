"""Rebuild the P4-D runtime and verify the isolated copy against the P2 assets."""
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
from tools.p4_c.prepare import P2, ROOT, digest, git, write

PARENT = "d3898b2500d44bc86098354086c7295a984d71b9"


def make(project):
    previous = json.loads(git("show", PARENT + ":docs/evidence/p4-c/inputs.json"))
    paths = {row["path"] for row in previous["sources"]}
    roots = ["scripts", "scenes", "tools"]
    changed = set(git("diff", "--name-only", PARENT, "--", *roots).decode().splitlines())
    changed.update(git("ls-files", "--others", "--exclude-standard", "--", *roots).decode().splitlines())
    changed = {p for p in changed if "__pycache__" not in Path(p).parts and not p.endswith(".pyc")}
    paths = sorted(paths | changed)
    queries = "".join(PARENT + ":" + p + "\n" for p in paths)
    stream = io.BytesIO(git("cat-file", "--batch", data=queries.encode()))
    rows = []
    for name in paths:
        header = stream.readline().split()
        content = None
        if header[-1] != b"missing":
            content = stream.read(int(header[-1]))
            assert stream.read(1) == b"\n"
        if name in changed:
            content = (ROOT / name).read_bytes().replace(b"\r\n", b"\n")
        assert content is not None, name
        target = project / name
        target.parent.mkdir(parents=True, exist_ok=True)
        if not target.exists() or target.read_bytes() != content:
            target.write_bytes(content)
        blob = hashlib.sha1(b"blob " + str(len(content)).encode() + b"\0" + content).hexdigest()
        rows.append(dict(path=name, git_blob=blob, sha256=digest(content), copy_sha256=digest(target.read_bytes())))
    frozen = {line.split("\t")[1]: line.split()[2] for line in git("ls-tree", "-r", P2, "--", "assets").decode().splitlines()}
    assert len(frozen) == 56 and frozen == {r["path"]: r["git_blob"] for r in rows if r["path"].startswith("assets/")}
    assert all(row["sha256"] == row["copy_sha256"] for row in rows)
    write(project.parent / "inputs.json", dict(parent=PARENT, p2=P2, frozen=frozen, sources=rows))
    print(f"{len(rows)} inputs, {len(frozen)} unchanged P2 assets", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--godot", help="Godot console executable for the optional import")
    args = parser.parse_args()
    project = args.project.resolve()
    make(project)
    if args.godot:
        profile = project.parent / "import-profile"
        profile.mkdir(exist_ok=True)
        env = dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile))
        result = subprocess.run([args.godot, "--headless", "--path", str(project),
            "--log-file", str(profile / "engine.log"), "--import"], env=env, capture_output=True)
        output = result.stdout + result.stderr
        (profile / "import.log").write_bytes(output)
        if result.returncode or b"SCRIPT ERROR:" in output or b"ERROR:" in output:
            sys.exit(result.returncode or 1)
