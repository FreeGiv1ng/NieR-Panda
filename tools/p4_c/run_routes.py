"""Run the formal R3 campaign using isolated profiles. Preserve each full journal."""
import argparse
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

def run(args, mode, rate, scratch, folder, script="res://tools/p4_c/route.gd"):
    folder.mkdir(parents=True,exist_ok=False)
    env=dict(os.environ,APPDATA=str(scratch),LOCALAPPDATA=str(scratch))
    cmd=[args.godot,"--headless","--fixed-fps",str(rate),"--path",str(args.project),
         "--log-file",str(scratch/"godot.log"),"--script",script,"--",
         folder.as_posix(),(scratch/"slot").as_posix(),mode]
    proc=subprocess.run(cmd,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=180)
    msg=re.sub(r"\x1b\[[0-9;]*m","",proc.stdout.decode("utf8","replace"))
    for loc in [args.project,scratch,folder,Path.home()]:
        for spelling in (loc.as_posix(),str(loc)):
            msg=re.sub(re.escape(spelling),"<local>",msg,flags=re.I)
    (folder/"engine.log").write_text(msg.replace("\r\n","\n"),encoding="utf8",newline="\n")
    raw=folder/"trace.jsonl"
    row={"mode":mode,"rate":rate,"exit":proc.returncode}
    if raw.is_file():
        data=raw.read_bytes()
        (folder/"trace.jsonl.gz").write_bytes(gzip.compress(data,compresslevel=6,mtime=0))
        raw.unlink()
        row.update(bytes=len(data),lines=len(data.splitlines()),sha256=hashlib.sha256(data).hexdigest())
    if (folder/"results.json").is_file():
        results=json.loads((folder/"results.json").read_bytes())
        row.update(checks=len(results["checks"]),failures=results["failures"],steps=results["steps"],display_frames=results["display_frames"])
    row["passed"]=proc.returncode==0 and row.get("failures")==[] and not re.search(r"^(SCRIPT ERROR|ERROR|WARNING):",msg,re.M)
    print(row,flush=True)
    return row

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--project",type=Path,required=True)
    p.add_argument("--out",type=Path,required=True)
    p.add_argument("--godot",required=True)
    p.add_argument("--modes",nargs="+",default=["source","local","load"])
    p.add_argument("--rates",type=int,nargs="+",default=[30,144])
    args=p.parse_args()
    args.project=args.project.resolve()
    out=args.out.resolve()
    out.mkdir(parents=True,exist_ok=False)
    rows=[]
    paired={}
    for mode in args.modes:
        for rate in args.rates:
            with tempfile.TemporaryDirectory() as name:
                work=Path(name)
                result=run(args,mode,rate,work,out/f"{mode}-{rate}")
                rows.append(result)
                if mode=="source" and result["passed"]:
                    rows.append(run(args,"readback",rate,work,out/f"readback-{rate}"))
        if args.rates==[30,144]:
            for route in ([mode,"readback"] if mode=="source" else [mode]):
                journals=[out/f"{route}-{r}"/"trace.jsonl.gz" for r in args.rates]
                paired[route]=all(j.is_file() for j in journals) and gzip.decompress(journals[0].read_bytes())==gzip.decompress(journals[1].read_bytes())
    report=dict(runs=rows,exact_bytes_equal=paired,passed=all(r["passed"] for r in rows) and all(paired.values()))
    (out/"comparison.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf8",newline="\n")
    raise SystemExit(int(not report["passed"]))
