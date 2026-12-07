"""Archive full 60 Hz camera observations and compute per-step differences."""
import argparse
import collections
import gzip
import hashlib
import itertools
import json
import math
from pathlib import Path

RATE = 60
FIXED = {"T1": 0, "T2": -17, "R1": 0, "R2": -22}


def difference(a, b, scale=1):
    return [(x-y)*scale for x,y in zip(a,b)]


def visible(point):
    return 0 <= point[0] < 1920 and 0 <= point[1] < 1080


def annotate(rows):
    previous = None
    for row in rows:
        row["eye_to_focus_cells"] = math.dist(row["camera"], [0, 0, row["focus_z"]])
        row["camera_velocity"] = None
        row["velocity_change"] = None
        row["focus_velocity"] = None
        row["focus_velocity_change"] = None
        row["player_sample_velocity"] = None
        row["reference_shift_px"] = None
        if previous:
            row["camera_velocity"] = difference(row["camera"],previous["camera"],RATE)
            row["focus_velocity"] = (row["focus_z"]-previous["focus_z"])*RATE
            row["player_sample_velocity"] = difference(row["player"],previous["player"],RATE)
            row["reference_shift_px"] = difference(row["reference_px"],previous["reference_px"])
            if previous["camera_velocity"] is not None:
                row["velocity_change"] = difference(row["camera_velocity"],previous["camera_velocity"])
                row["focus_velocity_change"] = row["focus_velocity"]-previous["focus_velocity"]
        previous = row


def stage_ranges(rows):
    output = []
    for name, group in itertools.groupby(rows,lambda r:r["stage"]):
        group = list(group)
        motion = [r for r in group if r["camera_velocity"] and math.hypot(*r["camera_velocity"]) > 0.002]
        output.append({"stage":name,"from":group[0]["tick"],"to":group[-1]["tick"],
                       "first_motion":motion[0]["tick"] if motion else None,
                       "last_motion":motion[-1]["tick"] if motion else None,
                       "motion_steps":len(motion),"end_focus":group[-1]["focus_z"],
                       "end_depth":group[-1]["depth"],"end_player":group[-1]["player"]})
    return output


def max_norm(rows, field):
    return max((math.hypot(*r[field]) for r in rows if r[field] is not None),default=0)


def encounters(rows):
    output = []
    for _, group in itertools.groupby(rows,lambda r:(r["phase"],r["card"])):
        group = list(group)
        first = group[0]
        if first["phase"] != "battle":
            continue
        bad = [r["tick"] for r in group if any(not visible(p) for p in r["enemy_px"].values())]
        delay = next((r["tick"]-first["tick"] for r in group
                      if abs(r["focus_z"]-FIXED[r["card"]])<3e-5),None)
        on_screen = next((r["tick"]-first["tick"] for r in group
                          if all(visible(p) for p in r["enemy_px"].values())),None)
        output.append({"card":first["card"],"tick":first["tick"],"time":first["time"],
                       "focus_z":first["focus_z"],"player":first["player"],
                       "initial_error":abs(first["focus_z"]-FIXED[first["card"]]),
                       "initial_enemy_px":first["enemy_px"],"full_view_after_steps":on_screen,
                       "offscreen_enemy_steps":bad,"fixed_after_steps":delay})
    return output


def metrics(rows):
    shots = [(r,e) for r in rows for e in r["shot_events"] if e[1]=="player"]
    moving = [r for r in rows if r["camera_velocity"] and math.hypot(*r["camera_velocity"])>.002]
    return {
        "samples":len(rows),"reference_world":rows[0]["reference"],
        "peak_player_speed":max_norm(rows,"player_sample_velocity"),
        "peak_eye_speed":max_norm(rows,"camera_velocity"),
        "peak_eye_velocity_change":max_norm(rows,"velocity_change"),
        "peak_focus_speed":max(abs(r["focus_velocity"] or 0) for r in rows),
        "peak_focus_velocity_change":max(abs(r["focus_velocity_change"] or 0) for r in rows),
        "peak_reference_shift_px":max_norm(rows,"reference_shift_px"),
        "player_outside_steps":sum(not visible(r["player_px"]) for r in rows),
        "valid_pointer_samples":sum(r["pointer_valid"] for r in rows),
        "max_reprojection_px":max(r["reprojection_px"] for r in rows),
        "paid_shots":len(shots),
        "max_shot_direction_error":max((math.dist(e[3],r["pre_shot_direction"]) for r,e in shots),default=0),
        "rotation_range":[min(r["rotation"][0] for r in rows),max(r["rotation"][0] for r in rows)],
        "fov_range":[min(r["fov"] for r in rows),max(r["fov"] for r in rows)],
        "motion_span_steps":moving[-1]["tick"]-moving[0]["tick"]+1 if moving else 0,
        "crossings":[[b["tick"],a["card"],b["card"],b["camera_velocity"]]
                     for a,b in zip(rows,rows[1:]) if a["card"]!=b["card"]],
        "stages":stage_ranges(rows),"encounters":encounters(rows),
    }


