"""Check a checkout against its own tree, then load runtime resources in Godot."""
from collections import Counter
from hashlib import sha1, sha256
from pathlib import Path
import argparse
import json
import os
import re
import subprocess
import wave


def verify(engine, project, out):
    def git(*args):
        return subprocess.check_output(["git", "-C", project, *args]).decode().splitlines()

    tree = {}
    for line in git("ls-tree", "-r", "HEAD"):
        identity, name = line.split("\t", 1)
        tree[name] = identity.split()[2]
    # Some P2 assets still live beside their original test scenes. Follow
    # literal paths across directories, keeping the dynamic audio/font roots.
    roots = ("assets/", "data/", "scenes/game/", "scenes/world/", "scenes/player/", "scripts/")
    seeds = {name for name in tree if name.startswith(roots)} | {"main.tscn", "project.godot"}
    pending = list(seeds)
    files = {}
    while pending:
        name = pending.pop()
        if name in files:
            continue
        assert name in tree, name
        data = (project / name).read_bytes()
        assert data and not data.startswith(b"version https://git-lfs.github.com/"), name
        assert sha1(b"blob %d\0" % len(data) + data).hexdigest() == tree[name], name
        files[name] = sha256(data).hexdigest()
        for suffix in (".uid", ".import"):
            if name + suffix in tree:
                pending.append(name + suffix)
        if name.endswith((".gd", ".gdshader", ".tscn", ".tres", ".godot")):
            for path in re.findall(r"""["']res://([^"']+)["']""", data.decode("utf8")):
                if path.endswith("/"):
                    assert any(entry.startswith(path) for entry in seeds), path
                else:
                    pending.append(path)
    files = dict(sorted(files.items()))
    assert len(files) == len(set(path.lower() for path in files))
    media = {path: digest for path, digest in files.items()
             if path.endswith((".glb", ".png", ".otf", ".ttf", ".svg", ".wav"))}
    assert all(path + ".import" in files for path in media)
    sfx = {name: value for name, value in media.items() if name.endswith(".wav")}
    if "scripts/presentation/campaign_music.gd" in files:
        ledger = project / "docs/evidence/p5-wave2/checks/sfx.sha256"
        assert sfx == {name: digest for digest, name in
                       (row.split() for row in ledger.read_text("utf8").splitlines())}
        assert len(sfx) == 36
        for name in sfx:
            with wave.open(str(project / name)) as audio:
                assert audio.getparams()[:3] == (1, 2, 48000) and audio.getnframes() > 0
        register = (project / "docs/evidence/p5-wave1/RESOURCES.md").read_text("utf8")
        for name in ("NotoSansSC-Regular.otf", "IBMPlexMono-Regular.ttf"):
            assert media["assets/ui/purge/fonts/" + name] in register
        assert media["assets/ui/purge/lake.png"] in register
        for name in ("Noto-OFL.txt", "Plex-OFL.txt"):
            license_file = project / "assets/ui/purge/fonts" / name
            assert "SIL OPEN FONT LICENSE" in license_file.read_text("utf8").upper()
        assert not any(path.endswith((".mp3", ".ogg", ".flac")) for path in files)
    todo = [name for name in files if not name.endswith((".uid", ".import", ".txt", ".godot"))]
    out.mkdir(parents=True)
    manifest = out / "load.txt"
    manifest.write_text("\n".join(todo), "utf8")
    check = subprocess.run([engine, "--headless", "--path", project, "--script",
                            Path(__file__).resolve().with_name("load.gd"), "--", manifest],
                           capture_output=True, env=dict(os.environ, APPDATA=str(out), LOCALAPPDATA=str(out)))
    log = (check.stdout + check.stderr).decode("utf8", "replace")
    (out / "load.log").write_text(log, "utf8")
    assert check.returncode == 0 and "ERROR:" not in log and "WARNING:" not in log, log[-1200:]
    assert json.loads(check.stdout.splitlines()[-1]) == {"loaded": len(todo), "failed": []}
    report = {"commit": git("rev-parse", "HEAD")[0], "verified_blobs": len(files),
              "loaded": len(todo), "types": dict(Counter(Path(n).suffix for n in todo)),
              "referenced_outside_roots": sorted(files.keys() - seeds), "sha256": files}
    (out / "inventory.json").write_text(json.dumps(report, indent=2) + "\n", "utf8")
    print(report["commit"], report["verified_blobs"], report["loaded"], report["types"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ["engine", "project", "out"]:
        parser.add_argument(key, type=Path)
    args = parser.parse_args()
    verify(args.engine, args.project.resolve(), args.out.resolve())
