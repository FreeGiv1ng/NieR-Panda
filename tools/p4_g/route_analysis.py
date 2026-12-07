"""Read full journals, derive stage/resource summaries, and compare P4-F-R01 prefixes."""
import argparse
from collections import Counter, defaultdict
import gzip
from itertools import groupby, zip_longest
import json
from pathlib import Path


def records(path):
    with gzip.open(path, "rt", encoding="utf8") as f:
        yield from (json.loads(line) for line in f)


def stage_summary(path):
    output = []
    stage = None
    for row in records(path):
        data = row["data"]
        if row["kind"] == "combat" and data["type"] == "boss_phase":
            if stage:
                stage["end_time"] = data["time"]
            stage = dict(phase=data["phase"], start_time=data["time"], start_tick=row["tick"],
                         shots=0, dash=0, pulse=0, energy_paid=0.0, graze_payments=0,
                         first_hp=None, last_hp=None, least_hp=None, peak_projectiles=0, peak_living=0)
            output.append(stage)
        if not stage: continue
        if row["kind"]=="receipt" and data["accepted"]:
            if data["kind"] in ("shot","dash","pulse"):
                stage["shots" if data["kind"]=="shot" else data["kind"]] += 1
                stage["energy_paid"] -= data["actual"]
            elif data["kind"]=="graze":
                stage["graze_payments"] += 1
        elif row["kind"]=="step" and data["card"]=="B":
            life=data["hp"][0]
            if stage["first_hp"] is None: stage["first_hp"]=life
            stage["last_hp"]=life
            stage["least_hp"]=life if stage["least_hp"] is None else min(stage["least_hp"],life)
            stage["peak_projectiles"]=max(stage["peak_projectiles"],len(data["shots"]))
            stage["peak_living"]=max(stage["peak_living"],sum(t["hp"]>0 for t in data["targets"].values()))
        elif row["kind"]=="combat" and data["type"]=="mission_terminal":
            stage["end_time"]=data["time"]
            stage["terminal"]=data["reason"]
            stage=None
    for row in output:
        row["duration_seconds"]=row["end_time"]-row["start_time"]
    return output


def tick_records(path):
    for tick, rows in groupby(records(path),key=lambda r:r["tick"]):
        group = defaultdict(list)
        for r in rows:
            group[r["kind"]].append(r["data"])
        yield tick, group


def changed_fields(a,b):
    if isinstance(a,dict) and isinstance(b,dict):
        return [k for k in sorted(set(a)|set(b)) if a.get(k)!=b.get(k) or (k in a)!=(k in b)]
    return ["value"] if a!=b else []


def parent_prefix(original, current):
    counts = Counter()
    first = {}
    prior_ticks=0
    for (t,a),(u,b) in zip(tick_records(original),tick_records(current)):
        assert t==u
        # The old driver stops at ACCESS and serializes its end-of-route checks.
        # Compare all in-game rows, including that step's final positional readback.
        if "finish" in a:
            b={k:b[k][:len(v)] for k,v in a.items() if k in b and k!="finish"}
            a={k:v for k,v in a.items() if k!="finish"}
        for kind in sorted(set(a)|set(b)):
            for old,new in zip_longest(a.get(kind,[]),b.get(kind,[])):
                fields=(["row_added"] if old is None else ["row_absent"] if new is None else changed_fields(old,new))
                for field in fields:
                    key=f"{kind}.{field}"
                    counts[key]+=1
                    first.setdefault(key,t)
        prior_ticks=t
    return dict(through_tick=prior_ticks,changes_by_field=counts,first_tick=first)


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("folder",type=Path)
    p.add_argument("--parent",type=Path,required=True)
    args=p.parse_args()
    result={}
    for mode in ["low","capacity","retries"]:
        src=args.folder/f"{mode}-30"/"trace.jsonl.gz"
        stages=stage_summary(src)
        result[mode]=dict(stages=stages)
        if mode!="retries":
            old=args.parent/f"{mode}-30"/"trace.jsonl.gz"
            result[mode]["parent_comparison"]=parent_prefix(old,src)
    (args.folder/"analysis.json").write_text(json.dumps(result,ensure_ascii=False,indent=2)+"\n","utf8")


if __name__=="__main__":
    main()
