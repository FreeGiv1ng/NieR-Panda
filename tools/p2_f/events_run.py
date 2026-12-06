"""Export a clean F.2 fixture, import it, and capture the two decoration grades on Vulkan."""
import argparse
import hashlib
import json
import io
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
FIXED = "b6dd82c5567a3b735a500474c667ea1585a0b0dc"


def main(engine, navigation=False):
    base = ROOT / "build"
    base.mkdir(exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="f2-", dir=base))
    project = work / "project"
    raw = work / "raw"
    blob = subprocess.check_output(["git", "archive", "--format=zip", FIXED, "assets", "scenes",
                                   "main.tscn", "project.godot"], cwd=ROOT)
    with zipfile.ZipFile(io.BytesIO(blob)) as fixed:
        fixed.extractall(project)
    files = [*ROOT.glob("scenes/visual_tests/p2_f/concurrency*"),
             *ROOT.glob("tools/p2_f/events_capture.gd*")]
    if navigation:
        files = sorted(p for sub in ("scenes/visual_tests/p2_f", "tools/p2_f") for p in (ROOT/sub).rglob("*")
                       if p.is_file() and p.suffix in {".gd",".uid",".tscn",".wav",".import",".json"})
    digests = {}
    for source in files:
        dest = project / source.relative_to(ROOT)
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, dest)
        digests[source.relative_to(ROOT).as_posix()] = hashlib.sha256(dest.read_bytes()).hexdigest()
    env = os.environ.copy()
    for key in ["APPDATA", "LOCALAPPDATA"]:
        folder = work / key
        folder.mkdir()
        env[key] = str(folder)
    print(work, flush=True)
    runs = [
        ("import", ["--headless", "--import"]),
        ("capture", ["--rendering-driver", "vulkan", "--resolution", "1920x1080", "--disable-vsync",
                     "--script", "res://tools/p2_f/events_capture.gd", "--", str(raw)])]
    if navigation:
        runs[1] = ("navigation", ["--headless","--script","res://tools/p2_f/events_navigation.gd","--",str(work/"navigation.json")])
    for label, args in runs:
        log = work / (label + ".txt")
        with log.open("wb") as stream:
            p = subprocess.run([engine, "--path", str(project), "--log-file", str(work / (label + ".log")), *args],
                               env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=600)
        text = log.read_text(encoding="utf-8", errors="replace")
        issues = [s for s in text.splitlines() if any(v in s for v in ["ERROR:", "WARNING:", "leaked", "still in use"])]
        print(label, p.returncode, issues[:20], flush=True)
        if issues or p.returncode:
            raise RuntimeError(text[-1600:])
        if label == "import":
            for source in files:
                if source.suffix == ".gd" and (source.name.startswith("events_") or source.stem == "concurrency"):
                    uid = source.with_suffix(".gd.uid")
                    if not uid.exists():
                        shutil.copyfile(project / uid.relative_to(ROOT), uid)
    if navigation:
        report = json.loads((work/"navigation.json").read_text(encoding="utf-8"))
        report["commit"] = FIXED
        report["overlay_sha256"] = digests
        report["fresh_headless_import"] = True
        dest = ROOT/"docs/evidence/p2-f/events/navigation.json"
        dest.write_text(json.dumps(report, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
        print("Verified navigation", dest)
    else:
        print("Verified raster source", raw)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--navigation", action="store_true",help="Use headless engine for F2/F9 round trip.")
    args = parser.parse_args()
    main(args.godot, args.navigation)
