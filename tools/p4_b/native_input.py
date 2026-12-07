"""Send movement, firing, dash and pause messages to the owned Godot 4 window."""
import argparse
import ctypes as ct
from ctypes import wintypes as w
import json
import os
from pathlib import Path
import subprocess
import tempfile
import threading
import time


def exercise(hwnd, pid, x, y):
    api = ct.WinDLL("user32", use_last_error=True)
    owner = w.DWORD()
    api.GetWindowThreadProcessId(w.HWND(hwnd), ct.byref(owner))
    if owner.value != pid:
        raise RuntimeError("Unexpected window owner")
    events = []

    def send(message, key, param):
        if not api.PostMessageW(w.HWND(hwnd), message, key, param):
            raise ct.WinError(ct.get_last_error())
        events.append([hex(message), key, param])

    def key(vk, down):
        scan = api.MapVirtualKeyW(vk, 0)
        send(0x100 if down else 0x101, vk, 1 | (scan << 16) | (0 if down else 0xc0000000))

    pos = int(x) | (int(y) << 16)
    send(0x200, 0, pos)
    time.sleep(0.12)
    send(0x201, 1, pos)
    time.sleep(0.34)
    send(0x202, 0, pos)
    time.sleep(0.35)
    key(0x44, True)
    time.sleep(0.12)
    key(0x20, True)
    time.sleep(0.12)
    key(0x20, False)
    key(0x44, False)
    time.sleep(0.3)
    for _ in range(2):
        key(0x1b, True)
        time.sleep(0.10)
        key(0x1b, False)
        time.sleep(0.20)
    return events


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True)
    with tempfile.TemporaryDirectory(dir=out.parent) as scratch:
        env = dict(os.environ, APPDATA=scratch, LOCALAPPDATA=scratch)
        cmd = [args.godot, "--path", str(args.project.resolve()), "--log-file", str(Path(scratch)/"engine.log"),
               "--rendering-driver", "vulkan", "--resolution", "1920x1080", "--max-fps", "60",
               "--script", "res://tools/p4_b/native_input.gd", "--", out.as_posix()]
        with subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env) as proc:
            timer = threading.Timer(40, proc.kill)
            timer.start()
            events = []
            messages = []
            try:
                for row in proc.stdout:
                    if row.startswith(b"P4B_WINDOW "):
                        hwnd, x, y = json.loads(row.split(b" ", 1)[1])
                        events = exercise(hwnd, proc.pid, x, y)
                    elif b"ERROR:" in row or b"WARNING:" in row:
                        messages.append(row.decode("utf8", "replace").strip())
                code = proc.wait()
            finally:
                timer.cancel()
                if proc.poll() is None:
                    proc.terminate()
    result = {"method":"Win32 PostMessageW, process-owned HWND", "events":events, "engine_exit":code, "issues":messages}
    (out/"window-input.json").write_text(json.dumps(result,indent=2)+"\n",encoding="utf8")
    print(code, len(events), messages)
    raise SystemExit(int(bool(code or not events or messages)))


if __name__ == "__main__":
    main()
