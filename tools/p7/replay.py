"""Run the Windows release with an isolated test pack. No test script goes in the ZIP."""
import argparse
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[2]
GAME = "NieR-Panda"


def run(exe, out, *args, profile=None):
    profile = str(profile or out)
    log = out / "engine.log"
    proc = subprocess.run([exe, "--log-file", log, *args], cwd=exe.parent,
                          env=dict(os.environ, APPDATA=profile, LOCALAPPDATA=profile),
                          timeout=500, capture_output=True)
    data = log.read_text("utf8") if log.exists() else ""
    warnings = [s for s in data.splitlines() if s.startswith("WARNING:")]
    if "--verbose" in args:
        # Two observed diagnostics in verbose mode. Require actual renderer, audio and resource loads.
        required = ["Forward+", "WASAPI: mix_rate", "scenes/game/campaign.tscn",
                    "assets/ui/purge/lake.png", "assets/ui/purge/fonts/NotoSansSC-Regular.otf",
                    "assets/ui/purge/fonts/IBMPlexMono-Regular.ttf", "assets/audio/purge/amb_04.wav"]
        for item in required:
            token = ("Completed load for: 'res://" + item + "'") if "/" in item else item
            if token not in data:
                raise RuntimeError("Incomplete launch: " + item)
        known = ["WARNING: Image format RGB8 not supported by hardware, converting to RGBA8."]
        loader = "WARNING: GENERAL - Message Id Number: 0 | Message Id Name: Loader Message"
        if loader + "\n\twindows_read_data_files_in_registry: Registry lookup failed to get layer manifest files." in data:
            known.append(loader)
        for message in known:
            if message in warnings:
                print(message, flush=True)
                warnings.remove(message)
    if proc.returncode or not data or "ERROR:" in data or warnings:
        raise RuntimeError((exe.name, out.name, proc.returncode, data[-1400:], proc.stderr[-400:]))
    print(out.name, "OK", flush=True)


def test_pack(engine, folder):
    (folder / "project.txt").write_text(
        'config_version=5\n[application]\nconfig/name="NieR:Panda"\n'
        'run/main_scene="res://boot.tscn"\n[rendering]\nrenderer/rendering_method="forward_plus"\n',
        encoding="utf8")
    (folder / "boot.tscn").write_text(
        '[gd_scene format=3]\n[ext_resource type="Script" path="res://tools/p7/boot.gd" id="1"]\n'
        '[node name="Test" type="Node"]\nscript = ExtResource("1")\n', encoding="utf8")
    entries = {"project.godot": folder / "project.txt", "boot.tscn": folder / "boot.tscn"}
    (folder / "empty.cfg").write_bytes(b"list=[]\n")
    entries[".godot/global_script_class_cache.cfg"] = folder / "empty.cfg"
    todo = ["tools/" + n + ".gd" for n in ("p7/boot", "p7/check", "p6_env/background", "p5_wave2/route")]
    while todo:
        name = todo.pop()
        if name not in entries:
            entries[name] = ROOT / name
            todo.extend(re.findall(r'"res://(tools/[^"]+\.gd)"', entries[name].read_text("utf8")))
    manifest = folder / "files.txt"
    manifest.write_text("".join(f"{name}\t{path.as_posix()}\n" for name, path in entries.items()), "utf8")
    run(engine, folder, "--headless", "--path", ROOT, "--script", ROOT / "tools/p7/pack_tests.gd",
        "--", folder / "QA.pck", manifest)


def prepare(engine, package, out):
    out.mkdir(parents=True)
    with zipfile.ZipFile(package) as archive:
        archive.extractall(out / "解压 测试")
    exe, = (out / "解压 测试").rglob("*.exe")
    smoke = out / "standalone"
    smoke.mkdir()
    run(exe, smoke, "--headless", "--quit-after", "120")
    qa = out / "harness"
    qa.mkdir()
    test_pack(engine, qa)
    shutil.copyfile(exe, qa / "QA.exe")
    shutil.copyfile(exe.with_suffix(".pck"), qa / (GAME + ".pck"))
    files = re.findall('"res://([^"]+)"', next(line for line in
        (ROOT / "export_presets.cfg").read_text("utf8").splitlines() if line.startswith("export_files=")))
    (qa / "load.txt").write_text("\n".join(files), "utf8", newline="\n")
    run(qa / "QA.exe", qa, "--headless", "--", qa.as_posix(), "-", "verify", "load")
    print((qa / "load.json").read_text("utf8"))


def route(out, name):
    qa = out / "harness/QA.exe"
    folder = out / name
    folder.mkdir()
    slot = folder / "slot"
    label = "omit" if name == "five" else "all-retry"
    if name in ("timing", "repeat"):
        args = ["--position", "6000,4000", "--rendering-driver", "vulkan",
                "--rendering-method", "forward_plus", "--resolution", "1920x1080"]
        mode = "formal"
    else:
        args = ["--headless", "--fixed-fps", "60"]
        mode = "readback"
    # Exact same app/driver cache profile, independent settings and slot for the repeat.
    profile = out / "timing" if name == "repeat" else folder
    if name == "repeat" and not (profile / "intervals.csv").exists():
        raise ValueError("Run timing before repeat")
    run(qa, folder, *args, "--", folder.as_posix(), slot.as_posix(), mode, label,
        *(["skip-finale"] if name == "five" else []), profile=profile)
    result = json.loads((folder / "results.json").read_bytes())
    print(result["steps"], len(result["checks"]), result["failures"])
    for stage in ("checkpoint", "completed"):
        dest = folder / stage
        dest.mkdir()
        if stage == "checkpoint":
            # Restore the exact generation published before victory, without touching the original slot.
            prior = dest / "slot"
            shutil.copytree(slot, prior, ignore=shutil.ignore_patterns(
                "commit-" + next(folder.glob("completed-*.bin")).stem.split("-")[1]))
        else:
            prior = slot
        run(qa, dest, "--headless", "--", dest.as_posix(), prior.as_posix(), "verify", stage,
            "5" if label == "omit" else "6", profile=folder)
        data = json.loads((dest / (stage + ".json")).read_bytes())
        saved, = folder.glob(("cp" if stage == "checkpoint" else "completed") + "-*.bin")
        if not data["ok"] or data["fingerprint"] != sha256(saved.read_bytes()).hexdigest():
            raise ValueError(stage)
        print(data)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("engine", type=Path)
    parser.add_argument("package", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("steps", nargs="+", choices=["prepare", "five", "six", "window", "timing", "repeat"])
    options = parser.parse_args()
    for step in options.steps:
        if step == "prepare":
            prepare(options.engine.resolve(), options.package.resolve(), options.out.resolve())
        elif step == "window":
            folder = options.out.resolve() / "window"
            folder.mkdir()
            exe, = (folder.parent / "解压 测试").rglob("*.exe")
            run(exe, folder, "--position", "6000,4000", "--verbose", "--quit-after", "360")
        else:
            route(options.out.resolve(), step)
