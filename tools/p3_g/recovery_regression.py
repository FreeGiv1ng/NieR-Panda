"""Rerun the recovery regressions in an already imported, public indexed project."""
import argparse
import gzip
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
BASE = "8f546ecd8a034a93d7516a993cc42b97fce2218a"
sys.dont_write_bytecode = True
sys.path.insert(0,str(ROOT/"tools/p3_f"))
from regression import ENV_KEYS, execute, git, public_index, save
sys.path.insert(0,str(ROOT/"tools/p3_final"))
from compare_traces import compare_checkpoint_journal


def compare_history(project, new, baseline):
    labels = {
        "B motion":("abc/motion/30/trace.csv","regression/locked/abc/motion/30/trace.csv"),
        "C combat":("abc/combat-30/trace.jsonl","regression/locked/abc/combat-30/trace.jsonl"),
        "D dash":("d/dash-30/curves.jsonl","regression/locked/d/dash-30/curves.jsonl"),
        "D combat":("d/30/trace.jsonl","regression/locked/d/30/trace.jsonl"),
        "E missions":("e/30/trace.jsonl.gz","regression/locked/e/30/trace.jsonl.gz"),
        "F chain":("f-chain/30/trace.jsonl.gz","chain/recheck/30/trace.jsonl.gz"),
        "F edges":("f-edges/30/trace.jsonl.gz","edges/semantic-regression/30/trace.jsonl.gz"),
        "F dash CP03":("f-dash/30/trace.jsonl.gz","lab/dash/30/trace.jsonl.gz")
    }
    energy_script = "scripts/combat/shared_energy.gd"
    same_account = git(project,"rev-parse",":"+energy_script) == git(project,"rev-parse",baseline+":"+energy_script)
    summary = []
    for label,(current, archived) in labels.items():
        before = git(project,"show",baseline+":docs/evidence/p3-f/"+archived)
        now = (new/current).read_bytes()
        if current.endswith(".gz"):
            before,now = gzip.decompress(before),gzip.decompress(now)
        before,now = before.replace(b"\r\n",b"\n"),now.replace(b"\r\n",b"\n")
        row = {"name":label,"archived":archived,"current":current,"lines":len(now.splitlines()),
               "base_sha256":hashlib.sha256(before).hexdigest(),"current_sha256":hashlib.sha256(now).hexdigest(),
               "equal":before==now,"passed":before==now}
        if label.startswith("F ") and not same_account:
            try:
                row["checkpoint_comparison"] = compare_checkpoint_journal(before, now, label)
                row["passed"] = True
            except (KeyError, TypeError, ValueError) as error:
                row["passed"] = False
                row["error"] = str(error)
        summary.append(row)
    save(new/"history.json",{"base":baseline,"text":"decompressed; LF normalized","traces":summary})
    if not all(row["passed"] for row in summary):
        raise ValueError("Unexpected history change; inspect history.json")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",type=Path,required=True,help="Windows executable, used directly for process termination")
    parser.add_argument("--project",type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True,help="Output of tools/p3_f/regression.py --suite d e abc")
    parser.add_argument("--compare-only",action="store_true")
    args=parser.parse_args()
    project,out=args.project.resolve(),args.out.resolve()
    args.godot=args.godot.resolve()
    existing=json.loads((out/"inputs.json").read_bytes())["sources"]
    if public_index(project)!=existing:
        raise ValueError("Runtime inputs changed before recovery regressions")
    if not args.compare_only:
        (project/"build").mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="g-regression-",dir=project/"build") as temp:
            scratch=Path(temp)
            env=os.environ.copy()
            for key in ENV_KEYS:
                folder=scratch/key
                folder.mkdir()
                env[key]=str(folder)
            def run(label, command):
                execute(args,project,out,scratch,env,label,command,timeout=300)
            engine=[str(args.godot),"--path",str(project),"--headless","--log-file",str(scratch/"engine.log")]
            for script in ["schema_checks","reward_checks"]:
                run(script,engine+["--script","res://tools/p3_f/"+script+".gd"])
            ui=scratch/"fresh-ui"
            ui.mkdir()
            run("f-ui",engine+["--fixed-fps","60","--script","res://tools/p3_f/ui_checks.gd","--",str(ui)])
            (out/"ui-checks.json").write_bytes((ui/"ui-checks.json").read_bytes())
            for name,script in [("chain","chain_checks"),("edges","flow_edges"),("dash","checkpoint_dash")]:
                run("f-"+name,[sys.executable,"tools/p3_f/run_chain.py","--project",str(project),
                    "--godot",str(args.godot),"--out",str(out/("f-"+name)),"--script","res://tools/p3_f/"+script+".gd"])
            for name,script in [("store","store_trials"),("restart","run_restart")]:
                run("f-"+name,[sys.executable,"tools/p3_f/"+script+".py","--godot",str(args.godot),"--out",str(out/("f-"+name))])
    compare_history(project,out,BASE)
    if public_index(project)!=existing:
        raise ValueError("Runtime inputs changed during regression")


if __name__=="__main__":
    main()
