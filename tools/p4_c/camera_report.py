"""Compress the raw step records and summarize M-to-L framing and first volleys."""
import argparse
from collections import defaultdict
import gzip
import hashlib
import json
import math
from pathlib import Path
import shutil


def load_cases(path):
    cases = defaultdict(list)
    for line in path.read_bytes().splitlines():
        row = json.loads(line)
        cases[row["case"]].append(row)
    return cases


def inside(point):
    return 0 <= point[0] < 1920 and 0 <= point[1] < 1080


def fixed(row):
    return abs(row["focus_z"] + 46) < 3e-5 and abs(row["depth"] - 21) < 3e-5


def describe(rows, sight):
    result = {"steps": len(rows), "cards": [], "peak_pan": 0.0, "peak_depth_speed": 0.0,
              "outside_player": sum(not inside(r["player_px"]) for r in rows),
              "max_reprojection_px": max(r["reprojection_px"] for r in rows),
              "max_pan_step_change": 0, "max_depth_speed_step_change": 0,
              "max_static_reference_shift_px": 0}
    previous = None
    last_pan = last_zoom = 0.0
    for row in rows:
        if not result["cards"] or result["cards"][-1][0] != row["card"]:
            result["cards"].append([row["card"], row["tick"]])
        if previous:
            pan = 60 * (row["focus_z"] - previous["focus_z"])
            zoom = 60 * (row["depth"] - previous["depth"])
            result["peak_pan"] = max(result["peak_pan"], abs(pan))
            result["peak_depth_speed"] = max(result["peak_depth_speed"], abs(zoom))
            result["max_pan_step_change"] = max(result["max_pan_step_change"], abs(pan-last_pan))
            result["max_depth_speed_step_change"] = max(result["max_depth_speed_step_change"], abs(zoom-last_zoom))
            result["max_static_reference_shift_px"] = max(result["max_static_reference_shift_px"],
                                                          math.dist(row["reference_px"], previous["reference_px"]))
            last_pan, last_zoom = pan, zoom
        previous = row
    battle = [r for r in rows if r["card"] == "R3" and r["phase"] == "battle"]
    last_hit = next((r for r in rows if r["phase"] == "clear" and r["stage"] in ["edge_fight","moving_hit"]), None)
    if last_hit:
        result["last_enemy_kill"] = {k:last_hit[k] for k in ("tick","time","player","velocity","focus_z","depth")}
    if not battle:
        return result
    assert len(sight) == len(battle) and sight[0]["tick"] == battle[0]["tick"]
    first = battle[0]
    result["activation"] = {k:first[k] for k in ("tick","time","player","velocity","focus_z","depth","gates","enemy_px")}
    result["fixed_after_steps"] = next(r["tick"] - first["tick"] for r in battle if fixed(r))
    for measure in ("center", "model_box"):
        def visible(actor):
            points = [actor["center_px"]] if measure == "center" else actor["model_box_px"]
            return not actor["wall"] and all(inside(p) for p in points)
        result[measure+"_ready_after_steps"] = next(r["tick"] - first["tick"] for r in sight
                                                    if all(visible(actor) for actor in r["actors"].values()))
    first_shots = {}
    unseen = occluded = 0
    for row in sight:
        for shot_id, shooter, kind, born, _, pixel, clear_ray in row["shots"]:
            unseen += int(not inside(pixel))
            occluded += int(not clear_ray)
            if shooter not in first_shots:
                first_shots[shooter] = {"at":born, "tick":row["tick"], "seen_after_steps":row["tick"]-first["tick"],
                                        "first_id":shot_id, "first_kind":kind, "px":pixel,
                                        "in_view":inside(pixel), "clear_ray":clear_ray}
    result["first_shots"] = first_shots
    result["enemy_shot_step_observations"] = sum(len(row["shots"]) for row in sight)
    result["enemy_shot_offscreen_observations"] = unseen
    result["enemy_shot_occluded_observations"] = occluded
    return result


def main(raw, archive):
    archive.mkdir(parents=True, exist_ok=True)
    samples = load_cases(raw/"camera.jsonl")
    visibility = load_cases(raw/"visibility.jsonl")
    summary = {"cases":{name:describe(rows,visibility[name]) for name,rows in samples.items()}, "streams":{}}
    for name in ("camera.jsonl","visibility.jsonl"):
        data = (raw/name).read_bytes()
        (archive/(name+".gz")).write_bytes(gzip.compress(data,compresslevel=9,mtime=0))
        assert gzip.decompress((archive/(name+".gz")).read_bytes()) == data
        summary["streams"][name] = {"bytes":len(data),"lines":len(data.splitlines()),
                                    "sha256":hashlib.sha256(data).hexdigest()}
    for name in ("geometry.json","errors.json"):
        shutil.copyfile(raw/name,archive/name)
    results = summary["cases"]
    checks = {}
    for name,r in results.items():
        checks[name+"/viewport_player_pointer_and_limits"] = (r["outside_player"] == 0 and
            r["max_reprojection_px"] < 0.001 and r["peak_pan"] < 27.001 and r["peak_depth_speed"] < 4.501)
        if "/return/" in name:
            checks[name+"/prepare_return"] = [e[0] for e in r["cards"]] == ["R2","LINK-03","R3","LINK-03","R2"]
        else:
            checks[name+"/sealed_on_entry"] = r["activation"]["gates"]["R3_ENTRY"]
            checks[name+"/first_fire_visible"] = all(v["in_view"] and v["clear_ray"] for v in r["first_shots"].values())
    checks["ordinary_walk_locked"] = results["R2/out/walk"]["fixed_after_steps"] == 0
    checks["stationary_edge_clear_walk_locked"] = results["R2/edge/walk"]["fixed_after_steps"] == 0
    checks["moving_edge_clear_walk_locked"] = results["R2/edge/moving_walk"]["fixed_after_steps"] == 0
    checks["extreme_dash_all_centers_at_activation"] = results["R2/edge/dash"]["center_ready_after_steps"] == 0
    checks["no_fixture_errors"] = json.loads((raw/"errors.json").read_bytes()) == []
    for k,v in {"west":(-12.5,0),"east":(12.5,0),"north":(-56.5,2),"south":(-35.5,2),
                "outer_west":(-13.5,0),"outer_east":(13.5,0),"outer_north":(-57.5,2),"outer_south":(-34.5,2),
                "entry_door":(-35.5,2),"exit_door":(-56.5,2),"boundary":(-60.5,2),
                "exit_left":(-1.5,0),"exit_right":(1.5,0)}.items():
        geom = json.loads((raw/"geometry.json").read_bytes())
        checks["surface/"+k] = abs(geom[k]["sector"][v[1]] - v[0]) < 1e-4
    summary["checks"] = checks
    (archive/"summary.json").write_text(json.dumps(summary,ensure_ascii=False,indent=2)+"\n",encoding="utf8",newline="\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("raw",type=Path)
    parser.add_argument("archive",type=Path)
    args = parser.parse_args()
    main(args.raw,args.archive)
