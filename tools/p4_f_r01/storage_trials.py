"""Exercise the fixed v1 writer, v2 campaign readers and actual Windows publish denial."""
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


ROOT = Path(__file__).resolve().parents[2]
BASE = "627873f8457a34d38ab9fe3b74a263351a14d2e3"
SCRIPT = "res://tools/p4_f_r01/storage.gd"
OLD_SCRIPT = "res://tools/p4_f/storage.gd"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def save(path, report):
    path.write_text(json.dumps(report, indent=2, ensure_ascii=False)+"\n", "utf8", newline="\n")


def deny_rename(p, profile, n, dest):
    def wait(phase):
        file = profile / f"{n}-{phase}"
        deadline = time.monotonic()+120
        while p.poll() is None and time.monotonic()<deadline:
            if file.exists() and (phase!="request" or file.stat().st_size):
                return file
            time.sleep(.005)
        raise RuntimeError(f"missing lock {n} {phase}, exit={p.poll()}")

    name = wait("request").read_text("utf8")
    assert re.fullmatch("pending-[0-9a-f]{32}", name)
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.CreateFileW.argtypes = [wintypes.LPCWSTR,wintypes.DWORD,wintypes.DWORD,ctypes.c_void_p,
                                   wintypes.DWORD,wintypes.DWORD,wintypes.HANDLE]
    kernel.CreateFileW.restype = wintypes.HANDLE
    kernel.CloseHandle.argtypes = [wintypes.HANDLE]
    handle = kernel.CreateFileW(str(profile/"slot"/name),0x80000000,3,None,3,0x02000000,None)
    if handle==ctypes.c_void_p(-1).value:
        raise ctypes.WinError(ctypes.get_last_error())
    try:
        (profile/f"{n}-locked").touch()
        wait("checked")
        latest=sorted((profile/"slot").glob("commit-*/checkpoint.bin"))[-1]
        (dest/f"denied-{n}.bin.gz").write_bytes(gzip.compress(latest.read_bytes(),mtime=0))
    finally:
        kernel.CloseHandle(handle)
    (profile/f"{n}-released").touch()


def run(args, project, profile, name, script, flags, lock=False):
    dest=args.out/name
    dest.mkdir(parents=True)
    log_file=profile/(name+".stdout")
    cmd=[str(args.godot),"--headless","--fixed-fps",str(args.rate),"--path",str(project),
         "--log-file",str(profile/(name+".log")),"--script",script,"--",dest.as_posix(),
         (profile/"slot").as_posix(),*flags]
    with log_file.open("wb") as log:
        proc=subprocess.Popen(cmd,stdout=log,stderr=subprocess.STDOUT,
                              env=dict(os.environ,APPDATA=str(profile),LOCALAPPDATA=str(profile)))
        error=None
        try:
            if lock:
                for i in [1,2]:
                    deny_rename(proc, profile, i, dest)
            code=proc.wait(timeout=180)
        except Exception as exc:
            error=exc
            proc.kill()
            code=proc.wait()
    log=re.sub(r"\x1b\[[0-9;]*m","",log_file.read_text("utf8",errors="replace"))
    for path in (ROOT,project,profile,dest,Path.home()):
        for spelling in (str(path),path.as_posix()):
            log=re.sub(re.escape(spelling),"<local>",log,flags=re.I)
    (dest/"engine.log").write_text(log,"utf8",newline="\n")
    row={"name":name,"exit":code,"rate":args.rate}
    t=dest/"trace.jsonl"
    if t.exists():
        raw=t.read_bytes()
        (dest/"trace.jsonl.gz").write_bytes(gzip.compress(raw,compresslevel=6,mtime=0))
        t.unlink()
        row.update(trace_lines=len(raw.splitlines()),trace_bytes=len(raw),trace_sha256=digest(raw))
    if (dest/"results.json").exists():
        result=json.loads((dest/"results.json").read_bytes())
        row.update(steps=result["steps"],checks=len(result["checks"]),failures=result["failures"])
    row["passed"]=code==0 and row.get("failures")==[] and "SCRIPT ERROR:" not in log
    save(dest/"run.json",row)
    print(name,row["passed"],row.get("failures"),flush=True)
    if error:
        raise error
    assert row["passed"], name


def archive_slots(folder, dest):
    rows=[]
    for path in sorted(folder.glob("commit-*/checkpoint.bin")):
        data=path.read_bytes()
        (dest/(path.parent.name+".bin.gz")).write_bytes(gzip.compress(data,mtime=0))
        rows.append(dict(generation=path.parent.name,bytes=len(data),sha256=digest(data)))
    save(dest/"slots.json",rows)


def restore_file(folder, data, generation):
    directory=folder/f"commit-{generation:016d}"
    directory.mkdir(parents=True)
    (directory/"checkpoint.bin").write_bytes(data)
    return digest(data)


