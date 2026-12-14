"""Build and audit the Windows x64 candidate from a clean Godot 4.7.2 checkout."""
import argparse
from collections import Counter
from hashlib import md5, sha256
import json
from pathlib import Path
import re
import struct
import subprocess
import zipfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = "NieR-Panda"
NAME = GAME + "-v1.0.0-windows-x64"
ICON = "assets/ui/purge/purge.svg"


def digest(data):
    return sha256(data).hexdigest()


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def clean():
    status = subprocess.check_output(["git", "status", "--porcelain"], cwd=ROOT)
    require(not status, "Use a fresh, clean checkout")


def inspect_pck(data):
    # Godot 4.7 standalone PCK v4 with relative offsets and an unencrypted directory.
    magic, fmt, major, minor, patch, flags, base, offset = struct.unpack_from("<4s5I2Q", data)
    require((magic, fmt, major, minor, patch, flags) == (b"GDPC", 4, 4, 7, 2, 2), "PCK header")
    count, = struct.unpack_from("<I", data, offset)
    offset += 4
    files = {}
    for _ in range(count):
        size, = struct.unpack_from("<I", data, offset)
        offset += 4
        path = data[offset:offset + size].rstrip(b"\0").decode()
        offset += size
        pos, length, checksum, mode = struct.unpack_from("<QQ16sI", data, offset)
        offset += 36
        block = data[base + pos:base + pos + length]
        require(not mode and len(block) == length and md5(block).digest() == checksum, path)
        require(path not in files and ".." not in path and not path.startswith("/"), path)
        files[path] = block
    require(offset == len(data), "Trailing PCK data")
    return files


def audit(files):
    preset = (ROOT / "export_presets.cfg").read_text("utf8")
    manifest = next(line for line in preset.splitlines() if line.startswith("export_files="))
    sources = set(re.findall('"res://([^"]+)"', manifest))
    ledger = ROOT / "docs/evidence/p5-wave2/checks/sfx.sha256"
    sounds = {path: sha for sha, path in (row.split() for row in ledger.read_text().splitlines())}
    require(len(sounds) == 36 and set(sounds) == {s for s in sources if s.endswith(".wav")}, "SFX set")
    register = (ROOT / "docs/evidence/p5-wave1/RESOURCES.md").read_text("utf8")
    expected = {"project.binary", ".godot/global_script_class_cache.cfg", ".godot/uid_cache.bin", ICON}
    require(files[ICON] == (ROOT / ICON).read_bytes(), ICON)
    for name in sorted(sources):
        src = (ROOT / name).read_bytes()
        if name in sounds:
            require(digest(src) == sounds[name], name)
        if name.endswith((".otf", ".ttf", ".png")):
            require(digest(src) in register, name)
        if name.endswith((".res", ".gdshader")):
            expected.add(name)
            require(files[name] == src, name)
            continue
        remap = name + (".import" if (ROOT / (name + ".import")).exists() else ".remap")
        target = re.search(rb'path="res://([^"]+)"', files[remap])[1].decode()
        expected.update((remap, target))
        if name.endswith(".wav"):
            require(target.endswith(".sample") and files[target] == (ROOT / target).read_bytes(), name)
    require(set(files) == expected, set(files) ^ expected)
    require(sum(n.endswith(".sample") for n in files) == 36, "Audio payload")
    for name, block in files.items():
        require(not re.search(rb"(?i)res://(?:tools|addons|docs|build)/|godot_mcp|[a-z]:[/\\](?:users|mycode)[/\\]", block), name)
    return len(sources)