def read(path):
    opener = gzip.open if path.suffix==".gz" else open
    with opener(path,"rt",encoding="utf8") as file:
        return [json.loads(line) for line in file]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before",type=Path)
    parser.add_argument("after",type=Path)
    parser.add_argument("out",type=Path)
    args = parser.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    summary = {"physics_hz":RATE,"viewport_px":[1920,1080],"datasets":{}}
    baseline = None
    for version, path in [("before",args.before),("after",args.after)]:
        rows = read(path)
        cases = {}
        for case, group in itertools.groupby(rows,lambda r:r["case"]):
            group = list(group)
            assert case not in cases and list(range(1,len(group)+1)) == [r["tick"] for r in group]
            annotate(group)
            cases[case] = metrics(group)
        raw = b"".join((json.dumps(r,separators=(",",":"),sort_keys=True,allow_nan=False)+"\n").encode() for r in rows)
        (args.out/(version+".jsonl.gz")).write_bytes(gzip.compress(raw,compresslevel=6,mtime=0))
        summary["datasets"][version] = {"rows":len(rows),"bytes":len(raw),
                                        "sha256":hashlib.sha256(raw).hexdigest(),"cases":cases}
        if baseline is not None:
            assert len(rows)==len(baseline)
            changes=collections.Counter()
            for a,b in zip(baseline,rows):
                assert a.keys()==b.keys() and (a["case"],a["tick"])==(b["case"],b["tick"])
                changes.update(k for k in a if a[k]!=b[k])
            summary["changed_step_counts"]={k:changes[k] for k in sorted(rows[0])}
        else:
            baseline = rows
    before = summary["datasets"]["before"]["cases"]
    after = summary["datasets"]["after"]["cases"]
    invariant = ["input","player","player_sample_velocity","local","velocity","card","gates",
                 "mission","deployed","phase","time","tick","dash_until","pointer_valid"]
    checks = {
        "matched_54_cases": list(before)==list(after) and len(after)==54,
        "identical_inputs_gameplay_and_gates": all(summary["changed_step_counts"][k]==0 for k in invariant),
        "view_matches_68_pitch_34_5_fov": all(
            all(abs(a+68)<0.001 for a in v["rotation_range"]) and v["fov_range"]==[34.5,34.5]
            for cases in [before,after] for v in cases.values()),
        "player_remains_visible": all(v["player_outside_steps"]==0 for v in after.values()),
        "valid_input_ground_reprojects": all(v["max_reprojection_px"]<0.001 for v in after.values()),
        "paid_projectiles_keep_aim_direction": all(v["max_shot_direction_error"]<1e-6
            for v in after.values()) and sum(v["paid_shots"] for v in after.values())>0,
        "walk_arrives_fixed_including_late_kills": all(
            after[f"{leg}/{route}/walk"]["encounters"][-1]["fixed_after_steps"]==0
            for leg in ["T1","R1"] for route in ["out","exit"]),
        "extreme_opening_visibility_and_settling_observed": all(
            after[f"{leg}/exit/chained_dash"]["encounters"][-1][metric] is not None
            for leg in ["T1","R1"] for metric in ["full_view_after_steps","fixed_after_steps"]),
        "return_to_room_centers_restores_framing": all(
            abs(v["stages"][-1]["end_focus"]-FIXED[k.split("/")[0]])<3e-5 and
            abs(v["stages"][-1]["end_depth"]-(13 if k.startswith("T") else 17))<3e-5
            for k,v in after.items() if "/return/" in k),
        "lateral_bay_visits_hold_framing": all(
            stage["motion_steps"]==0 for k,v in after.items() if "/bay/" in k
            for stage in v["stages"] if stage["stage"] in ["bay_in","bay_out"]),
        "focus_speed_bounded": max(v["peak_focus_speed"] for v in after.values())<27.001,
    }
    summary["checks"] = checks
    (args.out/"comparison.json").write_text(json.dumps(summary,indent=2)+"\n",encoding="utf8")
    if not all(checks.values()):
        raise SystemExit([key for key, passed in checks.items() if not passed])


if __name__ == "__main__":
    main()