def compare(out):
    rows=[]
    for result in sorted((out/"win30").rglob("run.json")):
        relative=result.parent.relative_to(out/"win30")
        folders=[out/f"win{rate}"/relative for rate in (30,144)]
        reports=[json.loads((d/"run.json").read_bytes()) for d in folders]
        assert all(r["passed"] for r in reports) and reports[0]["checks"]==reports[1]["checks"]
        row=dict(name=relative.as_posix(),assertions_per_rate=reports[0]["checks"])
        traces=[d/"trace.jsonl.gz" for d in folders]
        if traces[0].is_file():
            raw=[gzip.decompress(f.read_bytes()) for f in traces]
            assert raw[0]==raw[1] and digest(raw[0])==reports[0]["trace_sha256"]==reports[1]["trace_sha256"]
            row.update(lines=len(raw[0].splitlines()),bytes=len(raw[0]),sha256=digest(raw[0]),equal=True)
        else:
            assert relative.as_posix()=="scope/scope" and all(not p.exists() for p in traces)
        rows.append(row)
    assert len(rows)==14
    save(out/"comparison.json",dict(pairs=rows,assertions_per_rate=sum(r["assertions_per_rate"] for r in rows),
         lines_per_rate=sum(r.get("lines",0) for r in rows),bytes_per_rate=sum(r.get("bytes",0) for r in rows)))


def main():
    p=argparse.ArgumentParser(description=__doc__)
    for name in ("project","old-project","godot","out"):
        p.add_argument("--"+name,required=True,type=Path)
    p.add_argument("--rate",type=int,choices=[30,144],default=30)
    p.add_argument("--stage",choices=["legacy-write","legacy-read","locks","unclaimed","scope","compare"],required=True)
    p.add_argument("--legacy",type=Path)
    args=p.parse_args()
    args.project=args.project.resolve()
    args.old_project=args.old_project.resolve()
    args.out=args.out.resolve()
    args.out.mkdir(parents=True,exist_ok=True)
    if args.stage=="compare":
        compare(args.out)
        return
    if args.stage=="scope":
        with tempfile.TemporaryDirectory(dir=ROOT/"build") as t:
            profile=Path(t)
            restore_file(profile/"slot",gzip.decompress(args.legacy.read_bytes()),3)
            run(args,args.project,profile,"scope","res://tools/p4_f_r01/storage_scope.gd",[])
        return
    if args.stage=="legacy-write":
        manifest=json.loads(subprocess.check_output(["git","show",BASE+":docs/evidence/p4-f/inputs.json"],cwd=ROOT))
        for row in manifest["sources"]:
            assert digest((args.old_project/row["path"]).read_bytes())==row["sha256"],row["path"]
        for case in ["full","five"]:
            with tempfile.TemporaryDirectory(dir=ROOT/"build") as t:
                profile=Path(t)
                run(args,args.old_project,profile,case,OLD_SCRIPT,[case])
                archive_slots(profile/"slot",args.out/case)
        return
    if args.stage=="legacy-read":
        for name,gen in [("full",2),("five",2),("full",3),("five",3),("archived",3)]:
            src=(ROOT/"docs/evidence/p4-f/storage/legacy/checkpoint.bin.gz" if name=="archived" else
                 args.legacy/name/f"commit-{gen:016d}.bin.gz")
            with tempfile.TemporaryDirectory(dir=ROOT/"build") as t:
                profile=Path(t)
                data=gzip.decompress(src.read_bytes())
                ident=restore_file(profile/"slot",data,gen)
                label=f"{name}-cp0{gen}"
                run(args,args.project,profile,label,SCRIPT,["readback",label,ident])
                if gen==2:
                    archive_slots(profile/"slot",args.out/label)
                    migrated=sorted((profile/"slot").glob("commit-*/checkpoint.bin"))[-1].read_bytes()
                    run(args,args.project,profile,label+"-migrated",SCRIPT,["readback",label+"-migrated",digest(migrated)])
                record=profile/"slot"/f"commit-{gen:016d}"/"checkpoint.bin"
                assert record.read_bytes()==data
        return
    with tempfile.TemporaryDirectory(dir=ROOT/"build") as t:
        profile=Path(t)
        locking=args.stage=="locks"
        action="capacity" if locking else "unclaimed"
        run(args,args.project,profile,args.stage,SCRIPT,[args.stage,action],locking)
        archive_slots(profile/"slot",args.out/args.stage)
        if locking:
            for n in [1,2]:
                with tempfile.TemporaryDirectory(dir=ROOT/"build") as previous:
                    old=Path(previous)
                    raw=gzip.decompress((args.out/args.stage/f"denied-{n}.bin.gz").read_bytes())
                    sig=restore_file(old/"slot",raw,n)
                    run(args,args.project,old,"denied-"+str(n),SCRIPT,["readback",f"denied-{n}",sig])
        latest=sorted((profile/"slot").glob("commit-*/checkpoint.bin"))[-1]
        raw=latest.read_bytes()
        run(args,args.project,profile,args.stage+"-reload",SCRIPT,["readback",args.stage,digest(raw)])
        assert latest.read_bytes()==raw


if __name__=="__main__":
    main()
