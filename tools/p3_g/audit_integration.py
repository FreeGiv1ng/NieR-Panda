"""Independently audit the fixed-step journal and the actual single-slot transactions."""
import argparse
from collections import Counter
import gzip
import hashlib
import json
import math
from pathlib import Path


def audit(raw):
    counters = Counter()
    last_sequences = {}
    balances = {}
    openings = {}
    commits = []
    resets = []
    transactions = []
    last_time = {}
    supply = {"nominal":0.0, "actual":0.0, "overflow":0.0}
    paths = 0
    rooms = []
    first_graze = None
    phases = []
    recipient_id = set()
    shot_ids = set()
    exit_ids = set()
    # A lifecycle boundary moves pending cleanup events into the next step's
    # journal. Keep the event's generation, even at zero-time room entry.
    event_generation = 0
    for line in raw.splitlines():
        entry = json.loads(line)
        data = entry["data"]
        if entry["kind"] == "room_ready":
            rooms.append(data["card"])
            gen = data["generation"]
            assert gen not in openings
            openings[gen] = balances[gen] = data["energy"]
            continue
        if entry["kind"] == "transaction":
            transactions.append(data)
            continue
        if entry["kind"] == "recovery":
            phases.append([data["event"],data["detail"]["id"]])
            if data["event"] == "checkpoint_committed":
                commits.append(data)
            continue
        if entry["kind"] not in {"physics","cleanup"}:
            continue
        if entry["kind"] == "physics":
            room = data["card"]
            gen = data["generation"]
            assert rooms[-1] == room
            assert data["step"] == last_time.get(gen,0)+1
            assert math.isclose(data["at"],data["step"]/60,abs_tol=1e-9)
            last_time[gen] = data["step"]
            assert 0 <= data["hp"] <= data["max_hp"] <= 6
            assert 0 <= data["energy"] <= 100
            if data["path"]:
                p = data["path"]
                assert p[0]["t0"] == 0 and p[-1]["t1"] == 1
                assert p[-1]["to"] == data["position"]
                for a,b in zip(p,p[1:]):
                    assert a["to"]==b["from"] and abs(a["t1"]-b["t0"])<1e-8
                paths += len(p)
        for ev in data.get("history",data.get("events",[])):
            if isinstance(ev,list):
                event_generation = ev[1]
                continue
            if "type" in ev:
                kind = ev["type"]
                counters["event/"+kind] += 1
                if kind in ("shot","exit"):
                    ids = shot_ids if kind=="shot" else exit_ids
                    key = event_generation,ev["id"]
                    assert key not in ids
                    ids.add(key)
                if kind=="graze_reward":
                    key = event_generation,ev["id"]
                    assert key not in recipient_id
                    recipient_id.add(key)
                    if first_graze is None:
                        first_graze = room
                continue
            seq = ev["sequence"]
            gen = ev["generation"]
            assert seq == last_sequences.get(gen,0)+1
            last_sequences[gen] = seq
            assert math.isclose(ev["before"],balances[gen],abs_tol=1e-9,rel_tol=0), (
                f"unexplained balance change at generation {gen}, sequence {seq}: "
                f"{balances[gen]} -> {ev['before']}")
            kind = ev["kind"]
            counters["ledger/"+kind] += 1
            if kind in ("shot","pulse","dash"):
                assert ev["nominal"] == {"shot":4,"pulse":30,"dash":20}[kind]
                actual = -ev["nominal"] if ev["accepted"] else 0
                if ev["accepted"]:
                    counters["paid/"+kind]+=1
            elif kind == "checkpoint_reset":
                assert ev["accepted"] and ev["target"] == ev["balance"] == 100
                assert ev["overflow"] == 0 and not ev["reason"]
                actual = ev["target"] - ev["before"]
                assert ev["nominal"] == actual
                resets.append(ev)
            else:
                assert ev["accepted"] and kind in {"natural","supply","graze"}
                actual = min(ev["nominal"],100-ev["before"])
                assert math.isclose(ev["overflow"],ev["nominal"]-actual,abs_tol=1e-9)
                if kind == "natural":
                    duration = ev["time"] - ev["from"]
                    slow = ev["combat_seconds"]
                    assert 0 <= slow <= duration
                    assert math.isclose(ev["nominal"],slow*8+(duration-slow)*22,abs_tol=1e-9)
                elif kind == "graze":
                    assert ev["nominal"] == 5
                else:
                    assert math.isclose((ev["time"]-ev["from"])*65,ev["nominal"],abs_tol=1e-9)
                    for k in supply:
                        supply[k]+=ev[k]
            assert math.isclose(actual,ev["actual"],abs_tol=1e-9)
            assert math.isclose(ev["before"]+actual,ev["balance"],abs_tol=1e-9)
            balances[gen] = ev["balance"]
        if entry["kind"] == "physics":
            assert math.isclose(balances[data["generation"]],data["energy"],abs_tol=1e-9,rel_tol=0)
    assert phases==[["checkpoint_committed","CP-01"],["checkpoint_committed","CP-02"],
                    ["checkpoint_skipped","CP-03"],["checkpoint_restored","CP-02"]]
    first, saved, before, restored = transactions
    assert len(resets) == len(commits) == 2
    for reset,commit,record in zip(resets,commits,(first,saved)):
        detail = commit["detail"]
        assert reset["generation"] == commit["generation"] == record["generation"]
        assert reset["time"] == commit["time"] and reset["sequence"] == detail["resource_sequence"]
        assert reset["checkpoint"] == detail["id"] == record["snapshot"]["checkpoint"]
        assert reset["fingerprint"] == detail["fingerprint"] == record["fingerprint"]
        assert reset["target"] == detail["energy"] == record["snapshot"]["energy"]
    for gen,opening in openings.items():
        if gen == 1:
            expected = 100
        elif gen == restored["generation"]:
            expected = saved["snapshot"]["energy"]
        else:
            expected = balances[gen-1]
        assert math.isclose(opening,expected,abs_tol=1e-9,rel_tol=0)
    assert first["fingerprint"]!=saved["fingerprint"]
    assert saved["fingerprint"]==before["fingerprint"]==restored["fingerprint"]
    assert before["world"]==restored["world"] and before["snapshot"]==restored["snapshot"]
    assert restored["world"]["spent"]=={"H-01":True} and restored["world"]["zones"]["REST.F"]["infected"]
    assert rooms==["STORY","R1","LINK-02","R2","LINK-03","R3","REST","R4","LINK-04","R5","LINK-05","R6","REST"]
    assert first_graze=="R5" and len(recipient_id)==1 and shot_ids==exit_ids
    return {"checks":"passed","steps":sum(last_time.values()),"path_segments":paths,"room_sequence":rooms,
            "first_awarded_graze":first_graze,"paid":sum(v for k,v in counters.items() if k.startswith("paid/")),
            "resource_rows":sum(last_sequences.values()),"supply":supply,"event_counts":dict(counters),
            "account_openings":openings,"checkpoint_resets":resets,
            "checkpoint_events":phases,"all_shots_retired":len(exit_ids),"sha256":hashlib.sha256(raw).hexdigest()}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run",type=Path)
    parser.add_argument("--out",required=True,type=Path)
    args=parser.parse_args()
    sides=[gzip.decompress((args.run/str(rate)/"trace.jsonl.gz").read_bytes()) for rate in (30,144)]
    assert sides[0]==sides[1]
    result=audit(sides[0])
    args.out.write_text(json.dumps(result,indent=2)+"\n",encoding="utf8",newline="\n")
    print(result)


if __name__=="__main__":
    main()
