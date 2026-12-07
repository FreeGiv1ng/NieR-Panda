"""Summarize the complete F5 camera samples and collision/repair checks."""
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
from camera_report import describe, load_cases


def summarize(camera, space, archive):
    archive.mkdir(parents=True, exist_ok=True)
    source = camera / "camera.jsonl"
    data = source.read_bytes()
    target = archive / "camera.jsonl.gz"
    target.write_bytes(gzip.compress(data, compresslevel=9, mtime=0))
    assert gzip.decompress(target.read_bytes()) == data
    checks = {}
    cases = {}
    for name, rows in load_cases(source).items():
        stats = describe(rows, [])
        cases[name] = stats
        family, direction, pattern = name.split("/")
        expected_focus = (-46 if family == "R3" else 0) if direction in ("return","battle") else (-67 if family == "R3" else -11)
        expected_depth = (21 if direction == "return" else 13) if family == "R3" else 17
        def fixed(row):
            return abs(row["focus_z"] - expected_focus) < 0.00004 and abs(row["depth"] - expected_depth) < 0.00004
        checks[name + "/field"] = (stats["outside_player"] == 0 and all(
            r["pointer_valid"] and abs(r["fov"] - 34.5) < 0.001 and abs(r["rotation"][0] + 68) < 0.001 for r in rows))
        checks[name + "/limits"] = stats["peak_pan"] < 27.001 and stats["peak_depth_speed"] < 4.501
        checks[name + "/projection"] = stats["max_reprojection_px"] < 0.001
        checks[name + "/settled"] = fixed(rows[-1])
        stats["final_stable_tick"] = 1 + max((r["tick"] for r in rows if not fixed(r)), default=0)
        stats["last_movement_input_tick"] = max((r["tick"] for r in rows if any(r["input"][0])), default=0)
        fired = [(r,e) for r in rows for e in r["shot_events"] if e[1] == "player"]
        stats["paid_white_shots"] = len(fired)
        stats["max_direction_error"] = max((math.dist(r["pre_shot_direction"],e[3]) for r,e in fired), default=0)
        if pattern == "aim" or direction == "battle":
            checks[name + "/shot_direction"] = bool(fired) and stats["max_direction_error"] < 0.000001
        if direction == "bay":
            checks[name + "/reached_bay"] = min(r["player"][0] for r in rows) <= -3.0
        if direction == "return":
            checks[name + "/return_room"] = [v[0] for v in stats["cards"]] == [family,"REST" if family == "R3" else "LINK-04",family]
        if direction == "battle":
            # A moving player crosses much of the room during both warnings and active births.
            checks[name + "/anchored"] = all(fixed(r) and r["phase"] == "battle" and r["gates"]["R4"] for r in rows)
            checks[name + "/actual_enemies"] = max(len(r["enemy_px"]) for r in rows) >= 4
    checks["traversal_fixture"] = json.loads((camera/"errors.json").read_bytes()) == []
    geometry = json.loads((space/"checks.json").read_bytes())
    shutil.copyfile(space/"checks.json", archive/"space.json")
    for directory, dest in [(camera,"camera.log"),(space,"space.log")]:
        shutil.copyfile(directory/"engine.log", archive/dest)
    checks["geometry_and_repair"] = bool(geometry["checks"]) and all(c["ok"] for c in geometry["checks"])
    report = {"cases":cases,"checks":checks,"steps":len(data.splitlines()),"bytes":len(data),
              "sha256":hashlib.sha256(data).hexdigest(),"engine":geometry["engine"]}
    (archive/"summary.json").write_text(json.dumps(report,indent=2)+"\n", encoding="utf8",newline="\n")
    failed = [key for key,value in checks.items() if not value]
    print(len(cases), "cases,", len(checks),"checks,",report["steps"],"samples, failures:",failed)
    return int(bool(failed))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("camera", "space", "archive"):
        parser.add_argument(name,type=Path)
    sys.exit(summarize(**vars(parser.parse_args())))
