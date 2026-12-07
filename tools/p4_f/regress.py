"""Execute historical fixtures verbatim and compare their full outputs to fixed evidence."""
import argparse
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from tools.p4_c.prepare import write
from tools.p4_e.regress import journal_diff

EVIDENCE = ROOT / "docs/evidence"


def compare(actual, reference, out):
    data = actual.read_bytes()
    if not reference.exists():
        reference = Path(str(reference) + ".gz")
    previous = gzip.decompress(reference.read_bytes()) if reference.suffix == ".gz" else reference.read_bytes()
    report = dict(file=actual.name, baseline=reference.relative_to(ROOT).as_posix(), bytes=len(data),
                  sha256=hashlib.sha256(data).hexdigest(), exact=data == previous)
    if data != previous:
        if actual.name == "trace.jsonl":
            write(out / "fields.json", journal_diff(previous, data))
        if len(data) > 150000 or actual.suffix == ".jsonl":
            (out / (actual.name + ".gz")).write_bytes(gzip.compress(data, mtime=0))
        else:
            (out / actual.name).write_bytes(data)
    return report


def run(args, label, script, rate, ref, style, mode=None):
    out = args.out / label
    out.mkdir()
    with tempfile.TemporaryDirectory() as tmp:
        profile = Path(tmp)
        payload = profile / "data"
        payload.mkdir()
        arg = payload / "checks.json" if style == "file" else payload
        command = [args.godot, "--headless", "--fixed-fps", str(rate), "--path", str(args.project),
                   "--log-file", str(profile / "private.log"), "--script", "res://tools/" + script + ".gd",
                   "--", arg.as_posix()]
        if mode:
            command += [(profile / "slot").as_posix(), mode]
        proc = subprocess.run(command, capture_output=True, timeout=240,
                              env=dict(os.environ, APPDATA=tmp, LOCALAPPDATA=tmp))
        log = (proc.stdout + proc.stderr).decode("utf8", "replace").replace("\r\n", "\n")
        for path in (profile, ROOT, Path.home()):
            for spelling in (str(path), path.as_posix()):
                log = re.sub(re.escape(spelling), "<local>", log, flags=re.I)
        (out / "engine.log").write_text(re.sub(r"\x1b\[[0-9;]*m", "", log), "utf8", newline="\n")
        row = dict(suite=label, script=script, rate=rate, exit=proc.returncode, files=[])
        for actual in sorted(payload.glob("*")):
            if not actual.is_file() or actual.suffix not in (".json", ".jsonl"):
                continue
            row["files"].append(compare(actual, EVIDENCE / ref / actual.name, out))
            if actual.suffix == ".json":
                result = json.loads(actual.read_bytes())
                if "checks" in result:
                    failures = result.get("failed", result.get("failures", []))
                    row.update(checks=len(result["checks"]), failures=failures)
        return row


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", required=True)
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--out", type=Path, required=True)
    args = p.parse_args()
    args.project = args.project.resolve()
    args.out.mkdir(parents=True, exist_ok=False)
    jobs = []
    for name, script, style in [("actors", "actor_checks", "folder"), ("deployment", "deployment_checks", "folder"),
                                ("boundaries", "boundaries", "file"), ("r01", "r01_boundaries", "file"), ("r02", "r02_boundaries", "file")]:
        jobs.append((name, "p4_a/" + script, 60, "p4-c/regression/" + name, style))
    jobs.append(("r4-contacts", "p4_d_balance/combat", 60, "p4-d-balance/combat", "folder"))
    for rate in [30, 144]:
        jobs += [(f"guard-{rate}", "p4_e/guard_checks", rate, f"p4-e/guard/{rate}", "folder"),
                 (f"resource-{rate}", "p3_e/mission_trials", rate, f"p3-e/trials/public-final/dual-rate/{rate}", "folder")]
    jobs += [("old-R5", "p4_e/route", 30, "p4-e/routes/eight_kill-30", "route", "eight_kill"),
             ("old-LINK05", "p4_f/old_boundary", 30, "p4-e/routes/eight_kill-30", "route", "eight_kill")]
    rows = []
    for job in jobs:
        row = run(args, *job)
        rows.append(row)
        write(args.out / "checks.json", rows)
        print(row["suite"], row["exit"], row.get("checks"), ascii(row.get("failures")), flush=True)
    assert all(row["exit"] == 0 and row["checks"] for row in rows[:-2])
    assert all(row["exit"] == 1 and row["failures"] for row in rows[-2:])


if __name__ == "__main__":
    main()
