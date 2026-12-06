"""Exercise the F lab via foreground Win32 input and reopen its isolated slot."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/p3_d"))
from native_d import AbilityTrial, native, win, api, store


class RecoveryTrial(AbilityTrial):
    def tap(self, key):
        self.key(key, True)
        self.key(key, False)
        native.wait(.09)

    def click(self, label):
        row = self.sample("buttons for " + label)
        point = next(b["client_center"] for b in row["buttons"] if b["label"] == label)
        self.window.mouse(*(round(i) for i in point))
        native.wait(.05)
        self.left(True)
        native.wait(.05)
        self.left(False)
        native.wait(.14)
        return self.sample(label)

    def launch(self):
        cfg = self.sample("isolated recovery scene ready", "config")
        hwnd = int(cfg["hwnd"])
        owner = wintypes.DWORD()
        api.GetWindowThreadProcessId(hwnd, ctypes.byref(owner))
        self.check("own game before native inputs", owner.value == self.process.pid)
        self.window = win.Session(hwnd, None, None, self.out)
        self.window.focus()
        self.window.resize(960, 720)
        native.wait(.25)
        self.window.focus()
        return cfg

    def run(self):
        self.launch()
        self.window.mouse(450, 25)
        native.wait(.12)
        self.check("4:3 black bar invalid", not self.sample("bar")["pointer_valid"])
        self.right(True)
        self.left(True)
        self.window.mouse(690, 330)
        native.wait(.12)
        bar = self.sample("held re-entry")
        self.check("bar press cannot fire or cleanse", not bar["primary_held"] and not any(bar["actions"].values()))
        self.release()
        helper = api.CreateWindowExW(0, "EDIT", "Recovery focus probe", 0x10CF0000,
                                     16, 16, 240, 90, None, None, None, None)
        self.check("owned focus helper", bool(helper))
        try:
            self.window.focus(helper)
            api.SetFocus(helper)
            native.wait(.15)
            self.window.focus()
            self.key(ord("D"), True)
            self.left(True)
            native.wait(.13)
            live = self.sample("moving and firing before Alt+Tab")
            self.check("paid fire during real movement", live["primary_held"] and live["actions"]["shot"] > 0)
            self.window.foreground()
            win.send_batch([native.physical_key(0x12, True), native.physical_key(0x09, True),
                            native.physical_key(0x09, False), native.physical_key(0x12, False)])
            native.wait(.45)
            self.check("Alt+Tab reached owned normal window", api.GetForegroundWindow() == helper)
            lost = self.sample("focus lost while held")
            self.release()
            self.check("focus loss stops movement and fire", not lost["primary_held"] and lost["move"] == [0,0,0])
        finally:
            api.DestroyWindow(helper)
        self.window.focus()
        native.wait(.12)
        self.key(ord("W"), True)
        native.wait(.34)
        self.key(ord("W"), False)
        native.wait(.2)
        near = self.sample("walked to checkpoint")
        self.check("STORY active interaction", near["hint"] == "CP-01")
        self.tap(ord("E"))
        a = self.sample("checkpoint modal")
        self.check("required point has confirm and cancel only", [b["label"] for b in a["buttons"]] == ["修复并记录","取消"])
        self.window.mouse(60, 520)
        self.key(ord("A"), True)
        self.key(0x20, True)
        self.right(True)
        self.left(True)
        native.wait(.4)
        b = self.sample("held combat inputs during confirmation")
        self.check("all logic including recovery paused", a["step"] == b["step"] and a["clock"] == b["clock"]
                   and a["position"] == b["position"] and a["energy"] == b["energy"] and a["actions"] == b["actions"])
        self.tap(0x1B)
        native.wait(.18)
        c = self.sample("cancel while combat inputs held")
        self.check("cancel and no latent presses", c["page"] == "" and c["actions"] == a["actions"]
                   and not c["primary_held"] and c["position"] == b["position"] and c["latest"] == "empty")
        self.release()
        self.tap(ord("Y"))
        self.tap(ord("E"))
        failed = self.click("修复并记录")
        self.check("actual candidate open error shown without commit", failed["latest"] == "empty"
                   and "open_candidate" in failed["feedback"] and failed["modal"] == "checkpoint")
        self.sample("checkpoint failure screenshot", "shot", name="checkpoint")
        shutil.copyfile(self.exchange / "checkpoint.png", self.out / "checkpoint.png")
        committed = self.click("修复并记录")
        self.check("retry same point commits once", committed["latest"] == "checkpoint" and committed["page"] == "")
        self.tap(ord("V"))
        self.check("real inter-room entry", self.sample("entered DATA")["room"] == "R1")
        self.key(ord("S"), True)
        self.tap(0x1B)
        self.click("加载最近检查点")
        recovered = self.click("确认加载")
        native.wait(.22)
        held = self.sample("physical S still held")
        self.check("unified actual load and no stale movement", held["room"] == "STORY" and held["generation"] > committed["generation"]
                   and held["position"] == recovered["position"] and not any(held["actions"].values()) and held["move"] == [0,0,0])
        self.release()
        timing = held["restore"]
        self.check("new control plus first drawn frame under 3 seconds",
                   0 <= timing["control_us"] - timing["confirm_us"] <= timing["draw_us"] - timing["confirm_us"] < 3_000_000)
        self.report["manual_restore_us"] = timing
        self.sample("restored engine screenshot", "shot", name="restored")
        shutil.copyfile(self.exchange / "restored.png", self.out / "restored.png")

    def restart(self):
        self.launch()
        cfg = self.sample("new process presents committed slot")
        self.check("restart waits for actual continue", cfg["page"] == "startup" and cfg["latest"] == "checkpoint")
        resumed = self.click("继续游戏")
        self.check("reopened slot at saved position, full life and resource", resumed["page"] == ""
                   and resumed["room"] == "STORY" and resumed["position"] == [0,0,1.5] and resumed["hp"] == 5 and resumed["energy"] == 100)


def prepare(work, output, extra_files=()):
    project, hashes = store.prepare(work, False)
    for relative in list((ROOT / "tools/p3_f").glob("*.gd")) + [ROOT/"tools/p3_f/lab.tscn", ROOT/"tools/p3_b/native_probe.gd", *extra_files]:
        name = relative.relative_to(ROOT)
        dest = project / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(relative, dest)
        hashes[name.as_posix()] = hashlib.sha256(dest.read_bytes()).hexdigest()
    store.dump(output/"sources.json", hashes)
    env = os.environ.copy()
    for key in ("APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME"):
        (work/key).mkdir()
        env[key] = str(work/key)
    return project, env


def run(engine, out, trial_type=RecoveryTrial, script="res://tools/p3_f/native_probe.gd", extra_files=()):
    out.mkdir(parents=True, exist_ok=False)
    (ROOT/"build").mkdir(exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="recovery-win-", dir=ROOT/"build"))
    project, env = prepare(work, out, extra_files)
    cmd = [str(engine), "--path", str(project)]
    with (work/"import.txt").open("wb") as log:
        subprocess.run(cmd+["--headless","--import","--log-file",str(work/"import-engine.txt")], env=env,
                       stdout=log,stderr=subprocess.STDOUT,check=True,timeout=160)
    if not store.diagnostics(work,"import",out):
        return 1
    previous = api.GetForegroundWindow()
    cursor = wintypes.POINT()
    api.GetCursorPos(ctypes.byref(cursor))
    report = {"method":"Win32 SendInput to owned foreground process, two fresh engine processes",
              "samples":[],"assertions":[],"monitors":native.monitors()}
    try:
        for label in ("probe","restart"):
            exchange = work / (label+"-exchange")
            exchange.mkdir()
            with (work/(label+".txt")).open("wb") as log:
                proc = subprocess.Popen(cmd+["--resolution","1280x720","--rendering-driver","vulkan",
                    "--script",script,"--log-file",str(work/(label+"-engine.txt")),
                    "--",str(exchange),str(work/"slot")],env=env,stdout=log,stderr=subprocess.STDOUT)
                trial = trial_type(proc,exchange,out,report)
                try:
                    (trial.run if label=="probe" else trial.restart)()
                finally:
                    trial.release()
                    if trial.window:
                        api.PostMessageW(trial.window.window,0x0010,0,0)
                    try:
                        proc.wait(timeout=3)
                    except subprocess.TimeoutExpired:
                        proc.terminate()
                        proc.wait(timeout=5)
                    report[label+"_exit"] = proc.returncode
                    report[label+"_clean"] = store.diagnostics(work,label,out)
    except Exception as err:
        report["failure"] = str(err)
    finally:
        if previous:
            api.SetForegroundWindow(previous)
        api.SetCursorPos(cursor.x,cursor.y)
        store.dump(out/"run.json", report)
    print({k:report.get(k) for k in ("failure","probe_exit","restart_exit","manual_restore_us")})
    return int("failure" in report or not all(report.get(k) for k in ("probe_clean","restart_clean")))


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True)
    args=parser.parse_args()
    sys.exit(run(args.godot.resolve(),args.out.resolve()))
