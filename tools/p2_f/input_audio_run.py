"""Run F.4 and F.5 in an isolated export of the approved baseline (Windows)."""
import argparse
import ctypes as C
from ctypes import wintypes as W
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import threading
import zipfile

ROOT = Path(__file__).resolve().parents[2]
FIXED = "b6dd82c5567a3b735a500474c667ea1585a0b0dc"


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def win32_messages(hwnd):
    api = C.WinDLL("user32", use_last_error=True)
    api.SetThreadDpiAwarenessContext(C.c_void_p(-4))
    rect = W.RECT()
    api.GetClientRect(W.HWND(hwnd), C.byref(rect))
    result = {"client": [rect.right, rect.bottom], "dpi": api.GetDpiForWindow(W.HWND(hwnd)), "messages": []}
    for x, y in [(rect.right//2, rect.bottom//2), (rect.right//2, 1)]:
        for msg, wp in [(0x200,0), (0x201,1), (0x202,0)]:
            ok = api.PostMessageW(W.HWND(hwnd), msg, wp, x+(y<<16))
            result["messages"].append({"client_xy":[x,y], "message":hex(msg), "posted":bool(ok)})
            time.sleep(0.06)
    return result


def main(engine, modes):
    work = Path(tempfile.mkdtemp(prefix="p2-f-io-", dir=ROOT/"build"))
    project = work/"project"
    raw = subprocess.check_output(["git","archive","--format=zip",FIXED,"assets","scenes","main.tscn","project.godot"], cwd=ROOT)
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        z.extractall(project)
        baseline = {n:digest(z.read(n)) for n in z.namelist() if not n.endswith("/")}
    paths = [p for p in (ROOT/"scenes/visual_tests/p2_f/audio").glob("*") if p.is_file()]
    paths += [ROOT/"tools/p2_f"/(mode+"_check.gd") for mode in modes]
    for source in paths:
        dest = project/source.relative_to(ROOT)
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source,dest)
    env = os.environ.copy()
    for key in ("APPDATA","LOCALAPPDATA"):
        folder = work/key
        folder.mkdir()
        env[key] = str(folder)
    def args(mode):
        return [str(engine),"--path",str(project),"--log-file",str(work/(mode+".log"))]
    print("Raw logs:",work,flush=True)
    subprocess.run(args("import")+["--headless","--editor","--import"],capture_output=True,env=env,timeout=240,check=True)
    failed = []
    for mode in modes:
        flags = ["--resolution","1920x1080","--max-fps","60","--rendering-driver","vulkan"]
        p = subprocess.Popen(args(mode)+flags+["--script","res://tools/p2_f/"+mode+"_check.gd","--","--p2b-input-log"],env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,encoding="utf8",errors="replace")
        # A probe parse/runtime error may leave a window open without producing JSON.
        watchdog = threading.Timer(120, p.kill)
        watchdog.daemon = True
        watchdog.start()
        lines = []
        data = {}
        native = {}
        events = []
        for line in p.stdout:
            lines.append(line)
            if line.startswith("F4_READY "):
                native = win32_messages(int(line.split()[1]))
            if line.startswith(("F4_RESULT ","F5_AUDIO ")):
                data = json.loads(line.split(" ",1)[1])
            if line.startswith("P2B_INPUT "):
                events.append(json.loads(line.split(" ",1)[1]))
        p.wait(timeout=60)
        watchdog.cancel()
        (work/(mode+"-console.txt")).write_text("".join(lines),encoding="utf8")
        evidence = ROOT/"docs/evidence/p2-f"/mode
        data.update({"baseline":FIXED,"baseline_files":len(baseline),"engine":subprocess.check_output([engine,"--version"],text=True).strip(),"exit":p.returncode,"renderer":next((line.strip() for line in lines if "Forward+" in line and "Vulkan" in line),""),"messages":[line.strip() for line in lines if any(w in line for w in ["ERROR:","WARNING:","leaked","still in use at exit"])]})
        data["changed_fixed_files"] = [n for n,s in baseline.items() if digest((project/n).read_bytes())!=s]
        if mode=="input":
            data.update({"win32":native,"engine_events":events,"method":"Godot viewport injection plus targeted Win32 PostMessage to the test window. No physical input."})
        write(evidence/"results.json",data)
        print(mode,p.returncode,data.get("failures"),data["messages"],flush=True)
        if p.returncode or data.get("failures")!=[] or data["changed_fixed_files"] or data["messages"]:
            failed.append(mode)
    raise SystemExit(bool(failed))


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--godot",required=True,type=Path)
    parser.add_argument("modes",nargs="+",choices=["input","audio"])
    opt=parser.parse_args()
    main(opt.godot,opt.modes)
