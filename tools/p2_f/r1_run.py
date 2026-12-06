"""Run the D02 two-load frame pacing matrix on an interactive Windows desktop."""
import argparse
from contextlib import ExitStack
import ctypes as C
from ctypes import wintypes as W
import datetime as dt
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import zipfile

from run_target import BASE, DANGERS, ROOT, digest, environment, write_json

FIRST = "7dbc7f525cc9e09b0237644800d2086cb939ae396bf1b6b57b0e6cbefce8a0ae"
GODOT = Path(ROOT.anchor) / "Godot/Godot_v4.7.2-stable_win64.exe"
PRESENT = Path(os.environ["ProgramFiles"]) / "NVIDIA Corporation/FrameViewSDK/bin/PresentMon_x64.exe"
PROBE = "tools/p2_f/r1_measure.gd"
NO_CONSOLE = subprocess.CREATE_NO_WINDOW


def utc():
    return dt.datetime.now(dt.timezone.utc).isoformat()


def prepare(work, engine, first_look):
    project = work / "project"
    archive = subprocess.check_output(["git", "archive", "--format=zip", BASE,
                                       "main.tscn", "project.godot", "assets", "scenes"], cwd=ROOT)
    with zipfile.ZipFile(io.BytesIO(archive)) as z:
        z.extractall(project)
        fixed = {n: hashlib.sha256(z.read(n)).hexdigest() for n in z.namelist() if not n.endswith("/")}
    if digest(first_look) != FIRST:
        raise ValueError("First-look archive does not match the independently reviewed ZIP")
    with zipfile.ZipFile(first_look) as z:
        fixture = {n: hashlib.sha256(z.read(n)).hexdigest() for n in z.namelist()
                   if n.startswith("scenes/visual_tests/p2_f/") and not n.endswith("/")}
        for n in fixture:
            z.extract(n, project)
    (project / PROBE).parent.mkdir(parents=True)
    shutil.copyfile(ROOT / PROBE, project / PROBE)
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"):
        (work / key).mkdir()
        env[key] = str(work / key)
    cmd = [str(engine), "--path", str(project)]
    result = subprocess.run(cmd + ["--headless", "--import", "--log-file", str(work/"import.log")],
                            env=env, capture_output=True, timeout=180)
    diagnostics = (result.stdout + result.stderr).decode("utf8", "replace")
    diagnostics += (work/"import.log").read_text(encoding="utf8", errors="replace")
    if result.returncode or DANGERS.search(diagnostics):
        raise RuntimeError(diagnostics[-3000:])
    return project, fixed, fixture, cmd, env


kernel = C.windll.kernel32
user = C.windll.user32
user.GetWindowThreadProcessId.argtypes = [W.HWND, C.POINTER(W.DWORD)]
kernel.OpenThread.argtypes = [W.DWORD, W.BOOL, W.DWORD]
kernel.OpenThread.restype = W.HANDLE
kernel.CloseHandle.argtypes = [W.HANDLE]
kernel.GetThreadTimes.argtypes = [W.HANDLE] + [C.POINTER(W.FILETIME)] * 4
kernel.GetProcessTimes.argtypes = kernel.GetThreadTimes.argtypes


def cpu_times(function, handle):
    stamps = [W.FILETIME() for _ in range(4)]
    if not function(handle, *(C.byref(t) for t in stamps)):
        return None
    return [(t.dwHighDateTime << 32) | t.dwLowDateTime for t in stamps[-2:]]


def host_sample(process, identity):
    item = {"utc": utc(), "qpc_ns": time.perf_counter_ns(),
            "process_kernel_user_100ns": cpu_times(kernel.GetProcessTimes, int(process._handle))}
    if identity:
        pid = W.DWORD()
        tid = user.GetWindowThreadProcessId(identity["hwnd"], C.byref(pid))
        item["window_tid"] = tid if pid.value == process.pid else None
        if item["window_tid"]:
            handle = kernel.OpenThread(0x0800, False, tid)
            if handle:
                try:
                    item["window_kernel_user_100ns"] = cpu_times(kernel.GetThreadTimes, handle)
                finally:
                    kernel.CloseHandle(handle)
    return item


