"""Run the P3-C native Windows input and D02 probes against an isolated public project."""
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

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools" / "p3_b"))
import native_run as native

store = native.bench
win = native.win
api = native.api
wait = native.wait


class CombatTrial(native.Trial):
    def still(self, label, prior, duration=.4):
        wait(duration)
        row = self.sample(label)
        self.check(label, row["payments"] == row["player_shots"] == prior["player_shots"])
        return row

    def run(self):
        cfg = self.sample("new official session", "config")
        hwnd = int(cfg["hwnd"])
        owner = wt.DWORD()
        api.GetWindowThreadProcessId(hwnd, ct.byref(owner))
        self.check("owned HWND; no fixture veto or shot before first input", owner.value == self.process.pid
                   and cfg["default_permit_empty"] and cfg["player_shots"] == 0)
        self.window = win.Session(hwnd, None, None, self.out)
        self.window.focus()
        self.window.resize(960, 720)
        self.pointer(651, 324, True)
        self.left(True)
        wait(.65)
        live = self.sample("paid held fire")
        self.check("each payment produced an actual white shot", live["primary_held"]
                   and live["payments"] == live["player_shots"] >= 2)
        self.left(False)
        self.still("release stops shots", self.sample("after release"))
        self.pointer(452, 12, False)
        self.left(True)
        blocked = self.sample("press in black bar")
        self.still("black bar produces no shots", blocked)
        recovered = self.pointer(652, 324, True)
        self.still("held button re-entry produces no shots", recovered)
        self.left(False)
        helper = api.CreateWindowExW(0, "EDIT", "Combat focus test", 0x10CF0000,
                                     16, 16, 240, 90, None, None, None, None)
        self.check("owned regular Alt+Tab window", helper)
        try:
            self.window.focus(helper)
            api.SetFocus(helper)
            wait(.2)
            self.window.focus()
            self.pointer(651, 324, True)
            self.key(native.D, True)
            self.left(True)
            wait(.4)
            live = self.sample("firing and moving before Alt+Tab")
            self.check("firing resumed", live["player_shots"] > recovered["player_shots"]
                       and live["velocity"][0] > 7)
            self.window.foreground()
            win.send_batch([native.physical_key(0x12, True), native.physical_key(0x09, True),
                            native.physical_key(0x09, False), native.physical_key(0x12, False)])
            wait(.35)
            self.check("Alt+Tab reached owned helper", api.GetForegroundWindow() == helper)
            lost = self.sample("Alt+Tab: buttons still down")
            lost["game_thread"] = native.gui_info(hwnd)
            self.check("focus loss clears intent and velocity", not lost["foreground"] and
                       not lost["primary_held"] and lost["velocity"] == [0, 0, 0])
            lost = self.still("no shots while backgrounded and held", lost)
            self.release()
            self.still("outside release", lost)
        finally:
            api.DestroyWindow(helper)
        self.window.focus()
        wait(.18)
        back = self.still("resume with no stale shot", lost)
        self.check("focus restored", back["focus"] and not back["primary_held"])
        self.pointer(651, 324, True)
        self.left(True)
        wait(.4)
        firing = self.sample("fresh input after focus")
        self.check("fresh press resumes shots", firing["player_shots"] > back["player_shots"])
        reset = self.sample("reset held", "reset")
            self.check("old room and player released; fixture veto cleared", reset["old_room_gone"]
                   and reset["old_player_gone"] and reset["default_permit_empty"])
        self.still("new generation reauthorized, old held request cleared", reset)
        self.release()
        # Reproduce the separately tracked forced-toolwindow case. Foreground HWND
        # can change without a Godot focus notification. Record actual shot impact.
        tool = api.CreateWindowExW(0x80, "EDIT", "Combat tool focus", 0x10CF0000,
                                   16, 16, 240, 90, None, None, None, None)
        self.check("owned toolwindow", tool)
        try:
            self.window.focus()
            self.pointer(651, 324, True)
            self.left(True)
            wait(.3)
            before = self.sample("before programmatic tool activation")
            self.window.focus(tool)
            api.SetFocus(tool)
            wait(.65)
            forced = self.sample("after programmatic tool activation")
            forced["game_thread"] = native.gui_info(hwnd)
            forced["helper_thread"] = native.gui_info(tool)
            self.report["forced_tool"] = dict(foreground_is_helper=api.GetForegroundWindow() == tool,
                game_receives_focus=forced["focus"], additional_shots=forced["player_shots"]-before["player_shots"],
                primary_held=forced["primary_held"])
            self.release()
        finally:
            api.DestroyWindow(tool)
        self.window.focus()


