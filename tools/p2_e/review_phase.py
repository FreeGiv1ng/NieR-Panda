"""Run the P2-E.6 regression on an isolated export of the accepted E.5 commit."""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import zipfile


ROOT = Path(__file__).resolve().parents[2]
FIXED = "861605169e832e5f0d4b4a63a4f570442d0046d7"
CATALOG = "docs/evidence/p2-e/composition/regression.json"
DIAGNOSTIC = Path("tools/p2_e/check_phase_controls.gd")
DANGERS = re.compile(r"(?:ERROR|WARNING):|leaked|still in use at exit", re.I)


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def script(label, path, mode="Vulkan", extra=()):
    args = ["--script", "res://" + path]
    if extra:
        args.extend(["--", *extra])
    return {"check": label, "mode": mode, "args": args}


def run(engine, output):
    work = Path(tempfile.mkdtemp(prefix="e6-", dir=ROOT / "build"))
    project = work / "project"
    diagnostics = project / DIAGNOSTIC
    checks = json.loads(git("show", FIXED + ":" + CATALOG))["checks"]
    archive = git("archive", "--format=zip", FIXED, "assets", "scenes", "main.tscn", "project.godot")
    with zipfile.ZipFile(io.BytesIO(archive)) as z:
        z.extractall(project)
        runtime = {n: hashlib.sha256(z.read(n)).hexdigest() for n in z.namelist() if not n.endswith("/")}
    diagnostics.parent.mkdir(parents=True)
    shutil.copyfile(ROOT / DIAGNOSTIC, diagnostics)
    uid = (ROOT / DIAGNOSTIC).with_suffix(".gd.uid")
    if uid.exists():
        shutil.copyfile(uid, diagnostics.with_suffix(".gd.uid"))
    env = os.environ.copy()
    for key in ["APPDATA", "LOCALAPPDATA", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"]:
        folder = work / key.lower()
        folder.mkdir()
        env[key] = str(folder)

    checks += [
        script("B-display-input", "scenes/visual_tests/p2_b/check_display.gd", "headless"),
        script("C-gallery-controls", "scenes/visual_tests/p2_c/check_gallery.gd"),
        script("C-shared-rounds", "scenes/visual_tests/p2_c/check_projectiles.gd", extra=["CHECK_OUT"]),
        script("D-cleaner-cleanup", "scenes/visual_tests/p2_d/check_cleaner.gd", "headless"),
        script("D-shared-effects", "scenes/visual_tests/p2_d/check_shared.gd"),
        script("D-display-controls", "scenes/visual_tests/p2_d/check_display.gd", extra=["CHECK_OUT/depth.json"]),
        script("E6-resource-graph-and-mixed-controls", DIAGNOSTIC.as_posix()),
    ]
    report = {"fixed_commit": FIXED, "config_sha256": runtime["project.godot"],
              "runtime_files": len(runtime), "suite_source": CATALOG,
              "engine": subprocess.check_output([engine, "--version"], text=True).strip(),
              "isolation": "Fresh git archive of assets, scenes, main.tscn, project.godot. Only the E.6 probe is added. Fresh .godot and per-run app data/cache/config. Per-check output directories.",
              "checks": []}
    print("Local raw logs:", work, flush=True)
    for item in checks:
        label, args = item["check"], item["args"]
        mode = "Vulkan" if "--quit-after" in args else item["mode"]
        folder = work / label
        folder.mkdir()
        command = [engine, "--path", str(project), "--log-file", str(folder / "engine.log")]
        command += ["--headless"] if mode == "headless" else [
            "--rendering-driver", "vulkan", "--resolution", "1920x1080", "--disable-vsync"]
        localized = [re.sub("REGRESSION_OUT|E5_EVIDENCE|CHECK_OUT", lambda _: str(folder), a)
                     .replace("\\", "/") for a in args]
        result = subprocess.run(command + localized, capture_output=True, env=env, timeout=600)
        log = (result.stdout + result.stderr).decode("utf-8", "replace")
        (folder / "console.txt").write_text(log, encoding="utf-8")
        messages = [line for line in log.splitlines() if DANGERS.search(line)]
        row = {"check": label, "mode": mode, "args": args, "exit": result.returncode, "messages": messages}
        if mode == "Vulkan":
            row["renderer_startup"] = next((line for line in log.splitlines() if "Forward+" in line and "Vulkan" in line), "")
        problems = []
        for file in sorted(folder.glob("*.json")):
            raw = file.read_bytes()
            data = json.loads(raw)
            measured = data.get("checks", data.get("assertions", data.get("state_checks")))
            details = {"sha256": hashlib.sha256(raw).hexdigest(),
                       "failures": data.get("failures", []) + data.get("errors", [])}
            if details["failures"]:
                problems.append(file.name + " reports failed checks")
            if isinstance(measured, int):
                details["checks"] = measured
            elif isinstance(measured, (dict, list)):
                details["checks"] = len(measured)
                entries = measured.values() if isinstance(measured, dict) else measured
                if any(v is False or (isinstance(v, dict) and v.get("passed") is False) for v in entries):
                    problems.append(file.name + " contains a failed assertion")
            if label.startswith("E5-check_"):
                fixed_file = "docs/evidence/p2-e/composition/" + file.name
                details["matches_fixed_json_content"] = data == json.loads(git("show", FIXED + ":" + fixed_file))
                if not details["matches_fixed_json_content"]:
                    problems.append(file.name + " differs from the fixed E.5 record")
            row.setdefault("reports", {})[file.name] = details
        if any(a.endswith(".json") for a in args) and not row.get("reports"):
            problems.append("expected JSON report was not written")
        for line in log.splitlines():
            if line.startswith("E6_RUNTIME "):
                row["resource_probe"] = json.loads(line.split(" ", 1)[1])
        if label == "E6-resource-graph-and-mixed-controls":
            probe = row.get("resource_probe", {})
            if (probe.get("resources_loaded", 0) < 1 or probe.get("dependency_edges", 0) < 1
                    or probe.get("failures") != [] or not probe.get("controls")
                    or not all(probe["controls"].values())):
                problems.append("incomplete or failed E.6 resource and control probe")
        report["checks"].append(row)
        print(label, mode, result.returncode, messages, problems, flush=True)
        if result.returncode or messages or problems or (mode == "Vulkan" and not row["renderer_startup"]):
            raise RuntimeError(f"{label}: see {folder}")

    report["altered_fixed_runtime_files"] = [
        name for name, digest in runtime.items()
        if hashlib.sha256((project / name).read_bytes()).hexdigest() != digest]
    if report["altered_fixed_runtime_files"]:
        raise RuntimeError("Fixed runtime changed: " + str(report["altered_fixed_runtime_files"]))
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, help="Godot 4.7.2 executable")
    parser.add_argument("--output", required=True, type=Path, help="Destination for portable JSON")
    options = parser.parse_args()
    (ROOT / "build").mkdir(exist_ok=True)
    run(options.godot, options.output)
