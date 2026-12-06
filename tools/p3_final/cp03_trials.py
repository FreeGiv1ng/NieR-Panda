"""Lock a verified CP-03 directory during real Win32 publication and restart."""
import argparse
import ctypes
from ctypes import wintypes
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time


ROOT = Path(__file__).resolve().parents[2]


def run_process(args, case, scratch, destination):
    destination.mkdir(parents=True, exist_ok=False)
    env = dict(os.environ, APPDATA=str(scratch), LOCALAPPDATA=str(scratch))
    dll = ctypes.WinDLL("kernel32", use_last_error=True)
    dll.CreateFileW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD,
                                ctypes.c_void_p, wintypes.DWORD, wintypes.DWORD, wintypes.HANDLE]
    dll.CreateFileW.restype = wintypes.HANDLE
    dll.CloseHandle.argtypes = [wintypes.HANDLE]
    script = "res://tools/p4_a/cp01_probe.gd" if args.cp01 else "res://tools/p3_final/cp03_probe.gd"
    options = [str(args.godot), "--headless", "--path", str(args.project.resolve()),
               "--log-file", str(scratch / "runtime.log"), "--fixed-fps", "30" if args.cp01 else "144",
               "--script", script, "--",
               destination.as_posix(), scratch.as_posix(), case]
    attempted = 0
    with tempfile.TemporaryFile(dir=scratch) as stream:
        proc = subprocess.Popen(options, env=env, stdout=stream, stderr=subprocess.STDOUT)
        deadline = time.monotonic() + 60
        try:
            while proc.poll() is None:
                if time.monotonic() >= deadline:
                    raise TimeoutError(case)
                attempt = attempted + 1
                request = scratch / f"{attempt}-request"
                if case.startswith("restart-") or not request.is_file():
                    time.sleep(0.005)
                    continue
                name = request.read_text(encoding="utf-8")
                if not name:
                    continue
                assert re.fullmatch(r"pending-[0-9a-f]{32}", name)
                # OPEN_EXISTING + FILE_FLAG_BACKUP_SEMANTICS opens the directory
                # itself. Share read/write, deny rename/delete; leave ACLs alone.
                handle = dll.CreateFileW(str(scratch / "slot" / name), 0x80000000, 3,
                                         None, 3, 0x02000000, None)
                if handle == ctypes.c_void_p(-1).value:
                    raise ctypes.WinError(ctypes.get_last_error())
                try:
                    (scratch / f"{attempt}-locked").touch()
                    while not (scratch / f"{attempt}-checked").is_file():
                        if proc.poll() is not None or time.monotonic() >= deadline:
                            raise RuntimeError(f"no Godot acknowledgement in {case} attempt {attempt}")
                        time.sleep(0.005)
                finally:
                    dll.CloseHandle(handle)
                (scratch / f"{attempt}-released").touch()
                attempted = attempt
        finally:
            if proc.poll() is None:
                proc.kill()
            code = proc.wait()
            stream.seek(0)
            log = re.sub(r"\x1b\[[0-9;]*m", "", stream.read().decode("utf-8","replace"))
            for private in (scratch, ROOT, args.project.resolve(), Path.home()):
                for spelling in (str(private), private.as_posix()):
                    log = re.sub(re.escape(spelling), "<local>", log, flags=re.IGNORECASE)
            (destination / "engine.log").write_text(log.replace("\r\n","\n"), encoding="utf-8", newline="\n")
    trace = destination / "trace.jsonl"
    if trace.exists():
        with trace.open("rb") as src, gzip.GzipFile(str(trace)+".gz", "wb", mtime=0) as gz:
            shutil.copyfileobj(src, gz)
        trace.unlink()
    result = json.loads((destination / "results.json").read_bytes())
    assert code == 0 and not result["failures"] and "SCRIPT ERROR:" not in log, (case, code, result["failures"])
    disk = result["observations"][-1]["after_restart" if case.startswith("restart-") else "final"]["disk"]
    latest = sorted((scratch / "slot").glob("commit-*/checkpoint.bin"))[-1]
    assert hashlib.sha256(latest.read_bytes()).hexdigest() == disk["fingerprint"]
    return {"case": case, "exit":code, "checks":len(result["checks"]), "steps":result["physics_steps"],
            "real_denied_renames":attempted, "actual_file_sha256":disk["fingerprint"], "record":latest.parent.name}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--project", default=ROOT, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--cp01", action="store_true", help="Probe first CP-01 publication and restart at 30 FPS")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    scratch_root = ROOT / "build"
    scratch_root.mkdir(exist_ok=True)
    records = []
    for case in (("confirm",) if args.cp01 else ("confirm","cancel","skip")):
        with tempfile.TemporaryDirectory(dir=scratch_root, prefix="cp01-" if args.cp01 else "cp03-") as work:
            scratch = Path(work)
            attempt = run_process(args, case, scratch, out / case)
            restart = run_process(args, "restart-"+case, scratch, out / ("restart-"+case))
            assert attempt["actual_file_sha256"] == restart["actual_file_sha256"]
            records.extend([attempt,restart])
            (out / "processes.json").write_text(json.dumps(records,indent=2)+"\n",encoding="utf-8")
            print(attempt, restart, flush=True)


if __name__ == "__main__":
    main()
