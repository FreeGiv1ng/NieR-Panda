"""Measure P3-A on the Windows D02 host. Use an empty output directory per attempt."""
import argparse
import csv
import ctypes
from ctypes import wintypes
import datetime
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time


ROOT = Path(__file__).resolve().parents[2]
RUNTIME = ["assets", "scenes", "scripts", "data", "main.tscn", "tools/p3_a/bench.gd", "tools/p3_a/bench.gd.uid"]
DIAGNOSTIC = re.compile(r"ERROR:|WARNING:|leaked|still in use at exit", re.I)


def dump(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def prepare(work, index):
    project = work / "project"
    project.mkdir()
    names = git("ls-files", "--cached", "--others", "--exclude-standard", "-z", "--", *RUNTIME)
    for item in sorted(set(names.decode().split("\0")) - {""}):
        dest = project / item
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / item, dest)
    (project / "project.godot").write_bytes(git("show", ":project.godot" if index else "HEAD:project.godot"))
    hashes = {}
    for p in sorted(project.rglob("*")):
        if p.is_file():
            hashes[p.relative_to(project).as_posix()] = hashlib.sha256(p.read_bytes()).hexdigest()
    return project, hashes


def game_window(pid):
    handles = []
    api = ctypes.windll.user32
    callback = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)

    @callback
    def visit(hwnd, _):
        owner = wintypes.DWORD()
        api.GetWindowThreadProcessId(hwnd, ctypes.byref(owner))
        rect = wintypes.RECT()
        api.GetClientRect(hwnd, ctypes.byref(rect))
        if owner.value == pid and api.IsWindowVisible(hwnd) and rect.right >= 640 and rect.bottom >= 360:
            handles.append((hwnd, rect.right, rect.bottom))
        return True

    api.EnumWindows(visit, 0)
    return handles[0] if handles else None


def entry(cmd, env, work, out):
    from PIL import ImageGrab

    ctypes.windll.user32.SetProcessDPIAware()
    start = time.perf_counter()
    with (work / "entry.txt").open("wb") as log:
        process = subprocess.Popen(cmd + ["--log-file", str(work / "entry-engine.txt")], env=env,
                                   stdout=log, stderr=subprocess.STDOUT)
        try:
            win = None
            while process.poll() is None and time.perf_counter() - start < 30:
                win = game_window(process.pid)
                if win:
                    break
                time.sleep(0.1)
            if not win:
                raise RuntimeError("F5 window not found")
            hwnd, width, height = win
            wait = round(time.perf_counter() - start, 3)
            time.sleep(3)
            image = ImageGrab.grab(window=hwnd)
            image.save(out / "entry-win32.png")
            has_variation = any(lo != hi for lo, hi in image.getextrema())
            if not ctypes.windll.user32.PostMessageW(hwnd, 0x0010, 0, 0):
                raise OSError("WM_CLOSE failed")
            code = process.wait(timeout=30)
            return {"visible_client": [width, height], "pid": process.pid,
                    "first_visible_s": wait, "image_pixels": list(image.size), "win32_image_has_variation": has_variation,
                    "action": "WM_CLOSE", "exit_code": code}
        finally:
            if process.poll() is None:
                process.terminate()
                process.wait(timeout=15)


def diagnostics(work, key, out):
    parts = [(work / name).read_text(encoding="utf-8", errors="replace")
             for name in (key + ".txt", key + "-engine.txt") if (work / name).exists()]
    # Only publish these tool-owned logs, with local roots replaced.
    content = "\n".join(parts)
    for path, label in ((work, "<work>"), (ROOT, "<repo>"), (Path.home(), "<user>")):
        for value in (str(path), path.as_posix()):
            content = re.sub(re.escape(value), label, content, flags=re.I)
    (out / (key + ".log")).write_text(content, encoding="utf-8")
    return DIAGNOSTIC.search(content) is None


