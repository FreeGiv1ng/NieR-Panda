"""Run the real P3-D HWND or D02 probe with the public configuration in a fresh project."""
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
sys.path.insert(0, str(ROOT / "tools/p3_b"))
import native_run as native

store, win, api = native.bench, native.win, native.api


class AbilityTrial(native.Trial):
    def right(self, down):
        self.window.foreground()
        if down:
            self.check("right free before injection", not api.GetAsyncKeyState(2) & 0x8000)
        win.send_batch([win.mouse_packet(8 if down else 16)])
        if down:
            self.buttons.add(2)
        else:
            self.buttons.discard(2)

    def release(self):
        if 2 in self.buttons:
            win.send_batch([win.mouse_packet(16)])
            self.buttons.discard(2)
        super().release()

    def all_down(self):
        self.key(0x20, True)
        self.right(True)
        self.left(True)

    def run(self):
        cfg = self.sample("formal scene, fresh energy account", "config")
        hwnd = int(cfg["hwnd"])
        owner = wt.DWORD()
        api.GetWindowThreadProcessId(hwnd, ct.byref(owner))
        self.check("owned game, fresh balance 100", owner.value == self.process.pid and cfg["balance"] == 100)
        self.window = win.Session(hwnd, None, None, self.out)
        self.window.focus()
        self.window.resize(960, 720)
        self.pointer(430, 11, False)
        self.right(True)
        self.left(True)
        self.pointer(650, 321, True)
        native.wait(.3)
        self.check("bar press and held re-entry created no mouse action", not any(self.sample("bar to content")["actions"].values()))
        self.release()
        helper = api.CreateWindowExW(0, "EDIT", "P3-D focus", 0x10CF0000,
                                     16, 16, 240, 90, None, None, None, None)
        self.check("owned regular focus helper", bool(helper))
        try:
            self.window.focus(helper)
            api.SetFocus(helper)
            native.wait(.2)
            self.window.focus()
            self.pointer(645, 325, True)
            self.key(native.D, True)
            self.all_down()
            native.wait(.55)
            live = self.sample("all four inputs held; valid dash has completed")
            self.check("single edge abilities and recurring paid shots", live["actions"]["dash"] == live["actions"]["pulse"] == 1
                       and live["actions"]["shot"] >= 2 and live["velocity"][0] > 6 and live["balance"] < 55)
            self.window.foreground()
            win.send_batch([native.physical_key(0x12, True), native.physical_key(0x09, True),
                            native.physical_key(0x09, False), native.physical_key(0x12, False)])
            native.wait(.4)
            self.check("Alt+Tab reached owned ordinary helper", api.GetForegroundWindow() == helper)
            lost = self.sample("blur while D, space, LMB and RMB physically held")
            self.check("focus loss cleared move and hold", not lost["foreground"] and not lost["primary_held"]
                       and lost["move"] == lost["velocity"] == [0,0,0])
            self.release()
            native.wait(1.3)
            resting = self.sample("release all in helper; resources continue")
            self.check("no delayed ability or fire", resting["actions"] == lost["actions"])
            self.check("rest regenerated energy after focus loss", resting["balance"] - lost["balance"] > 12)
        finally:
            api.DestroyWindow(helper)
        self.window.focus()
        native.wait(.3)
        back = self.sample("back to game")
        self.check("restored window and no stale actions", back["focus"] and back["actions"]==lost["actions"] and not back["primary_held"])
        # Wait until the previously paid cooldown has expired before retesting a new press.
        while back["clock"] < live["clock"] + 2.6:
            native.wait(.15)
            back = self.sample("waiting for real pulse cooldown")
        self.pointer(642,323,True)
        self.all_down()
        native.wait(.4)
        fresh = self.sample("new edges after focus restoration")
        self.check("fresh right, left and space accepted", all(fresh["actions"][k]>back["actions"][k] for k in back["actions"]))
        reset = self.sample("reset while all three held", "reset")
        native.wait(.45)
        after = self.sample("new account with old hardware holds")
        self.check("old room/player gone, full new account", reset["old_room_gone"] and reset["old_player_gone"] and after["balance"]==100)
        self.check("held keys did not carry over or replay", not any(after["actions"].values()) and not after["primary_held"])
        self.release()
        start = self.pointer(125, 360, True)
        self.check("aim left before edge batch", start["aim"][0] < -0.7)
        self.window.foreground()
        win.send_batch([native.physical_key(native.D, True), native.physical_key(0x20, True),
                        native.physical_key(native.D, False), native.physical_key(0x20, False)])
        native.wait(.35)
        edge = self.sample("one native batch D down, space down, D up, space up")
        self.check("edge kept +X dash despite release and opposite aim",
                   edge["actions"]["dash"] == 1 and abs(edge["position"][0]-start["position"][0]-3.6) < .01
                   and abs(edge["position"][2]-start["position"][2]) < .01)


