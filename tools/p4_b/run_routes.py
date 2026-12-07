"""Execute real P4-B control routes in isolated profiles and keep the complete journal."""
import argparse
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def write(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf8")


def run(args, scratch, profile, dest, mode, rate):
    dest.mkdir(parents=True, exist_ok=False)
    env = dict(os.environ, APPDATA=str(scratch), LOCALAPPDATA=str(scratch))
    cmd = [args.godot, "--headless", "--fixed-fps", str(rate), "--path", str(args.project),
           "--log-file", str(scratch / "godot.log"), "--script", "res://tools/p4_b/route.gd",
           "--", dest.as_posix(), profile.as_posix(), mode]
    try:
        result = subprocess.run(cmd, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, timeout=120)
        raw, code = result.stdout, result.returncode
    except subprocess.TimeoutExpired as exc:
        raw, code = (exc.stdout or b"") + b"\nTIMEOUT\n", 124
    log = re.sub(r"\x1b\[[0-9;]*m", "", raw.decode("utf8", "replace").replace("\r\n", "\n"))
    for local in (scratch, ROOT, args.project, Path.home()):
        for form in (local.as_posix(), str(local)):
            log = re.sub(re.escape(form), "<local>", log, flags=re.I)
    (dest / "engine.log").write_text(log, encoding="utf8", newline="\n")
    trace = dest / "trace.jsonl"
    row = {"mode": mode, "rate": rate, "exit": code, "folder": dest.name,
           "errors": len(re.findall(r"^(?:SCRIPT ERROR|ERROR|WARNING):", log, re.M))}
    if trace.exists():
        payload = trace.read_bytes()
        row.update(rows=len(payload.splitlines()), size=len(payload), sha256=hashlib.sha256(payload).hexdigest())
        (dest / "trace.jsonl.gz").write_bytes(gzip.compress(payload, compresslevel=6, mtime=0))
        trace.unlink()
    if (dest / "results.json").exists():
        data = json.loads((dest / "results.json").read_bytes())
        row.update(checks=len(data["checks"]), failures=data["failures"],
                   steps=data["steps"], frames=data["display_frames"])
    print(row, flush=True)
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", type=Path, default=ROOT)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--only", choices=["main", "branches"])
    args = parser.parse_args()
    args.project = args.project.resolve()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    rows = []
    paired = None
    for mode, rates in [("main", [30,144]), ("branches", [60])]:
        if args.only and args.only != mode:
            continue
        for rate in rates:
            with tempfile.TemporaryDirectory(prefix="panda-b-") as tmp:
                scratch = Path(tmp)
                root = scratch / "slot"
                row = run(args, scratch, root, out / f"{mode}-{rate}", mode, rate)
                rows.append(row)
                if mode == "main" and row["exit"] == 0:
                    rows.append(run(args, scratch, root, out / f"readback-{rate}", "readback", rate))
            if row["exit"] or row["errors"] or row.get("failures"): break
        if mode == "main" and len(rows) == 4:
            paired = all(gzip.decompress((out / f"{case}-30" / "trace.jsonl.gz").read_bytes()) ==
                         gzip.decompress((out / f"{case}-144" / "trace.jsonl.gz").read_bytes())
                         for case in ("main", "readback"))
        if args.only or any(row["exit"] or row["errors"] for row in rows): break
    ok = all(row.get("checks") and not row["failures"] and not row["exit"] and not row["errors"] for row in rows)
    if args.only != "branches": ok = ok and paired is True
    write(out / "comparison.json", {"runs": rows, "dual_rate_bytes_identical": paired, "passed": ok})
    return int(not ok)


if __name__ == "__main__":
    raise SystemExit(main())
