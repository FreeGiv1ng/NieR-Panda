"""Replay affected legacy fixtures in an isolated copy. Keeps historical expected failures."""
import argparse
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[2]
EVIDENCE=ROOT/"docs/evidence"
D=EVIDENCE/"p4-d"
BALANCE=EVIDENCE/"p4-d-balance"


def write(p,x):
    p.write_text(json.dumps(x,ensure_ascii=False,indent=2)+"\n","utf8",newline="\n")

def raw(path):
    return gzip.decompress(path.read_bytes()) if path.suffix==".gz" else path.read_bytes()

def field_diff(a,b,path):
    if a == b:
        return
    if isinstance(a,dict) and isinstance(b,dict):
        for key in sorted(a.keys() | b.keys()):
            if key not in a or key not in b:
                yield path + "/" + key
            else:
                yield from field_diff(a[key], b[key], path + "/" + key)
    elif isinstance(a,list) and isinstance(b,list) and len(a)==len(b):
        for i,(x,y) in enumerate(zip(a,b)):
            yield from field_diff(x,y,path + "/" + str(i))
    else:
        yield path


def journal_diff(a,b):
    def by_identity(content):
        rows,occurrences={},{}
        for line in content.splitlines():
            item=json.loads(line)
            key=item["tick"],item["kind"]
            seq=occurrences.get(key,0)
            occurrences[key]=seq+1
            rows[key+(seq,)]=line
        return rows
    left,right=by_identity(a),by_identity(b)
    result={}
    for key in sorted(left.keys() | right.keys()):
        if left.get(key)==right.get(key):
            continue
        if key not in left:
            fields=["+"+key[1]]
        elif key not in right:
            fields=["-"+key[1]]
        else:
            fields=field_diff(json.loads(left[key])["data"],json.loads(right[key])["data"],key[1])
        for field in fields:
            r=result.setdefault(field, {"first_tick":key[0],"count":0})
            r["count"]+=1
    return result


def compare(path, reference, keep):
    data=path.read_bytes()
    matches=raw(reference)==data
    entry=dict(bytes=len(data),sha256=hashlib.sha256(data).hexdigest(),
               baseline=reference.relative_to(ROOT).as_posix(),equal=matches)
    if not matches:
        target=keep/path.name
        if path.suffix==".jsonl" or len(data)>150000:
            target=Path(str(target)+".gz");target.write_bytes(gzip.compress(data,mtime=0))
        else:target.write_bytes(data)
        assert raw(target)==data
        entry["archive"]=target.name
        if path.name=="trace.jsonl" and keep.name.startswith("old-"):
            write(keep/"fields.json",journal_diff(raw(reference),data))
    return entry

def trial(godot, project, name, script, rate, mode, baseline, names, dest):
    with tempfile.TemporaryDirectory() as p:
        p=Path(p);out=p/"out";out.mkdir();slot=p/"slot";slot.mkdir()
        args=[out.as_posix(),slot.as_posix()]
        if name=="r02":args=[(out/"checks.json").as_posix()]
        if name=="r4-contacts":args=args[:1]
        if mode:args.append(mode)
        proc=subprocess.run([godot,"--headless","--fixed-fps",str(rate),"--path",str(project),"--resolution","1920x1080","--log-file",str(p/"private.log"),"--script",script,"--",*args],
            capture_output=True,env=dict(os.environ,APPDATA=str(p),LOCALAPPDATA=str(p)),timeout=180)
        log=(proc.stdout+proc.stderr).decode("utf8","replace").replace("\r\n","\n")
        log=re.sub(r"\x1b\[[0-9;]*m","",log)
        for local in [ROOT,p,Path.home()]:
            for s in (str(local),local.as_posix()):
                log=re.sub(re.escape(s),"<local>",log,flags=re.I)
        keep=dest/name;keep.mkdir()
        (keep/"engine.log").write_text(log,"utf8",newline="\n")
        entry=dict(name=name,script=script,rate=rate,mode=mode,exit=proc.returncode,files={})
        for filename in names:
            f=out/filename
            prev=baseline/filename
            if not prev.exists():prev=Path(str(prev)+".gz")
            entry["files"][filename]=compare(f,prev,keep)
            if filename in ("checks.json","results.json"):
                result=json.loads(f.read_bytes())
                checks=result["checks"]
                def passed(c):
                    return (c[-1] if isinstance(c,list) else c.get("passed",c.get("ok",False))) is True
                entry.update(checks=len(checks),passed=sum(map(passed,checks)),failures=[c for c in checks if not passed(c)])
        return entry

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("project",type=Path)
    parser.add_argument("dest",type=Path)
    parser.add_argument("--godot",required=True)
    args=parser.parse_args()
    args.dest.mkdir(parents=True,exist_ok=False)
    jobs=[("r02","p4_a/r02_boundaries",60,None,EVIDENCE/"p4-c/regression/r02",["checks.json"]),
          ("r4-contacts","p4_d_balance/combat",60,None,BALANCE/"combat",["results.json","events.jsonl"])]
    for rate in (30,144):
        jobs.append((f"p3-f-{rate}","p3_f/chain_checks",rate,None,EVIDENCE/f"p4-c/regression/p3-f-{rate}",["results.json","trace.jsonl"]))
    for mode in ("suppress","skip_failure"):
        jobs.append((f"old-{mode}","p4_d_balance/route",30,mode,BALANCE/f"routes/{mode}-30",["results.json","trace.jsonl"]))
    rows=[]
    for n,s,r,m,b,files in jobs:
        entry=trial(args.godot,args.project.resolve(),n,"res://tools/"+s+".gd",r,m,b,files,args.dest)
        rows.append(entry);print(n,entry["exit"],entry["passed"],entry["checks"],flush=True)
        write(args.dest/"checks.json",rows)
if __name__=="__main__":main()
