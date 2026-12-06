"""Exercise the production player through a foreground Windows game window.

Use an empty output directory per attempt. Leave the mouse and keyboard idle
until the probe returns control. No system DPI or desktop configuration changes.
"""
import argparse
import csv
import ctypes as ct
from ctypes import wintypes as wt
import hashlib
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools" / "p2_b"))
import native_window as win

sys.path.insert(0, str(ROOT / "tools" / "p3_a"))
import bench

api = win.user
D = ord("D")


def wait(seconds):
    # The Win32 helper shares this thread with the host.
    msg = wt.MSG()
    end = time.perf_counter() + seconds
    while time.perf_counter() < end:
        while api.PeekMessageW(ct.byref(msg), None, 0, 0, 1):
            api.TranslateMessage(ct.byref(msg))
            api.DispatchMessageW(ct.byref(msg))
        time.sleep(.005)


def distance(a, b):
    return math.dist(a, b)


def physical_key(vk, down):
    scan = api.MapVirtualKeyW(vk, 0)
    flags = 0x0008 | (0 if down else 0x0002)  # KEYEVENTF_SCANCODE
    return win.NativeInput(1, win.InputData(key=win.KeyInput(0, scan, flags, 0, 0)))


class GuiThreadInfo(ct.Structure):
    _fields_ = [("size", wt.DWORD), ("flags", wt.DWORD)] + [
        (name, wt.HWND) for name in ("active", "focus", "capture", "menu", "move", "caret")
    ] + [("caret_rect", wt.RECT)]


def gui_info(hwnd):
    info = GuiThreadInfo()
    info.size = ct.sizeof(info)
    tid = api.GetWindowThreadProcessId(hwnd, None)
    if not api.GetGUIThreadInfo(tid, ct.byref(info)):
        return {}
    return {k: int(getattr(info, k) or 0) for k in ("active", "focus", "capture", "flags")}


def monitors():
    found = []
    callback = ct.WINFUNCTYPE(wt.BOOL, wt.HANDLE, wt.HDC, ct.POINTER(wt.RECT), wt.LPARAM)

    @callback
    def visit(handle, _, rect_ptr, __):
        rect = rect_ptr.contents
        x, y = wt.UINT(), wt.UINT()
        code = ct.windll.shcore.GetDpiForMonitor(wt.HANDLE(handle), 0, ct.byref(x), ct.byref(y))
        found.append({"rect": [rect.left, rect.top, rect.right, rect.bottom],
                      "effective_dpi": [x.value, y.value], "hresult": code})
        return True

    api.EnumDisplayMonitors(None, None, visit, 0)
    return found


