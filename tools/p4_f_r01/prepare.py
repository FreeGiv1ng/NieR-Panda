"""Build the R01 runtime from fixed Git inputs plus the authorized source changes."""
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

BASE = "627873f8457a34d38ab9fe3b74a263351a14d2e3"


def prepare(project):
    previous = json.loads(git("show", BASE + ":docs/evidence/p4-f/inputs.json"))
    names = {row["path"] for row in previous["sources"]}
    changed = set(git("diff", "--name-only", BASE, "--", "scripts", "scenes/game", "tools/p4_f_r01").decode().splitlines())
    for folder in ("scripts", "tools/p4_f_r01"):
        changed.update(git("ls-files", "--others", "--exclude-standard", "--", folder).decode().splitlines())
    paths = sorted(names | changed)
    stream = io.BytesIO(git("cat-file", "--batch", data="".join(BASE + ":" + p + "\n" for p in paths).encode()))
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
    assert all(r["sha256"] == r["copy_sha256"] for r in rows)
    frozen = {r["path"]: r["git_blob"] for r in rows if r["path"].startswith("assets/")}
    assert len(frozen) == 56 and frozen == previous["frozen"]
    write(project.parent / "inputs.json", dict(parent=BASE, p2=previous["p2"], frozen=frozen, sources=rows))
    print(len(rows), "inputs; 56 frozen assets", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    parser.add_argument("--godot", type=Path)
    args = parser.parse_args()
    target = args.project.resolve()
    prepare(target)
    if args.godot:
        profile = target.parent / "import-profile"
        profile.mkdir(exist_ok=True)
        proc = subprocess.run([str(args.godot), "--headless", "--path", str(target), "--log-file",
                               str(profile/"engine.log"), "--import"], capture_output=True,
                              env=dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile)))
        log = proc.stdout + proc.stderr
        (profile/"import.log").write_bytes(log)
        raise SystemExit(proc.returncode or int(b"SCRIPT ERROR:" in log or b"ERROR:" in log))
