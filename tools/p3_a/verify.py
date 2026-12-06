"""Verify the public Git index in a disposable copy, including the affected P2 viewers."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[2]
P2 = "179aabf07e2377d2dc8e31219a9c37fba470a415"
ISSUE = re.compile(r"(?:ERROR|WARNING):|leaked|still in use at exit", re.I)
SOURCES = ["main.tscn", "project.godot", "scenes", "assets", "scripts", "data", "tools"]
VIEWERS = {
    "B-room", "B-display-input", "C-gallery-controls", "C-wall", "D-display-controls",
    "E1-rooms", "E2-stage", "E3-stage", "E4-check_stage", "E5-check_layout",
    "E5-check_view", "E6-resource-graph-and-mixed-controls",
}


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")


def source_inventory(project):
    names = git("ls-files", "-z", "--", *SOURCES).decode().split("\0")
    return {name: hashlib.sha256((project / name).read_bytes()).hexdigest()
            for name in names if name}


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--out", required=True, type=Path, help="New directory for portable results")
    parser.add_argument("--combat", action="store_true", help="Include P3-C session, contact and dual-rate fixtures")
    options = parser.parse_args()
    out = options.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    with tempfile.TemporaryDirectory(prefix="panda-p3a-") as temporary:
        work = Path(temporary)
        project = work / "project"
        project.mkdir()
        git("checkout-index", "--all", "--prefix=" + project.as_posix() + "/")
        env = os.environ.copy()
        for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
            directory = work / key.lower()
            directory.mkdir()
            env[key] = str(directory)
        inventory = source_inventory(project)
        write_json(out / "source-sha256.json", inventory)
        result = {
            "p2_base": P2,
            "source": "Public Git index, fresh full checkout-index and user directories",
            "version": subprocess.check_output([options.godot, "--version"], text=True).strip(),
            "asset_changes_from_p2": git("diff", "--cached", "--name-status", P2, "--", "assets").decode().splitlines(),
            "runs": [],
        }
        if result["asset_changes_from_p2"]:
            raise ValueError("Review P2 asset changes before running this suite")
        checks = [("clean-import", "headless", ["--import"]),
                  ("world", "headless", ["--script", "res://tools/p3_a/check_world.gd", "--", "OUT/world.json"])]
        for fps in [30, 144]:
            checks.append((f"logic-{fps}", "headless",
                           ["--fixed-fps", str(fps), "--script", "res://tools/p3_a/check_session.gd"]))
        checks.append(("room-review", "headless", ["--script", "res://tools/p3_b/check_review.gd"]))
        combat_outputs = {}
        if options.combat:
            combat_outputs = {
                "fire": ("results.json",),
                "geometry": ("results.json", "frames.csv", "review.html"),
                "combat-30": ("results.json", "trace.jsonl"),
                "combat-144": ("results.json", "trace.jsonl"),
            }
            for label, script, fps, destination in [
                    ("fire", "check_session_fire", 60, "OUT/results.json"),
                    ("geometry", "geometry_test", 60, "OUT"),
                    ("combat-30", "combat_test", 30, "OUT"),
                    ("combat-144", "combat_test", 144, "OUT")]:
                checks.append((label, "headless", ["--fixed-fps", str(fps), "--script",
                               f"res://tools/p3_c/{script}.gd", "--", destination]))
        checks.append(("formal-entry", "Vulkan", ["--quit-after", "45"]))
        checks.append(("viewport", "Vulkan", ["--script", "res://tools/p3_a/check_viewport.gd",
                                              "--", "OUT/viewport.json"]))
        catalog = json.loads((project / "docs/evidence/p2-f/regression.json").read_bytes())
        if not VIEWERS.issubset({row["check"] for row in catalog["checks"]}):
            raise ValueError("Missing P2 regression in catalog")
        for row in catalog["checks"]:
            if row["check"] in VIEWERS:
                checks.append((row["check"], row["mode"], row["args"]))
        for scene in ["inspection", "concurrency"]:
            checks.append(("F-" + scene, "Vulkan",
                           ["--quit-after", "45", "res://scenes/visual_tests/p2_f/" + scene + ".tscn"]))

        for label, mode, args in checks:
            raw = work / label
            raw.mkdir()
            command = [options.godot, "--path", str(project), "--log-file", str(raw / "engine.log")]
            command += (["--headless"] if mode == "headless" else
                        ["--rendering-driver", "vulkan", "--resolution", "1920x1080", "--disable-vsync"])
            params = [re.sub(r"REGRESSION_OUT|E5_EVIDENCE|CHECK_OUT|^OUT", raw.as_posix(), arg).replace("\\", "/")
                      for arg in args]
            process = subprocess.run(command + params, env=env, stdout=subprocess.PIPE,
                                     stderr=subprocess.STDOUT, timeout=150)
            log = process.stdout.decode("utf-8", "replace")
            for path in (work, Path.home(), ROOT):
                for spelling in (str(path), path.as_posix()):
                    log = re.sub(re.escape(spelling), "<local>", log, flags=re.I)
            log = re.sub(r"\x1b\[[0-9;]*m", "", log)
            (out / (label + ".log")).write_text(log, encoding="utf-8", newline="\n")
            issues = [line for line in log.splitlines() if ISSUE.search(line)]
            row = {"check": label, "mode": mode, "args": args, "exit": process.returncode, "issues": issues}
            if mode == "Vulkan" and "Forward+ - Using Device" not in log:
                issues.append("Vulkan Forward+ device line missing")
            for file in sorted(raw.glob("*.json")):
                data = json.loads(file.read_bytes())
                if data.get("failures") or data.get("errors"):
                    issues.append("Failed assertions in " + file.name)
                if label.startswith("E5-"):
                    fixed = project / "docs/evidence/p2-e/composition" / file.name
                    row["matches_p2_report"] = json.loads(fixed.read_bytes()) == data
                    if not row["matches_p2_report"]:
                        issues.append("E5 report differs from accepted scene")
                if label in ("world", "viewport"):
                    write_json(out / file.name, data)
                row.setdefault("json_reports", []).append(file.name)
            if any(arg.endswith(".json") for arg in args) and not row.get("json_reports"):
                issues.append("Missing requested JSON")
            if label in combat_outputs:
                target = out / label
                target.mkdir()
                for name in combat_outputs[label]:
                    if (raw / name).is_file():
                        shutil.copyfile(raw / name, target / name)
                    else:
                        issues.append("Missing output " + name)
            if label.startswith("logic-"):
                payload = next((s.removeprefix("P3A_SESSION ") for s in log.splitlines()
                                if s.startswith("P3A_SESSION ")), "")
                if payload:
                    write_json(out / (label + ".json"), json.loads(payload))
                else:
                    issues.append("No session result")
            result["runs"].append(row)
            write_json(out / "checks.json", result)
            print(label, process.returncode, issues, flush=True)
            if process.returncode or issues:
                return 1
            if label == "clean-import":
                replay = subprocess.run([sys.executable, str(project / "tools/p3_b/motion.py"),
                                         "--godot", options.godot, "--project", str(project),
                                         "--out", str(out / "motion")], cwd=project, env=env,
                                        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=300)
                summary = out / "motion" / "comparison.json"
                row["motion_replay_exit"] = replay.returncode
                row["motion_replay_passed"] = (summary.is_file()
                                               and json.loads(summary.read_bytes())["passed"])
                write_json(out / "checks.json", result)
                if replay.returncode or not row["motion_replay_passed"]:
                    print(replay.stdout.decode("utf-8", "replace"), flush=True)
                    return 1
        slow, fast = [json.loads((out / f"logic-{fps}.json").read_bytes()) for fps in (30, 144)]
        result["trace_equal"] = slow["trace"] == fast["trace"]
        result["distinct_display_frame_counts"] = slow["display_frames"] != fast["display_frames"]
        if options.combat:
            traces = [(out / f"combat-{fps}" / "trace.jsonl").read_bytes() for fps in (30, 144)]
            combat_runs = [json.loads((out / f"combat-{fps}" / "results.json").read_bytes()) for fps in (30, 144)]
            result["combat_trace_sha256"] = [hashlib.sha256(t).hexdigest() for t in traces]
            result["combat_dual_rate"] = bool(traces[0]) and traces[0] == traces[1] and (
                combat_runs[0]["display_frames"] != combat_runs[1]["display_frames"])
        after = source_inventory(project)
        result["changed_source_after_checks"] = [key for key in inventory if inventory[key] != after[key]]
        write_json(out / "checks.json", result)
        return int(not (result["trace_equal"] and result["distinct_display_frame_counts"])
                   or not result.get("combat_dual_rate", True) or bool(result["changed_source_after_checks"]))


if __name__ == "__main__":
    raise SystemExit(run())