def prepare(out, program):
    out.mkdir(parents=True, exist_ok=True)
    if any(out.iterdir()):
        raise ValueError("Use an empty output directory per attempt")
    (ROOT / "build").mkdir(exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="p3c-" + program + "-", dir=ROOT / "build"))
    project, hashes = store.prepare(work, False)
    paths = ["tools/p3_c/lab.tscn", "tools/p3_c/lab.gd", "tools/p3_c/fixture_shots.gd",
             "tools/p3_c/bench.gd", "tools/p3_c/native_probe.gd", "tools/p3_b/native_probe.gd"]
    for path in paths:
        dest = project / path
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / path, dest)
        hashes[path] = hashlib.sha256(dest.read_bytes()).hexdigest()
    store.dump(out / "sources.json", hashes)
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"):
        folder = work / key
        folder.mkdir()
        env[key] = str(folder)
    return project, env, work


def window_run(cmd, out, env, work, report):
    exchange = work / "exchange"
    exchange.mkdir()
    previous = api.GetForegroundWindow()
    cursor = wt.POINT()
    api.GetCursorPos(ct.byref(cursor))
    with (work / "probe.txt").open("wb") as log:
        child = subprocess.Popen(cmd + ["--resolution", "1280x720", "--script", "res://tools/p3_c/native_probe.gd",
            "--", exchange.as_posix()], env=env, stdout=log, stderr=subprocess.STDOUT)
        trial = CombatTrial(child, exchange, out, report)
        try:
            trial.run()
        finally:
            trial.release()
            if trial.window:
                api.PostMessageW(trial.window.window, 0x0010, 0, 0)
            try:
                child.wait(timeout=3)
            except subprocess.TimeoutExpired:
                child.terminate()
                child.wait(timeout=5)
            if previous:
                api.SetForegroundWindow(previous)
            api.SetCursorPos(cursor.x, cursor.y)
            report["exit"] = child.returncode


def metrics(nums):
    vals = sorted(nums)
    return {"samples": len(vals), "mean": sum(vals) / len(vals),
            "p95": vals[math.ceil(len(vals)*.95)-1], "p99": vals[math.ceil(len(vals)*.99)-1],
            "min": vals[0], "max": vals[-1]}


def run(args):
    out = args.out.resolve()
    project, env, work = prepare(out, args.probe)
    cmd = [str(args.godot.resolve()), "--path", str(project)]
    report = {"method": args.probe, "monitors": native.monitors(), "samples": [], "assertions": []}
    host_tools = [Path(__file__), Path(native.__file__), Path(win.__file__), Path(store.__file__)]
    report["host_sources"] = {p.resolve().relative_to(ROOT).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
                              for p in host_tools}
    report["engine_sha256"] = hashlib.sha256(args.godot.read_bytes()).hexdigest()
    try:
        with (work / "import.txt").open("wb") as log:
            subprocess.run(cmd + ["--headless", "--import", "--log-file", str(work/"import-engine.txt")],
                           env=env, stdout=log, stderr=subprocess.STDOUT, check=True, timeout=120)
        if not store.diagnostics(work, "import", out):
            raise RuntimeError("See import.log")
        cmd += ["--rendering-driver", "vulkan", "--log-file", str(work / "probe-engine.txt")]
        if args.probe == "native":
            window_run(cmd, out, env, work, report)
        else:
            with (work / "probe.txt").open("wb") as log:
                child = subprocess.run(cmd + ["--resolution", "1920x1080", "--script", "res://tools/p3_c/bench.gd",
                    "--", out.as_posix()], env=env, stdout=log, stderr=subprocess.STDOUT, timeout=145)
            report["exit"] = child.returncode
            for load in ["reference", "stress"]:
                with (out / (load+".csv")).open(encoding="utf8") as stream:
                    rows = list(csv.DictReader(stream))
                stats = metrics([int(row["interval_us"]) for row in rows])
                stats["fps"] = 1e6/stats["mean"]
                report[load] = {"frame_us": stats}
                with (out / (load+"-ticks.csv")).open(encoding="utf8") as stream:
                    ticks = list(csv.DictReader(stream))
                for key in ["live", "checks", "step_us"]:
                    report[load][key] = metrics([int(row[key]) for row in ticks])
    except Exception as exc:
        report["failure"] = str(exc)
    finally:
        report["clean_log"] = store.diagnostics(work, "probe", out)
        store.dump(out / "run.json", report)
    print({key: val for key, val in report.items() if key not in ["samples", "assertions"]})
    return int(bool(report.get("failure") or report.get("exit") or not report["clean_log"]))


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--probe", choices=["native", "bench"], required=True)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--out", type=Path, required=True)
    sys.exit(run(p.parse_args()))