def package(engine, out):
    clean()
    out.mkdir(parents=True)
    stage = out / NAME
    stage.mkdir()
    exe = stage / (GAME + ".exe")
    for key, args in [("import", ["--import"]), ("export", ["--export-release", "Windows x64", exe])]:
        proc = subprocess.run([engine, "--headless", "--path", ROOT, *args], cwd=ROOT,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        (out / (key + ".log")).write_bytes(proc.stdout)
        require(proc.returncode == 0 and not re.search(b"ERROR:|WARNING:", proc.stdout), key + ".log")
    clean()
    require(set(stage.iterdir()) == {exe, exe.with_suffix(".pck")}, "Unexpected export output")
    info = subprocess.check_output(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command",
        "(Get-Item -LiteralPath '.\\NieR-Panda.exe').VersionInfo | Select-Object ProductName,"
        "ProductVersion,FileVersion,FileDescription,CompanyName | ConvertTo-Json"], cwd=stage)
    version = json.loads(info)
    require(version["ProductVersion"] == version["FileVersion"] == "1.0.0.0"
            and version["ProductName"] == "NieR:Panda", version)
    pe = exe.read_bytes()
    require(struct.unpack_from("<H", pe, struct.unpack_from("<I", pe, 60)[0]+4)[0] == 0x8664, "x64")
    # Check the six PNG sizes written by the Godot Windows icon exporter in .rsrc.
    start = struct.unpack_from("<I", pe, 60)[0]
    sections = start + 24 + struct.unpack_from("<H", pe, start + 20)[0]
    sizes = set()
    for i in range(struct.unpack_from("<H", pe, start + 6)[0]):
        offset = sections + 40*i
        if pe[offset:offset+8].rstrip(b"\0") == b".rsrc":
            length, pos = struct.unpack_from("<II", pe, offset + 16)
            for match in re.finditer(b"\x89PNG\r\n\x1a\n", pe[pos:pos+length]):
                w, h = struct.unpack_from(">II", pe, pos + match.start() + 16)
                if w == h:
                    sizes.add(w)
    require(sizes.issuperset({16, 32, 48, 64, 128, 256}), "Windows icon")
    files = inspect_pck(exe.with_suffix(".pck").read_bytes())
    count = audit(files)
    fonts = ROOT / "assets/ui/purge/fonts"
    items = {GAME + ".exe": pe, GAME + ".pck": exe.with_suffix(".pck").read_bytes(),
             "PLAY.txt": (HERE / "PLAY.txt").read_bytes()}
    for label, expected in [
        ("Godot-LICENSE.txt", "b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80"),
        ("Godot-COPYRIGHT.txt", "cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d"),
        ("Noto-OFL.txt", "6a73f9541c2de74158c0e7cf6b0a58ef774f5a780bf191f2d7ec9cc53efe2bf2"),
        ("Plex-OFL.txt", "d741e57d5f865e294df801f96b7b5161a88b211df65887e4358d271c9fc5fb4f")]:
        notice = ((fonts if "OFL" in label else HERE) / label).read_bytes().replace(b"\r\n", b"\n")
        require(digest(notice) == expected, label)
        items["notices/" + label] = notice
    archive = out / (NAME + ".zip")
    with zipfile.ZipFile(archive, "x") as z:
        for name, data in items.items():
            z.writestr(zipfile.ZipInfo(NAME + "/" + name), data, zipfile.ZIP_DEFLATED, compresslevel=9)
    with zipfile.ZipFile(archive) as z:
        require(z.namelist() == [NAME + "/" + name for name in items], "ZIP layout")
        for name in items:
            require(items[name] == z.read(NAME + "/" + name), name)
    report = {"archive":archive.name, "bytes":archive.stat().st_size, "sha256":digest(archive.read_bytes()),
              "version":version, "architecture":"x86_64", "icon_px":sorted(sizes), "resources":count, "entries":len(files),
              "types":dict(Counter(Path(n).suffix for n in files)),
              "zip_sha256":{n:digest(d) for n,d in items.items()},
              "pck_sha256":{n:digest(d) for n,d in sorted(files.items())}}
    (out / "package.json").write_text(json.dumps(report, indent=2)+"\n", "utf8", newline="\n")
    (out / "SHA256SUMS.txt").write_text(report["sha256"]+"  "+archive.name+"\n", "ascii", newline="\n")
    print(archive, report["sha256"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("engine", type=Path)
    parser.add_argument("out", type=Path)
    opts = parser.parse_args()
    package(opts.engine.resolve(), opts.out.resolve())
