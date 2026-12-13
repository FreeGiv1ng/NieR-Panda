"""Run headless regression cases with a fresh profile and slot per process."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import re
import subprocess
import time

CASES = """
p3_b/motion p3_c/geometry_test p3_c/combat_test p3_c/check_session_fire
p3_d/contacts p3_d/dash_input_edges p3_d/session_test p3_e/grid_checks
p3_f/schema_checks p3_f/reward_checks p4_a/actor_checks p4_a/deployment_checks
p4_a/r02_boundaries p4_c/network_checks p4_d_balance/combat p4_f_r01/waves
p4_f/r6_checks p4_g_r01/boss p5_wave2/recovery_check p5_final/guide_check
p5_wave2/route:reinfection p5_wave2/route:omit p5_wave2/route:all-retry
p6/retries:low p6/retries:soak p6/economy:omit
""".split()


def assertions(dest, log):
    for filename in ("results.json", "checks.json", "deployment-results.json"):
        if (dest / filename).exists():
            data = json.loads((dest / filename).read_bytes())
            return data if isinstance(data, list) else data.get("checks", data.get("assertions"))
    if "P3F_REWARDS " in log:
        return json.loads(log.split("P3F_REWARDS ")[1].splitlines()[0])["assertions"]
    return [json.loads(line) for line in log.splitlines() if line.startswith("{") and '"pass"' in line]


def run(engine, project, dest, name):
    script, _, option = name.partition(":")
    dest.mkdir(parents=True)
    args = [dest.as_posix()]
    if script in ("p3_c/check_session_fire", "p4_a/r02_boundaries", "p4_c/network_checks"):
        args[0] += "/results.json"
    if script.startswith(("p5_", "p6/")):
        args.extend([(dest / "slot").as_posix(), "readback"])
        if option:
            args.append(option)
        if option == "omit":
            args.append("skip-finale")
    cmd = [engine, "--headless", "--path", project, "--fixed-fps", "60",
           "--script", "res://tools/" + script + ".gd", "--", *args]
    start = time.monotonic()
    try:
        proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              env=dict(os.environ, APPDATA=str(dest), LOCALAPPDATA=str(dest)), timeout=300)
        code, data = proc.returncode, proc.stdout
    except subprocess.TimeoutExpired as exc:
        code, data = 124, exc.stdout or b""
    log = re.sub(r"\x1b\[[0-9;]*m", "", data.decode("utf8", "replace"))
    (dest / "run.log").write_text(log, "utf8")
    errors = len(re.findall(r"^(?:(?:SCRIPT )?ERROR|WARNING):", log, re.M))
    labels = []
    for row in assertions(dest, log):
        if isinstance(row, list):
            case, label, ok = row
        else:
            case = row.get("case", "")
            label = row.get("check", row.get("assertion", row.get("label", "")))
            ok = row.get("passed", row.get("ok", row.get("pass")))
        errors += int(ok is not True)
        labels.append([case, label, ok])
    errors += int(not labels)
    result = dict(test=name, exit=code, errors=errors, seconds=round(time.monotonic()-start, 3),
                  count=len(labels), checks=labels)
    print(name, code, errors, log.strip().splitlines()[-1][:112] if log.strip() else "", flush=True)
    return result


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("engine", type=Path)
    p.add_argument("project", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--workers", type=int, default=1, choices=(1, 2, 3))
    settings = p.parse_args()
    root = settings.out.resolve()
    root.mkdir(parents=True)

    def replay(test):
        folder = root / test.replace("/", "-").replace(":", "-")
        return run(settings.engine, settings.project.resolve(), folder, test)

    with ThreadPoolExecutor(settings.workers) as pool:
        results = list(pool.map(replay, reversed(CASES)))[::-1]
    (root / "results.json").write_text(json.dumps(results, indent=2) + "\n", "utf8")
    raise SystemExit(int(any(r["exit"] or r["errors"] for r in results)))
