"""Export the fixed baseline and overlay local P2-F fixtures before a target-machine probe."""
import argparse
import csv
import ctypes
from ctypes import wintypes
import hashlib
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time
import zipfile

ROOT = Path(__file__).resolve().parents[2]
BASE = "b6dd82c5567a3b735a500474c667ea1585a0b0dc"
OUT = ROOT / "docs/evidence/p2-f"
DANGERS = re.compile(r"(ERROR:|WARNING:|leaked|still in use at exit)", re.I)

def write_json(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

class PowerStatus(ctypes.Structure):
    _fields_ = [(name, ctypes.c_ubyte) for name in ("ACLineStatus", "BatteryFlag", "BatteryLifePercent", "SystemStatusFlag")] + [
        ("BatteryLifeTime", wintypes.DWORD), ("BatteryFullLifeTime", wintypes.DWORD)]

def environment():
    status = PowerStatus()
    plugged = bool(ctypes.windll.kernel32.GetSystemPowerStatus(ctypes.byref(status)))
    ps = """$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
[ordered]@{cpu=(Get-CimInstance Win32_Processor).Name;ram_bytes=(Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory;
os=(Get-CimInstance Win32_OperatingSystem).Caption;displays=@(Get-CimInstance Win32_VideoController | Select-Object Name,CurrentHorizontalResolution,CurrentVerticalResolution,CurrentRefreshRate);
power_scheme=((powercfg /getactivescheme) -replace '^.*GUID:', 'GUID:')} | ConvertTo-Json -Depth 3"""
    result = json.loads(subprocess.check_output(["powershell","-NoProfile","-Command",ps], encoding="utf8"))
    result["ac_line_status"] = status.ACLineStatus if plugged else None
    result["gpu"] = subprocess.check_output(["nvidia-smi", "--query-gpu=name,driver_version,memory.total", "--format=csv"], text=True).strip()
    return result

def make_copy(work):
    project = work / "project"
    archive = subprocess.check_output(["git", "archive", "--format=zip", BASE,
        "main.tscn", "project.godot", "assets", "scenes"], cwd=ROOT)
    with zipfile.ZipFile(io.BytesIO(archive)) as baseline:
        baseline.extractall(project)
        fixed = {n: hashlib.sha256(baseline.read(n)).hexdigest() for n in baseline.namelist() if not n.endswith("/")}
    for folder in ("scenes/visual_tests/p2_f", "tools/p2_f"):
        shutil.copytree(ROOT/folder, project/folder, ignore=shutil.ignore_patterns("__pycache__","*.pyc"))
    return project, fixed

def run(options):
    folder = options.output
    folder.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="f3-", dir=ROOT/"build"))
    project, fixed = make_copy(work)
    env = os.environ.copy()
    for key in ("APPDATA","LOCALAPPDATA","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_DATA_HOME"):
        loc = work/key
        loc.mkdir()
        env[key] = str(loc)
    args = [options.godot, "--path", str(project)]
    print(work, flush=True)
    t0 = time.perf_counter()
    imported = subprocess.run(args+["--headless","--import"], env=env, capture_output=True)
    log = (imported.stdout+imported.stderr).decode("utf-8","replace")
    (work/"import.log").write_text(log, encoding="utf-8")
    if imported.returncode or DANGERS.search(log):
        raise RuntimeError("Fresh import diagnostics: "+log[-3000:])
    meta = {"fixed_commit":BASE, "fixed_files":len(fixed), "clean_import_s":time.perf_counter()-t0,
        "local_fixture_sha256":{p.relative_to(project).as_posix():digest(p) for f in ("tools/p2_f","scenes/visual_tests/p2_f")
        for p in sorted((project/f).rglob("*")) if p.is_file() and p.suffix not in (".uid",".import")},
        "hardware":environment(), "started_local":time.strftime("%Y-%m-%d %H:%M:%S %z")}
    write_json(folder/"run.json", meta)
    with (work/"probe.log").open("w",encoding="utf-8") as console:
        command = args+["--rendering-driver","vulkan","--resolution","1920x1080","--disable-vsync","--script",
            "res://tools/p2_f/"+options.probe+".gd","--",folder.resolve().as_posix(),str(options.seconds),str(options.repeats)]
        if options.vsync_control:
            command.remove("--disable-vsync")
            command.append("vsync-control")
        elif options.quiet_anchors:
            command.append("quiet-anchors")
        proc = subprocess.Popen(command, env=env, stdout=console, stderr=subprocess.STDOUT)
        # One persistent NVML client. Sampling is separate from render-thread frame interval collection.
        telemetry = ["nvidia-smi","--query-gpu=timestamp,name,temperature.gpu,pstate,clocks.current.graphics,utilization.gpu,memory.used,power.draw",
            "--format=csv","-l","5"]
        with (folder/"gpu.csv").open("w") as gpu:
            meter = subprocess.Popen(telemetry,stdout=gpu, stderr=subprocess.STDOUT)
            peer_file = (work/"peer.csv").open("wb")
            peer = subprocess.Popen(["typeperf",options.background_counter,"-si","5"],stdout=peer_file,stderr=subprocess.STDOUT) if options.background_counter else None
            try:
                proc.wait(timeout=max(240, (options.seconds + 8) * options.repeats * 10 + 240))
            finally:
                meter.terminate()
                meter.wait()
                if peer is not None:
                    if peer.poll() is None:
                        peer.terminate()
                    peer.wait()
                peer_file.close()
                if proc.poll() is None:
                    proc.terminate()
                    proc.wait()
    if options.background_counter:
        with (folder/"background-3d.csv").open("w", newline="", encoding="utf-8") as clean:
            writer = csv.writer(clean)
            writer.writerow(["windows_time_local","concurrent_game_3d_percent"])
            for row in csv.reader((work/"peer.csv").read_bytes().decode("ascii","ignore").splitlines()):
                if len(row)==2 and "/" in row[0]:
                    try:
                        number=float(row[1])
                    except ValueError:
                        continue
                    writer.writerow([row[0],number])
    meta["altered_fixed_files"] = [n for n,h in fixed.items() if digest(project/n)!=h]
    meta["ended_local"] = time.strftime("%Y-%m-%d %H:%M:%S %z")
    meta["exit"] = proc.returncode
    logs = (work/"probe.log").read_text(encoding="utf-8",errors="replace").splitlines()
    meta["diagnostics"] = [s for s in logs if DANGERS.search(s)]
    write_json(folder/"run.json",meta)
    if proc.returncode or meta["altered_fixed_files"] or meta["diagnostics"]:
        raise RuntimeError(str(meta["diagnostics"]) + "\n"+ "\n".join(logs[-20:]))

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",required=True)
    parser.add_argument("--probe",choices=["measure","recovery"],default="measure")
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--quiet-anchors",action="store_true",help="Only uncapped empty and single-shot reference runs")
    parser.add_argument("--vsync-control",action="store_true",help="60 FPS with normal VSync; all primary levels and repeated representative level")
    parser.add_argument("--seconds",type=int,default=60)
    parser.add_argument("--background-counter",help="Optional existing Windows PDH GPU counter for a co-resident application")
    parser.add_argument("--repeats",type=int,default=3)
    run(parser.parse_args())

