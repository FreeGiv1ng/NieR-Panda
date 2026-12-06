"""Exercise the production checkpoint store in disposable Windows processes."""
import argparse
import ctypes
from ctypes import wintypes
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


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True, help="Engine executable (not the console wrapper)")
    parser.add_argument("--project", type=Path, default=ROOT)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=False)
    scratch = ROOT / "build"
    scratch.mkdir(exist_ok=True)
    records, checks, streams = [], [], {}
    with tempfile.TemporaryDirectory(dir=scratch, prefix="slot-test-") as tmp:
        base = Path(tmp)
        env = os.environ.copy()
        for key in ("APPDATA", "LOCALAPPDATA", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_DATA_HOME"):
            env[key] = tmp
        marker = base / "signal"
        primary = base / "slot"

        def start(action, seed, root):
            marker.unlink(missing_ok=True)
            cmd = [str(args.godot), "--headless", "--path", str(args.project.resolve()),
                   "--log-file", str(base / f"engine-{action}.log"),
                   "--script", "res://tools/p3_f/store_probe.gd", "--", "--isolated-slot",
                   root.as_posix(), action, str(seed), marker.as_posix()]
            stream = tempfile.TemporaryFile(dir=base)
            p = subprocess.Popen(cmd, env=env, stdout=stream, stderr=subprocess.STDOUT)
            streams[p.pid] = stream
            return p

        def finish(p, action, killed=False):
            try:
                p.wait(timeout=20)
            except subprocess.TimeoutExpired:
                p.kill()
                p.wait()
            stream = streams.pop(p.pid)
            stream.seek(0)
            raw = stream.read()
            stream.close()
            log = re.sub(r"\x1b\[[0-9;]*m", "", raw.decode("utf8", errors="replace")).replace("\r\n", "\n")
            for private in [base, ROOT, args.project.resolve(), Path.home()]:
                for form in (private.as_posix(), str(private)):
                    log = re.sub(re.escape(form), "<local>", log, flags=re.I)
            log_name = f"{len(records)+1:03}-{action}.log"
            (args.out / log_name).write_text(log, encoding="utf8", newline="\n")
            row = {"action":action, "exit":p.returncode, "terminated_by_test":killed, "log":log_name}
            records.append(row)
            if killed:
                assert p.returncode, row
                return
            matches = re.findall(r"^STORE_RESULT (.+)$", log, re.M)
            assert p.returncode == 0 and len(matches) == 1, row
            row.update(json.loads(matches[0]))
            return row

        def run(action, seed=0, root=primary):
            return finish(start(action, seed, root), action)

        def check(name, passed):
            checks.append({"check":name, "passed":bool(passed)})
            save()
            assert passed, name

        def save():
            data = {"platform": "Windows x64", "records":records, "checks":checks}
            (args.out / "transactions.json").write_text(json.dumps(data, indent=2)+"\n", encoding="utf8")

        def pause(action, seed, root=primary):
            Path(str(marker) + ".resume").unlink(missing_ok=True)
            p = start(action, seed, root)
            deadline = time.monotonic() + 20
            while not marker.is_file() and p.poll() is None and time.monotonic() < deadline:
                time.sleep(0.01)
            if not marker.is_file():
                p.kill()
                finish(p, action, True)
                raise RuntimeError(f"{action} did not reach its disk boundary")
            return p

        def fingerprint(root):
            latest = sorted(root.glob("commit-*/checkpoint.bin"))[-1]
            return hashlib.sha256(latest.read_bytes()).hexdigest()

        try:
            check("no committed slot", run("read")["state"] == "empty")
            first = run("write", 9007199254740993)
            check("first commit/disk digest and 64-bit seed", first["ok"] and
                  first["fingerprint"] == fingerprint(primary) and first["round_trip"])
            saved = run("write", 2)
            check("normal replace", saved["generation"] == 2 and saved["prior"] == first["fingerprint"])
            check("cross-process typed partial grid", run("read")["round_trip"])
            for action, error in [("create_failure","open_candidate"), ("write_failure","write_candidate"),
                                  ("verify_failure","verify_candidate"), ("publish_failure","publish_candidate")]:
                for attempt in range(2):
                    bad = run(action, 3)
                    check(f"{action}/{attempt+1}", not bad["ok"] and bad["error"] == error
                          and fingerprint(primary) == saved["fingerprint"] and run("read")["seed"] == 2)
            stale = run("stale", 3)
            check("duplicate old transaction", not stale["ok"] and stale["error"] == "slot_changed")
            for phase, expected in [("prepared",2),("committed",4)]:
                action = "wait_" + phase
                p = pause(action, 4)
                p.kill()
                finish(p, action, killed=True)
                fresh = run("read")
                check("hard process stop/restart at " + phase, fresh["ok"] and fresh["seed"] == expected
                      and fresh["round_trip"] and fresh["fingerprint"] == fingerprint(primary))
            # A writer sleeps through three generations including cleanup. Its
            # original target no longer exists, but it cannot take over latest.
            waiting = pause("wait_prepared", 9)
            try:
                for seed in (5,6,7):
                    check("racing commit " + str(seed), run("write", seed)["ok"])
                Path(str(marker) + ".resume").touch()
                slow = finish(waiting, "racing_delayed")
                check("delayed writer rejected", not slow["ok"] and run("read")["seed"] == 7)
            finally:
                if waiting.poll() is None:
                    waiting.kill()
                    waiting.wait()
            check("bounded committed generations", len(list(primary.glob("commit-*"))) == 2)
            raced_root = base / "changed-old-record"
            shutil.copytree(primary, raced_root)
            waiting = pause("wait_prepared", 10, raced_root)
            try:
                damaged = run("digest", 7, raced_root)
                before = fingerprint(raced_root)
                Path(str(marker) + ".resume").touch()
                refused = finish(waiting, "changed_before_publish")
                check("old slot damaged while candidate prepared", not damaged["ok"] and not refused["ok"]
                      and refused["error"] == "record_digest" and fingerprint(raced_root) == before)
            finally:
                if waiting.poll() is None:
                    waiting.kill()
                    waiting.wait()
            for fault in ("truncated","format","digest","version","config","wrong_generation","hp","identity","bad_cell","impossible_terminal"):
                root = base / fault
                shutil.copytree(primary, root)
                damaged = run(fault, 8, root)
                before = fingerprint(root)
                rejected = run("write", 8, root)
                check("reject and preserve " + fault, not damaged["ok"] and damaged["state"] == "invalid"
                      and not rejected["ok"] and fingerprint(root) == before)
            # Deny readers at the actual Win32 record. No ACL changes required.
            dll = ctypes.WinDLL("kernel32", use_last_error=True)
            dll.CreateFileW.argtypes = [wintypes.LPCWSTR,wintypes.DWORD,wintypes.DWORD,
                                        ctypes.c_void_p,wintypes.DWORD,wintypes.DWORD,wintypes.HANDLE]
            dll.CreateFileW.restype = wintypes.HANDLE
            dll.CloseHandle.argtypes = [wintypes.HANDLE]
            latest = sorted(primary.glob("commit-*/checkpoint.bin"))[-1]
            handle = dll.CreateFileW(str(latest), 0x80000000, 0, None, 3, 0x80, None)
            assert handle != ctypes.c_void_p(-1).value
            try:
                unavailable = run("read")
                check("startup locked latest record", not unavailable["ok"] and unavailable["error"] == "record_open")
            finally:
                dll.CloseHandle(handle)
            check("startup recovers after unlock", run("read")["seed"] == 7)
            check("confirmed clear new game", run("clear")["state"] == "empty" and run("read")["state"] == "empty")
            check("new game can establish next checkpoint", run("write", 12)["seed"] == 12)
        finally:
            save()
    print(f"{len(checks)} checks, {len(records)} engine processes")


if __name__ == "__main__":
    main()
