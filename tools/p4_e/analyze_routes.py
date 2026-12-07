"""Summarize exact R5 threat intervals and resource receipts in full campaign journals."""
import argparse
from collections import Counter
import gzip
import json
from pathlib import Path

EPS = 1e-8


def gaps(start, end, intervals):
    """Complement of the union of half-open threat intervals on the guard clock."""
    result = []
    cursor = start
    for left, right in sorted(intervals):
        left, right = max(start, left), min(end, right)
        if right <= left:
            continue
        if left > cursor + EPS:
            result.append([cursor-start, left-start])
        cursor = max(cursor, right)
    if cursor < end - EPS:
        result.append([cursor-start, end-start])
    return result


def summary(steps, events):
    first, last = steps[0], steps[-1]
    start = first["time"] + first["mission"]["deadline_left"] - 30.0
    end = last["mission"]["terminal_at"]
    assert last["mission"]["status"] in ("failure","success") and end >= start
    # Initial-frame callbacks precede the first sampled step. An older exact-time
    # natural receipt ending at the activation boundary belongs to preparation.
    active = [(kind,d) for kind,d in events if start-EPS <= d.get("time",-1) <= end+EPS]
    ledger = {}
    supply_seconds = 0.0
    balances = []
    actors = {}
    shooter_positions = {}
    observed_owners = {}
    firing = {}
    exit_reasons = Counter()
    deaths = {}
    projectile = {}
    departures = {}
    cancelled = {}
    node_hits = []
    engaged_until = {}
    for d in steps:
        for key, actor in d["actors"].items():
            actors[key] = actor[1]
            if actor[0] in ("N01","N02"):
                xyz = d["targets"][key]["point"]
                shooter_positions[xyz[0],xyz[2]] = key
        for shot in d["shots"]:
            if shot.get("source_key"):
                observed_owners[shot["id"]] = shot["source_key"]
    for kind, d in active:
        t = d["time"]
        if kind == "receipt":
            if d["generation"] != first["generation"] or d.get("from",start) < start-EPS:
                continue
            key = d["kind"]
            r = ledger.setdefault(key,dict(accepted=0,refused=0,nominal_accepted=0.0,actual=0.0,overflow=0.0))
            if d["accepted"]:
                r["accepted"] += 1
                for field in ("actual","overflow"):
                    r[field] += d[field]
                r["nominal_accepted"] += d["nominal"]
            else:
                r["refused"] += 1
            if key == "supply":
                supply_seconds += t-d["from"]
            balances.append((d["before"],d["balance"]))
        elif kind == "deployment_event" and d["key"].startswith("R5."):
            if d["type"] == "activated":
                actors[d["key"]] = t
            elif d["type"] == "cancelled":
                cancelled[d["key"]] = [t-start,d.get("reason")]
        elif kind == "combat":
            if (d["type"] in ("graze_enter","graze_reward") or
                    d["type"] == "contact" and d.get("part") == "player_hurt" or
                    d["type"] == "exit" and d["reason"] in ("pulse","cancel","node_hit","player_hit")):
                engaged_until[d["id"]] = t
            if d["type"] == "target_death":
                deaths[d["target"]] = t
            elif d["type"] == "node_hit":
                node_hits.append([t-start,d["id"],d["integrity"]])
            elif d["type"] == "shot":
                projectile[d["id"]] = (t, d["faction"])
                if d["faction"] == "enemy":
                    xyz = d["position"]
                    # Every R5 emitter stays at its own unique birth point. This
                    # also identifies shots intercepted inside their first step.
                    key = shooter_positions[xyz[0],xyz[2]]
                    assert observed_owners.get(d["id"],key) == key
                    firing.setdefault(key,[]).append(t-start)
            elif d["type"] == "exit":
                departures[d["id"]] = t
                if d["kind"] != "player":
                    exit_reasons[d["reason"]] += 1

    enemy_intervals = {k:(t,deaths.get(k,end)) for k,t in actors.items()}
    flights = [(t,departures.get(k,end)) for k,(t,faction) in projectile.items() if faction=="enemy"]
    empty = gaps(start, end, list(enemy_intervals.values()) + flights)
    seconds = [b-a for a,b in empty]
    engaged_flights = [(projectile[k][0],t) for k,t in engaged_until.items()
                       if k in projectile and projectile[k][1] == "enemy"]
    engaged_gaps = gaps(start, end, list(enemy_intervals.values()) + engaged_flights)
    engaged_seconds = [b-a for a,b in engaged_gaps]
    actor_gaps = gaps(start, end, list(enemy_intervals.values()))
    actor_only_tail = end-start-actor_gaps[-1][0] if actor_gaps and abs(actor_gaps[-1][1]-(end-start))<EPS else 0.0
    last_wave = [v for k,v in enemy_intervals.items() if k.startswith("R5.C")]
    idle_c = gaps(start,end,last_wave)
    waves = {}
    for wave in "ABC":
        prefix = "R5."+wave
        waves[wave] = dict(deployed={k:t-start for k,t in actors.items() if k.startswith(prefix)},
                           cancelled={k:v for k,v in cancelled.items() if k.startswith(prefix)})
    hp_start = first["hp"][0]
    peak = dict(enemies=0,enemy_shots=0,white_shots=0,combined_shots=0)
    for d in steps:
        peak["enemies"] = max(peak["enemies"],sum(v["hp"]>0 for v in d["targets"].values()))
        kinds = Counter(shot["faction"] for shot in d["shots"])
        for field, n in zip(("enemy_shots","white_shots","combined_shots"),
                            (kinds["enemy"],kinds["player"],sum(kinds.values()))):
            peak[field] = max(peak[field],n)
    start_balance = balances[0][0] if balances else first["energy"][0]
    end_balance = balances[-1][-1] if balances else start_balance
    assert abs(start_balance + sum(r["actual"] for r in ledger.values()) - end_balance) < 0.00001
    assert len(node_hits) == 6-last["mission"]["integrity"]
    return dict(generation=first["generation"],start=start,terminal=end,duration=end-start,
                status=last["mission"]["status"],reason=last["mission"]["reason"],
                hp_start=hp_start,hp_end=last["hp"][0],integrity=last["mission"]["integrity"],
                node_hits=node_hits,energy_start=start_balance,energy_at_terminal=end_balance,
                energy_at_terminal_step_end=last["energy"][0],ledger=ledger,supply_seconds=supply_seconds,
                waves=waves,enemy_projectile_exits=exit_reasons,peak_per_physics_step=peak,
                final_wave_actor_windows={k:[a-start,b-start] for k,(a,b) in enemy_intervals.items() if k.startswith("R5.C")},
                final_wave_emissions={k:dict(shot_count=len(firing.get(k,[])),volley_times_s=sorted(set(firing.get(k,[]))))
                                      for k in actors if k in shooter_positions.values() and k.startswith("R5.C")},actors_alive_at_terminal=sorted(set(actors)-set(deaths)),
                gap_intervals_s=empty,gap_total_s=sum(seconds),gap_longest_s=max(seconds,default=0.0),
                trailing_gap_s=seconds[-1] if empty and abs(empty[-1][1]-(end-start))<EPS else 0.0,
                engaged_gap_intervals_s=engaged_gaps,engaged_gap_total_s=sum(engaged_seconds),
                engaged_gap_longest_s=max(engaged_seconds,default=0.0),
                engaged_trailing_gap_s=engaged_seconds[-1] if engaged_gaps and abs(engaged_gaps[-1][1]-(end-start))<EPS else 0.0,
                actor_only_trailing_gap_s=actor_only_tail,
                final_wave_live_seconds=end-start-sum(b-a for a,b in idle_c),
                final_wave_first_activation_s=min((a-start for a,b in last_wave),default=None))