class Trial:
    def __init__(self, process, exchange, out, report):
        self.process = process
        self.exchange = exchange
        self.out = out
        self.report = report
        self.index = 0
        self.keys = set()
        self.buttons = set()
        self.window = None

    def sample(self, label, op="sample", **args):
        self.index += 1
        req = {"id": self.index, "op": op, **args}
        start = time.perf_counter_ns()
        temp = self.exchange / "command.part"
        temp.write_text(json.dumps(req), encoding="utf-8")
        temp.replace(self.exchange / f"command-{self.index}.json")
        dest = self.exchange / f"{self.index}.json"
        deadline = time.monotonic() + (25 if self.index == 1 else 7)
        while not dest.exists() and self.process.poll() is None and time.monotonic() < deadline:
            wait(.015)
        if not dest.exists():
            raise RuntimeError(f"No reply for {label}, exit={self.process.poll()}")
        row = json.loads(dest.read_text(encoding="utf-8"))
        row.update(label=label, command=req, host_start_ns=start, host_end_ns=time.perf_counter_ns())
        if self.window:
            row.update(native_client=list(self.window.client()), win_dpi=api.GetDpiForWindow(self.window.window),
                       foreground=api.GetForegroundWindow() == self.window.window)
        self.report["samples"].append(row)
        return row

    def check(self, label, ok):
        self.report["assertions"].append({"label": label, "pass": bool(ok)})
        if not ok:
            raise RuntimeError(label)

    def key(self, vk, down):
        self.window.foreground()
        if down:
            self.check(f"key {vk} free before injection", not (api.GetAsyncKeyState(vk) & 0x8000))
        win.send_batch([physical_key(vk, down)])
        if down:
            self.keys.add(vk)
        else:
            self.keys.discard(vk)

    def left(self, down):
        self.window.foreground()
        if down:
            self.check("left button free before injection", not (api.GetAsyncKeyState(1) & 0x8000))
        win.send_batch([win.mouse_packet(2 if down else 4)])
        if down:
            self.buttons.add(1)
        else:
            self.buttons.discard(1)

    def release(self):
        # Only release inputs that this process actually pressed.
        for vk in self.keys:
            win.send_batch([physical_key(vk, False)])
        for _ in self.buttons:
            win.send_batch([win.mouse_packet(4)])
        self.keys.clear()
        self.buttons.clear()

    def pointer(self, x, y, valid, last=None):
        before = self.sample("before cursor move")
        actual = self.window.mouse(x, y)
        wait(.08)
        row = self.sample(f"pointer {x},{y}")
        row["intended_xy"] = [x, y]
        row["win32_observed_xy"] = actual
        native_w, native_h = self.window.client()
        w, h = row["client"]
        size_ok = [native_w, native_h] == [w, h]
        if row["window_mode"] == 3:
            # Windows borderless fullscreen can extend its HWND by two rows.
            # Validate against a physical monitor and keep raw HWND extents.
            displays = [m["rect"] for m in self.report["monitors"]]
            size_ok = ([w, h] in [[r-l, b-t] for l,t,r,b in displays] and
                       0 <= native_w-w <= 2 and 0 <= native_h-h <= 2)
        scale = min(w / 1920, h / 1080)
        # Godot rounds the margins to native pixels (odd client extents).
        expected_origin = [(w - 1920 * scale) / 2, (h - 1080 * scale) / 2]
        expected = [(x - row["origin_px"][0]) / scale, (y - row["origin_px"][1]) / scale]
        self.check("native cursor/client, engine rect and validity", actual == [x, y] and
                   size_ok and distance(expected_origin, row["origin_px"]) <= 1.01
                   and distance([1920 * scale, 1080 * scale], row["content_size_px"]) <= 1.6
                   and row["pointer_valid"] is valid)
        if valid:
            self.check("logical pointer matches physical pixel", distance(expected, row["player_pointer_logical"]) < 3)
            # Independent pinhole reference from DEC-105, fixed R1 at unit scale.
            u, v = expected
            top = math.tan(math.radians(34.5) / 2)
            angle = math.radians(68)
            sx, sy = (u / 960 - 1) * (16/9) * top, (1-v/540) * top
            dy = -math.sin(angle) + sy * math.cos(angle)
            dz = -math.cos(angle) - sy * math.sin(angle)
            t = -33.378619 / dy
            ref = [t*sx, 0, 15.385837 + t*dz]
            row["expected_ground"] = ref
            self.check("ground ray within 0.09 world units", distance(ref, row["aim_point"]) < .09)
        else:
            self.check("black bar retained aim", distance(row["aim"], (last or before)["aim"]) < 1e-5)
        return row

    def layout(self, label, dims=None):
        if dims:
            self.window.resize(*dims)
        w, h = map(int, self.sample(label + " layout")["client"])
        scale = min(w/1920, h/1080)
        x0, y0 = round((w - 1920*scale)/2), round((h - 1080*scale)/2)
        self.pointer(w//2, h//2, True)
        self.left(True)
        wait(.06)
        self.check(label + " legal press", self.sample("valid held")["primary_held"])
        self.left(False)
        wait(.06)
        self.check(label + " release", not self.sample("released")["primary_held"])
        self.pointer(x0+3, y0+3, True)
        last = self.pointer(w-x0-4, h-y0-4, True)
        if x0 > 5 or y0 > 5:
            x, y = (2, h//2) if x0 > 5 else (w//2, 2)
            self.pointer(x, y, False, last)
            self.left(True)
            wait(.06)
            self.check(label + " black bar ignores held click", not self.sample("invalid held")["primary_held"])
            row = self.pointer(w//2, h//2, True)
            self.check(label + " re-entry needs fresh press", not row["primary_held"])
            self.left(False)
        self.pointer(w//2+60, h//2, True)

    def run(self):
        config = self.sample("production entry ready", "config")
        hwnd = int(config["hwnd"])
        owner = wt.DWORD()
        api.GetWindowThreadProcessId(hwnd, ct.byref(owner))
        self.check("host owns game window", owner.value == self.process.pid)
        self.window = win.Session(hwnd, None, None, self.out)
        self.window.focus()
        self.layout("16:9", (1280, 720))
        self.layout("4:3", (960, 720))
        self.layout("wide odd client", (1721, 721))
        self.sample("enter fullscreen", "fullscreen", on=True)
        self.layout("fullscreen")
        self.sample("restore window", "fullscreen", on=False)
        self.layout("restored client", (1200, 900))
        for mon in self.report["monitors"]:
            if mon["hresult"] == 0 and mon["effective_dpi"][0] != api.GetDpiForWindow(hwnd):
                x, y, _, _ = mon["rect"]
                self.window.foreground()
                self.check("move to additional DPI", api.SetWindowPos(hwnd, None, x+40, y+40, 0, 0, 5))
                wait(.5)
                self.check("window adopts additional DPI", api.GetDpiForWindow(hwnd) == mon["effective_dpi"][0])
                self.layout("additional DPI")

        # Establish a real Alt+Tab pair: a normal top-level window directly
        # precedes this game in the switcher. No caller-owned window gets text.
        helper = api.CreateWindowExW(0, "EDIT", "P3-B focus test", 0x10CF0000,
                                     16, 16, 240, 90, None, None, None, None)
        self.check("owned focus helper", helper)
        try:
            self.window.focus(helper)
            api.SetFocus(helper)
            self.check("helper receives initial keyboard focus", api.GetFocus() == helper)
            wait(.2)
            self.window.focus()
            self.pointer(710, 400, True)
            self.key(D, True)
            self.left(True)
            wait(.25)
            live = self.sample("movement and held button before blur")
            self.check("player actively moving and holding", live["velocity"][0] > 7 and live["primary_held"])
            self.window.foreground()
            win.send_batch([physical_key(0x12, True), physical_key(0x09, True),
                            physical_key(0x09, False), physical_key(0x12, False)])
            wait(.6)
            self.check("Alt+Tab foreground is owned helper", api.GetForegroundWindow() == helper)
            lost = self.sample("foreground helper, inputs still physically down")
            lost["helper_hwnd"] = helper
            lost["helper_thread"] = gui_info(helper)
            lost["game_thread"] = gui_info(hwnd)
            self.check("loss clears velocity direction and request", not lost["foreground"] and
                       lost["velocity"] == lost["move"] == [0, 0, 0] and not lost["primary_held"])
            self.check("only helper gets background release", api.GetForegroundWindow() == helper)
            self.release()
            wait(.15)
        finally:
            api.DestroyWindow(helper)
        self.window.focus()
        wait(.18)
        recovered = self.sample("regained focus after outside key/button up", "focus_log")
        self.check("focus restored without residual move/click", recovered["focus"] and
                   recovered["position"] == lost["position"] and not recovered["primary_held"] and
                   recovered["velocity"] == [0, 0, 0] and
                   any([e["focus"] for e in recovered[k]][-2:] == [False, True]
                       for k in ("focus_changes", "app_events")))
        self.pointer(710, 400, True)
        self.key(D, True)
        self.left(True)
        wait(.22)
        self.check("fresh input accepted", self.sample("fresh input after focus")["primary_held"])
        reset = self.sample("session reset while inputs held", "reset")
        wait(.3)
        settled = self.sample("new player with old keys held")
        self.check("reset clears player and input references", reset["reset_ok"] and reset["old_player_gone"] and
                   reset["old_room_gone"] and settled["position"] == [-1, 0, 6] and
                   settled["move"] == settled["velocity"] == [0, 0, 0] and not settled["primary_held"])
        self.release()
        self.window.resize(1920, 1080)
        self.pointer(1513, 442, True)
        wait(.6)
        self.key(D, True)
        start = self.sample("moving sample begin", "start_frames")
        wait(1.05)
        end = self.sample("moving sample end", "end_frames")
        self.release()
        self.check("sampling during actual continuous displacement", end["position"][0]-start["position"][0] > 5)
        sample = self.sample("GPU game frame", "shot")
        self.check("viewport PNG written", sample["png_error"] == 0)
        shutil.copyfile(self.exchange / "room.png", self.out / "room.png")
        shutil.copyfile(self.exchange / "frames.csv", self.out / "frames.csv")
        with (self.out / "frames.csv").open(encoding="utf-8") as f:
            intervals = sorted(int(row["interval_us"]) for row in csv.DictReader(f))
        n = len(intervals)
        self.check("matched positive callback intervals", n == end["intervals"] and n > 20 and intervals[0] > 0)
        self.report["moving_frames"] = {"intervals": n, "mean_fps": n*1e6/sum(intervals),
                                       "p95_ms": intervals[math.ceil(.95*n)-1] / 1000,
                                       "p99_ms": intervals[math.ceil(.99*n)-1] / 1000}


def run(engine, out):
    out.mkdir(parents=True, exist_ok=True)
    if any(out.iterdir()):
        raise ValueError("Use an empty attempt directory")
    (ROOT / "build").mkdir(exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="p3b-native-", dir=ROOT / "build"))
    project, hashes = bench.prepare(work, False)
    probe = Path("tools/p3_b/native_probe.gd")
    (project/probe.parent).mkdir(parents=True, exist_ok=True)
    shutil.copyfile(ROOT/probe, project/probe)
    hashes[probe.as_posix()] = hashlib.sha256((project/probe).read_bytes()).hexdigest()
    bench.dump(out/"sources.json", hashes)
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"):
        folder = work/key
        folder.mkdir()
        env[key] = str(folder)
    exchange = work/"exchange"
    exchange.mkdir()
    cmd = [str(engine), "--path", str(project)]
    subprocess.run(cmd + ["--headless", "--import", "--log-file", str(work/"import.log")],
                   stdout=subprocess.DEVNULL, stderr=subprocess.STDOUT, check=True, env=env, timeout=180)
    report = {"method": "Win32 SendInput to foreground child HWND and native owned helper focus change",
              "monitors": monitors(), "assertions": [], "samples": []}
    old_foreground = api.GetForegroundWindow()
    cursor = wt.POINT()
    api.GetCursorPos(ct.byref(cursor))
    with (work/"probe.txt").open("wb") as log:
        proc = subprocess.Popen(cmd + ["--resolution", "1280x720", "--rendering-driver", "vulkan",
                                      "--script", "res://" + probe.as_posix(), "--log-file", str(work/"probe-engine.txt"),
                                      "--", exchange.as_posix()], stdout=log, stderr=subprocess.STDOUT, env=env)
        trial = Trial(proc, exchange, out, report)
        try:
            trial.run()
        except Exception as err:
            report["failure"] = str(err)
        finally:
            trial.release()
            if trial.window:
                api.PostMessageW(trial.window.window, 0x0010, 0, 0)
            try:
                proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                proc.terminate()
                proc.wait(timeout=5)
            if old_foreground:
                api.SetForegroundWindow(old_foreground)
            api.SetCursorPos(cursor.x, cursor.y)
    report["exit"] = proc.returncode
    report["clean_log"] = bench.diagnostics(work, "probe", out)
    bench.dump(out/"run.json", report)
    print({k:report.get(k) for k in ("exit", "failure", "moving_frames", "clean_log")}, flush=True)
    return int("failure" in report or proc.returncode or not report["clean_log"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path, help="Windows Godot GUI executable")
    parser.add_argument("--out", required=True, type=Path)
    options = parser.parse_args()
    sys.exit(run(options.godot.resolve(), options.out.resolve()))
