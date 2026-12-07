"""Run F5 storage routes in isolated Windows profiles, with real directory locks."""
import argparse
import ctypes
from ctypes import wintypes
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time


ENGINE_SCRIPT = "res://tools/p4_f/storage.gd"


def run_suite(godot, project, out, modes, rate):
    out.mkdir(parents=True, exist_ok=False)
    rows = []
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.CreateFileW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD, ctypes.c_void_p,
                                    wintypes.DWORD, wintypes.DWORD, wintypes.HANDLE]
    kernel.CreateFileW.restype = wintypes.HANDLE
    kernel.CloseHandle.argtypes = [wintypes.HANDLE]

    def launch(profile, mode, name, extra=()):
        destination = out / name
        destination.mkdir()
        command = [str(godot), "--headless", "--fixed-fps", str(rate), "--path", str(project),
                   "--log-file", str(profile / (name+".log")), "--script", ENGINE_SCRIPT, "--",
                   destination.as_posix(), (profile/"slot").as_posix(), mode, *extra]
        stream = (profile/(name+".stdout")).open("wb")
        try:
            process = subprocess.Popen(command, stdout=stream, stderr=subprocess.STDOUT,
                                       env=dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile)))
        finally:
            stream.close()
        return process

    def collect(p, profile, name):
        exit_code=p.wait(timeout=120)
        dest=out/name
        log=(profile/(name+".stdout")).read_text("utf8",errors="replace")
        log=re.sub(r"\x1b\[[0-9;]*m","",log)
        for path in (project, out, profile, Path.home(), Path(__file__).resolve().parents[2]):
            for spelling in (str(path), path.as_posix()):
                log=re.sub(re.escape(spelling),"<local>",log,flags=re.I)
        (dest/"engine.log").write_text(log,"utf8",newline="\n")
        row={"name":name,"rate":rate,"exit":exit_code,"passed":False}
        if (dest/"results.json").is_file():
            data=json.loads((dest/"results.json").read_bytes())
            row.update(checks=len(data["checks"]),failures=data["failures"],steps=data["steps"],
                       passed=not exit_code and not data["failures"] and "SCRIPT ERROR:" not in log,
                       disk=data["final"]["disk"])
        trace=dest/"trace.jsonl"
        if trace.exists():
            data=trace.read_bytes()
            (dest/"trace.jsonl.gz").write_bytes(gzip.compress(data,compresslevel=6,mtime=0))
            row.update(bytes=len(data),lines=len(data.splitlines()),sha256=hashlib.sha256(data).hexdigest())
            trace.unlink()
        rows.append(row)
        (out/"processes.json").write_text(json.dumps(rows,ensure_ascii=False,indent=2)+"\n","utf8",newline="\n")
        print(name,row["passed"],row.get("failures"),flush=True)
        return row

    def reader(profile, name, cp, cap):
        bins=sorted((profile/"slot").glob("commit-*/checkpoint.bin"))
        digest=hashlib.sha256(bins[-1].read_bytes()).hexdigest()
        p=launch(profile,"read",name,[cp,digest,str(cap)])
        return collect(p,profile,name)["passed"]

    for mode in modes:
        with tempfile.TemporaryDirectory(prefix="slot-",dir=out.parent) as t:
            profile=Path(t)
            p=launch(profile,mode,mode)
            try:
                if mode=="locks":
                    for n,cp,cap in [(1,"CP-01",5),(2,"CP-02",6)]:
                        def wait(label):
                            until=time.monotonic()+90
                            marker=profile/f"{n}-{label}"
                            while p.poll() is None and time.monotonic()<until:
                                if marker.exists() and (label!="request" or marker.stat().st_size):
                                    return marker
                                time.sleep(.005)
                            return None
                        request=wait("request")
                        if request is None: break
                        leaf=request.read_text("utf8")
                        assert re.fullmatch(r"pending-[0-9a-f]{32}",leaf)
                        handle=kernel.CreateFileW(str(profile/"slot"/leaf),0x80000000,3,None,3,0x02000000,None)
                        if handle==ctypes.c_void_p(-1).value: raise ctypes.WinError(ctypes.get_last_error())
                        try:
                            (profile/f"{n}-locked").touch()
                            assert wait("checked")
                        finally:
                            kernel.CloseHandle(handle)
                        reader(profile,f"old-{n}",cp,cap)
                        (profile/f"{n}-released").touch()
                        # The writer waits in the confirmation window until the
                        # separate reader has inspected the committed old slot.
                result=collect(p,profile,mode)
                if result["passed"] and mode in ("locks","five","full"):
                    d=result["disk"]
                    reader(profile,mode+"-new",d["cp"],d["cap"])
            finally:
                if p.poll() is None:
                    p.kill()
                    p.wait()
    return all(r["passed"] for r in rows)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project",required=True,type=Path)
    parser.add_argument("--godot",required=True,type=Path)
    parser.add_argument("--out",required=True,type=Path)
    parser.add_argument("--rate",choices=[30,144],default=30,type=int)
    parser.add_argument("--modes",nargs="+",default=["locks","five","full","rollback","skipback"])
    args=parser.parse_args()
    raise SystemExit(int(not run_suite(args.godot,args.project.resolve(),args.out.resolve(),args.modes,args.rate)))