def read_journal(path):
    combats = []
    markers = {"guard_start": [], "guard_end": []}
    steps = []
    events = []
    between = []
    with gzip.open(path,"rt",encoding="utf8") as f:
        for line in f:
            row = json.loads(line)
            kind, d = row["kind"], row["data"]
            if kind in markers:
                markers[kind].append(d)
            if kind in ("receipt","deployment_event","combat"):
                between.append((kind,d))
            if kind != "step":
                continue
            if d["card"] == "R5" and (steps or d["phase"] == "battle" and d["mission"]["status"]=="active"):
                steps.append(d)
                events.extend(between)
                if d["mission"]["status"] != "active":
                    combats.append(summary(steps,events))
                    steps,events = [],[]
            between.clear()
    if steps:
        raise ValueError("unfinished R5 segment in "+str(path))
    for index, encounter in enumerate(combats):
        for kind, captured in markers.items():
            if index >= len(captured):
                continue
            witness = captured[index]
            if "generation" in witness:
                assert encounter["generation"] == witness["generation"]
            if "start" in witness:
                assert abs(encounter["start"] - witness["start"]) < EPS
            if "deadline" in witness:
                assert abs(encounter["start"] + 30 - witness["deadline"]) < EPS
            encounter[kind] = witness
    return combats


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("routes",type=Path)
    parser.add_argument("--rate",type=int,default=30)
    parser.add_argument("--out",type=Path)
    args=parser.parse_args()
    paths=sorted(args.routes.glob(f"*-{args.rate}/trace.jsonl.gz"))
    if not paths: raise SystemExit("No full journals for requested rate")
    results={p.parent.name:read_journal(p) for p in paths}
    (args.out or args.routes/"tactics.json").write_text(json.dumps(results,ensure_ascii=False,indent=2)+"\n","utf8",newline="\n")
if __name__ == "__main__":
    main()