def capture_entry(cmd, env, work, out, entry_size):
    from PIL import Image, ImageStat

    # Vulkan swapchains may produce a flat WM_PRINT bitmap. Capture a rendered
    # F5 frame directly without injecting a test script into the entry point.
    frames = work / "frames"
    frames.mkdir()
    with (work / "capture.txt").open("wb") as log:
        process = subprocess.run(cmd + ["--rendering-driver", "vulkan",
                                 "--log-file", str(work / "capture-engine.txt"),
                                 "--write-movie", str(frames / "frame.png"), "--fixed-fps", "60",
                                 "--quit-after", "8"], env=env, stdout=log, stderr=subprocess.STDOUT, timeout=60)
    images = sorted(frames.glob("*.png"))
    if not images:
        raise RuntimeError("The F5 movie writer produced no PNGs")
    shutil.copyfile(images[-1], out / "entry-render.png")
    with Image.open(images[-1]) as img:
        variation = ImageStat.Stat(img.convert("RGB")).stddev
        dimensions = list(img.size)
        valid = dimensions == entry_size and min(variation) > 1
    return {"exit_code": process.returncode, "frames": len(images), "last_frame": images[-1].name,
            "dimensions": dimensions, "rgb_stddev": variation, "usable": valid}


def percentiles(out):
    result = {}
    for label in ("empty", "M", "XL"):
        with (out / (label + ".csv")).open(encoding="utf-8") as handle:
            values = sorted(int(row["interval_us"]) for row in csv.DictReader(handle))
        n = len(values)
        result[label] = {"frames": n, "mean_fps": n * 1e6 / sum(values),
                         "p95_ms": values[math.ceil(n * .95) - 1] / 1000,
                         "p99_ms": values[math.ceil(n * .99) - 1] / 1000,
                         "max_ms": values[-1] / 1000,
                         "over_16_67_ms": sum(v > 16670 for v in values),
                         "over_25_ms": sum(v > 25000 for v in values)}
    return result


def run(options):
    out = options.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    if any(out.iterdir()):
        raise ValueError("Choose a new, empty output directory to preserve prior attempts")
    (ROOT / "build").mkdir(exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="p3a-bench-", dir=ROOT / "build"))
    print(work, flush=True)
    project, hashes = prepare(work, options.index_config)
    dump(out / "sources.json", hashes)
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"):
        dest = work / key
        dest.mkdir()
        env[key] = str(dest)
    cmd = [str(options.godot.resolve()), "--path", str(project)]
    report = {"started": datetime.datetime.now().astimezone().isoformat(), "head": git("rev-parse", "HEAD").decode().strip(),
              "runner_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              "engine_sha256": hashlib.sha256(options.godot.read_bytes()).hexdigest(), "commands": {},
              "adapter_driver_vram": subprocess.check_output(["nvidia-smi", "--query-gpu=name,driver_version,memory.total",
                                                              "--format=csv,noheader"], text=True).strip()}
    try:
        host_query = ("[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)\n"
                      "[ordered]@{cpu=(Get-CimInstance Win32_Processor).Name;"
                      "ram_bytes=(Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory;"
                      "os=(Get-CimInstance Win32_OperatingSystem).Caption} | ConvertTo-Json")
        report["host"] = json.loads(subprocess.check_output(["powershell", "-NoProfile", "-Command", host_query],
                                                           encoding="utf-8"))
        keys = ("import", "entry", "capture") if options.entry_only else ("import", "entry", "capture", "probe")
        for key in keys:
            if key == "entry":
                info = report["entry"] = entry(cmd, env, work, out)
                result = info["exit_code"]
            elif key == "capture":
                info = report["capture"] = capture_entry(cmd, env, work, out, report["entry"]["visible_client"])
                result = info["exit_code"]
            else:
                flags = (["--headless", "--import"] if key == "import" else
                         ["--rendering-driver", "vulkan", "--resolution", "1920x1080",
                          "--script", "res://tools/p3_a/bench.gd", "--", out.as_posix()])
                with (work / (key + ".txt")).open("wb") as log:
                    p = subprocess.run(cmd + ["--log-file", str(work / (key + "-engine.txt"))] + flags,
                                       env=env, stdout=log, stderr=subprocess.STDOUT, timeout=240)
                result = p.returncode
            clean = diagnostics(work, key, out)
            report["commands"][key] = {"exit_code": result, "clean_log": clean}
            if result or not clean or (key == "capture" and not info["usable"]):
                raise RuntimeError(f"{key} failed, see {key}.log")
        if not options.entry_only:
            report["frame_intervals"] = percentiles(out)
    finally:
        dump(out / "run.json", report)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--index-config", action="store_true", help="Use the public staged project.godot before commit")
    parser.add_argument("--entry-only", action="store_true", help="Repeat isolated F5 launch and native frame capture")
    run(parser.parse_args())
