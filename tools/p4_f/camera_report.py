"""Verify and archive the R5-to-R6 physics-step camera and visibility observations."""
import argparse
import gzip
import hashlib
import json
import math
import shutil
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "p4_c"))
from camera_report import describe, inside, load_cases


def summarize(raw, archive):
    archive.mkdir(parents=True, exist_ok=True)
    result = {"streams": {}, "cases": {}, "checks": {}}
    for name in ("camera.jsonl", "visibility.jsonl"):
        data = (raw / name).read_bytes()
        packed = archive / (name + ".gz")
        packed.write_bytes(gzip.compress(data, mtime=0))
        assert gzip.decompress(packed.read_bytes()) == data
        result["streams"][name] = {"bytes": len(data), "steps": len(data.splitlines()),
                                   "sha256": hashlib.sha256(data).hexdigest()}
    visibility = load_cases(raw / "visibility.jsonl")
    for case, rows in load_cases(raw / "camera.jsonl").items():
        # describe() only derives the common projection and motion measures for R6.
        stats = describe(rows, [])
        checks = {}
        checks["field"] = stats["outside_player"] == 0 and all(
            r["pointer_valid"] and abs(r["fov"]-34.5)<.001 and abs(r["rotation"][0]+68)<.001 for r in rows)
        checks["motion"] = stats["peak_pan"] < 27.001 and stats["peak_depth_speed"] < 4.501
        checks["projection"] = stats["max_reprojection_px"] < .001
        fired = [(r,e) for r in rows for e in r["shot_events"] if e[1]=="player"]
        stats["paid_shots"] = len(fired)
        stats["max_direction_error"] = max((math.dist(r["pre_shot_direction"],e[3]) for r,e in fired),default=0)
        if case.endswith("/aim"):
            checks["fired"] = len(fired)>0 and stats["max_direction_error"] < .000001
        battle = [r for r in rows if r["phase"]=="battle" and r["card"]=="R6"]
        if battle:
            first = battle[0]
            stats["at_activation"] = {k:first[k] for k in ("tick","player","camera","focus_z","depth","gates")}
            is_fixed = lambda r: abs(r["focus_z"]+45)<.00004 and abs(r["depth"]-21)<.00004
            stats["fixed_after_steps"] = next((r["tick"]-first["tick"] for r in battle if is_fixed(r)),None)
            checks["sealed"] = first["gates"]["R6_ENTRY"]
            visible = visibility[case]
            assert [r["tick"] for r in visible] == [r["tick"] for r in battle]
            for key in ("center","box"):
                def seen(actor):
                    points = [actor[key]] if key=="center" else actor[key]
                    return actor["clear_ray"] and all(inside(p) for p in points)
                stats[key+"_visible_after_steps"] = next((r["tick"]-first["tick"] for r in visible
                    if all(seen(a) for a in r["actors"].values())),None)
                stats[key+"_outside_at_activation"] = [k for k,a in visible[0]["actors"].items() if not seen(a)]
            first_shots = {}
            for row in visible:
                for identity,source,kind,born,pixel,clear in row["shots"]:
                    first_shots.setdefault(source, {"id":identity,"kind":kind,"at":born,"tick":row["tick"],
                       "steps_after_activation":row["tick"]-first["tick"],"inside":inside(pixel),"clear_ray":clear})
            stats["first_shots"] = first_shots
            if first_shots:
                checks["first_fire_visible"] = all(s["inside"] and s["clear_ray"] for s in first_shots.values())
        if "/return/" in case:
            checks["prepare_roundtrip"] = [e[0] for e in stats["cards"]]==["R5","LINK-05","R6","LINK-05","R5"]
        result["checks"].update({case+"/"+k:v for k,v in checks.items()})
        result["cases"][case] = stats
    for name in ("camera-errors.json","space.json"):
        shutil.copyfile(raw/name,archive/name)
    result["checks"]["fixture"] = json.loads((raw/"camera-errors.json").read_bytes())==[]
    result["checks"]["geometry_capacity_handoff"] = all(c["ok"] for c in json.loads((raw/"space.json").read_bytes())["checks"])
    result["checks"]["ordinary_framing"] = result["cases"]["R5/out/walk"]["fixed_after_steps"]==0
    (archive/"summary.json").write_text(json.dumps(result,indent=2)+"\n",encoding="utf8")
    print("camera checks",len(result["checks"]),"failures",[k for k,v in result["checks"].items() if not v])
    return int(not all(result["checks"].values()))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("raw",type=Path)
    parser.add_argument("archive",type=Path)
    sys.exit(summarize(**vars(parser.parse_args())))