def stats(values):
    vals = sorted(values)
    return {"n":len(vals),"mean":sum(vals)/len(vals),"p95":vals[math.ceil(.95*len(vals))-1],
            "p99":vals[math.ceil(.99*len(vals))-1],"max":vals[-1]}


def run(options):
    out = options.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    (ROOT/"build").mkdir(exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="p3d-", dir=ROOT/"build"))
    project, hashes = store.prepare(work, False)
    for path in ["tools/p3_b/native_probe.gd","tools/p3_d/native_probe.gd","tools/p3_d/bench.gd",
                 "tools/p3_d/lab.gd","tools/p3_d/lab.tscn"]:
        dest = project/path
        dest.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(ROOT/path,dest)
        hashes[path]=hashlib.sha256(dest.read_bytes()).hexdigest()
    store.dump(out/"sources.json",hashes)
    env=os.environ.copy()
    for key in ("APPDATA","LOCALAPPDATA","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_DATA_HOME"):
        d=work/key
        d.mkdir()
        env[key]=str(d)
    cmd=[str(options.godot.resolve()),"--path",str(project)]
    report={"probe":options.probe,"monitors":native.monitors(),"samples":[],"assertions":[],
            "engine_sha256":hashlib.sha256(options.godot.read_bytes()).hexdigest(),
            "host_sources":{p.resolve().relative_to(ROOT).as_posix():hashlib.sha256(p.read_bytes()).hexdigest()
                            for p in map(Path,(__file__,native.__file__,win.__file__,store.__file__))}}
    try:
        with (work/"import.txt").open("wb") as f:
            subprocess.run(cmd+["--headless","--import","--log-file",str(work/"import-engine.txt")],env=env,
                           stdout=f,stderr=subprocess.STDOUT,check=True,timeout=150)
        if not store.diagnostics(work,"import",out):
            raise RuntimeError("See import.log")
        cmd += ["--rendering-driver","vulkan","--log-file",str(work/"probe-engine.txt")]
        with (work/"probe.txt").open("wb") as f:
            if options.probe=="bench":
                proc=subprocess.run(cmd+["--resolution","1920x1080","--script","res://tools/p3_d/bench.gd","--",out.as_posix()],
                                    env=env,stdout=f,stderr=subprocess.STDOUT,timeout=150)
                report["exit"]=proc.returncode
                for label in ("reference","graze_density","stress"):
                    with (out/(label+"-frames.csv")).open(encoding="utf8") as stream:
                        frame=stats([int(r["interval_us"]) for r in csv.DictReader(stream)])
                    with (out/(label+"-ticks.csv")).open(encoding="utf8") as stream:
                        ticks=list(csv.DictReader(stream))
                    report[label]={"frame_us":frame,"fps":1e6/frame["mean"],"d02_frame_budget":frame["p95"]<=16670 and frame["p99"]<=25000}
                    for field in ("live","checks","graze_queries","step_us"):
                        report[label][field]=stats([int(row[field]) for row in ticks])
                    ledger = [json.loads(line) for line in (out/(label+"-ledger.jsonl")).read_text(encoding="utf8").splitlines()]
                    rewards = [row for row in ledger if row["kind"] == "graze"]
                    report[label]["rewards"] = {
                        "count":len(rewards),"distinct_ids":len({row["id"] for row in rewards}),
                        "nominal":sum(row["nominal"] for row in rewards),"actual":sum(row["actual"] for row in rewards),
                        "overflow":sum(row["overflow"] for row in rewards),"full_overflow":sum(row["actual"]==0 for row in rewards)}
            else:
                exchange=work/"exchange"
                exchange.mkdir()
                previous=api.GetForegroundWindow()
                cursor=wt.POINT()
                api.GetCursorPos(ct.byref(cursor))
                child=subprocess.Popen(cmd+["--resolution","1280x720","--script","res://tools/p3_d/native_probe.gd","--",exchange.as_posix()],
                                       env=env,stdout=f,stderr=subprocess.STDOUT)
                trial=AbilityTrial(child,exchange,out,report)
                try:
                    trial.run()
                finally:
                    trial.release()
                    if trial.window:
                        api.PostMessageW(trial.window.window,0x0010,0,0)
                    try:
                        child.wait(timeout=3)
                    except subprocess.TimeoutExpired:
                        child.terminate()
                        child.wait(timeout=5)
                    report["exit"]=child.returncode
                    if previous:
                        api.SetForegroundWindow(previous)
                    api.SetCursorPos(cursor.x,cursor.y)
    except Exception as err:
        report["failure"]=str(err)
    finally:
        report["clean_log"]=store.diagnostics(work,"probe",out)
        store.dump(out/"run.json",report)
    print({k:report.get(k) for k in ("probe","exit","failure","clean_log","reference","graze_density","stress")})
    return int(bool(report.get("failure") or report.get("exit") or not report["clean_log"]))


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",required=True,type=Path)
    parser.add_argument("--out",required=True,type=Path)
    parser.add_argument("--probe",required=True,choices=["native","bench"])
    sys.exit(run(parser.parse_args()))