def trial(cmd, env, out, host, work, name, level, cap, sync, seconds, repeat, present):
    # One fresh process per trial. Renderer flags match the first-look controls.
    args = cmd + ["--rendering-driver", "vulkan", "--resolution", "1920x1080"]
    if not sync:
        args += ["--disable-vsync"]
    englog = work / (name + "-engine.log")
    args += ["--log-file", str(englog), "--script", "res://" + PROBE, "--",
             out.as_posix(), name, str(level), str(cap), str(sync), str(seconds), str(repeat)]
    identity_file = out / (name + ".identity.json")
    begin = time.monotonic()
    observations = []
    with ExitStack() as files:
        log = files.enter_context((work/(name+".console")).open("wb"))
        proc = subprocess.Popen(args, env=env, stdout=log, stderr=subprocess.STDOUT)
        pm = None
        try:
            if present and present.exists():
                pm_log = files.enter_context((host/(name+"-present.txt")).open("wb"))
                pm = subprocess.Popen([str(present), "--process_id", str(proc.pid), "--session_name",
                    "NieRPandaR1_" + str(proc.pid), "--output_file", str(host/(name+"-present.csv")),
                    "--qpc_time_ms", "--no_track_input", "--no_console_stats", "--terminate_on_proc_exit",
                    "--timed", str(seconds+12), "--terminate_after_timed"], stdout=pm_log,
                    stderr=subprocess.STDOUT, creationflags=NO_CONSOLE)
            identity = None
            while proc.poll() is None:
                if identity is None and identity_file.exists() and identity_file.stat().st_size:
                    identity = json.loads(identity_file.read_text(encoding="utf8"))
                observations.append(host_sample(proc, identity))
                if time.monotonic() - begin > seconds + 42:
                    raise TimeoutError("Engine timed out: " + name)
                try:
                    proc.wait(timeout=4)
                except subprocess.TimeoutExpired:
                    pass
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait()
            if pm is not None:
                try:
                    pm.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    pm.terminate()
                    pm.wait()
            write_json(host/(name+".json"), {"pid":proc.pid, "exit":proc.returncode,
                       "presentmon_exit": pm.returncode if pm else None, "samples":observations})
    messages = englog.read_text(encoding="utf8", errors="replace") if englog.is_file() else ""
    console = (work/(name+".console")).read_text(encoding="utf8", errors="replace")
    if proc.returncode or DANGERS.search(messages + console) or not (out/(name+".csv")).is_file():
        raise RuntimeError(f"{name}: exit {proc.returncode}\n{messages[-1200:]}\n{console[-1200:]}")


def run(options):
    dest = options.output.resolve()
    # Each invocation gets its own evidence directory, including unsuccessful attempts.
    for part in ("raw", "host"):
        if (dest/part).exists():
            raise FileExistsError(dest/part)
        (dest/part).mkdir(parents=True)
    work = Path(tempfile.mkdtemp(prefix="p2-f-r1-", dir=ROOT/"build"))
    print("Working copy", work, flush=True)
    project, fixed, fixture, cmd, env = prepare(work, options.godot, options.first_look)
    group = [(0,0,0),(3,60,0),(0,60,1),(3,0,0),(0,60,0),(3,60,1)]
    schedule = []
    for rep in range(1,4):
        shift = (rep-1)*2
        for level, cap, sync in group[shift:]+group[:shift]:
            schedule.append((f"r{rep}-load{level}-cap{cap}-vs{sync}", level, cap, sync, options.seconds, rep))
    if options.smoke:
        schedule = [("smoke",3,60,1,2,1)]
    summary = {"fixed_commit":BASE, "fixed_files":len(fixed), "first_look_sha256":FIRST,
               "fixture_sha256":fixture, "probe_sha256":digest(project/PROBE),
               "runner_sha256":digest(Path(__file__)), "background_script_sha256":digest(ROOT/"tools/p2_f/r1_background.ps1"),
               "godot_sha256":digest(options.godot), "hardware":environment(),
               "presentmon_requested": options.presentmon, "presentmon_sha256":digest(PRESENT) if PRESENT.exists() else None,
               "started_utc":utc(), "schedule":schedule, "completed":[]}
    write_json(dest/"run.json", summary)
    host = dest/"host"
    watchers = []
    with (host/"gpu.csv").open("wb") as gpu, (work/"background-console.txt").open("wb") as bglog:
        try:
            watchers.append(subprocess.Popen(["nvidia-smi", "--query-gpu=timestamp,name,temperature.gpu,pstate,clocks.current.graphics,utilization.gpu,memory.used,power.draw",
                "--format=csv", "-l", "5"], stdout=gpu, stderr=subprocess.STDOUT, creationflags=NO_CONSOLE))
            watchers.append(subprocess.Popen(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                str(ROOT/"tools/p2_f/r1_background.ps1"), str(host/"background.jsonl")], stdout=bglog,
                stderr=subprocess.STDOUT, creationflags=NO_CONSOLE))
            for idx, spec in enumerate(schedule, 1):
                print(f"[{idx}/{len(schedule)}] {spec[0]} {utc()}", flush=True)
                trial(cmd, env, dest/"raw", host, work, *spec, PRESENT if options.presentmon else None)
                summary["completed"].append(spec[0])
                write_json(dest/"run.json", summary)
        finally:
            for proc in watchers:
                if proc.poll() is None:
                    proc.terminate()
                proc.wait()
            summary["ended_utc"] = utc()
            summary["altered_files"] = [n for n,h in (fixed | fixture).items() if digest(project/n) != h]
            write_json(dest/"run.json", summary)
    if summary["altered_files"] or not (host/"background.jsonl").is_file():
        raise RuntimeError("Runtime integrity or background sampler check failed")
    print("Completed", len(schedule), "trials", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--godot", type=Path, default=GODOT)
    parser.add_argument("--first-look", type=Path, default=ROOT/"build/P2-F-first-look.zip")
    parser.add_argument("--seconds", type=int, default=60, choices=range(60, 3601), metavar="60..3600")
    parser.add_argument("--smoke", action="store_true")
    parser.add_argument("--presentmon", action="store_true", help="Also request a process-filtered ETW present trace")
    run(parser.parse_args())
