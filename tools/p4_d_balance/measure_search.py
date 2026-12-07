"""Count real DEC-119 search calls in a disposable runtime and compare its full journal."""
import argparse
from collections import Counter
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("project", "out", "reference", "godot", "script", "route"):
        parser.add_argument("--" + key, required=True)
    parser.add_argument("--rooms", nargs="+", choices=("R4", "R5", "R6"), default=["R4", "R5"])
    args = parser.parse_args()
    dest = Path(args.out).resolve()
    dest.mkdir(parents=True, exist_ok=False)
    with tempfile.TemporaryDirectory(dir=Path(args.project).resolve().parent) as tmp:
        work = Path(tmp)
        project = work / "project"
        shutil.copytree(args.project, project)
        combat = project / "scripts/combat/combat_world.gd"
        original = combat.read_bytes()
        source = original.decode("utf8")
        probes = {
            "var spent := _project_hits(group, hp_after)": ('emitters', 'group.size()'),
            "var contacts := group.duplicate()": ('projection', 'bodies.size()'),
            "var connected := {body:true}": ('component', 'graph.size()'),
            "var pool: Array = pending.pop_back()": ('pool', 'pending.size()'),
            "if cache.has(sources):": ('subset', 'sources.size()'),
        }
        for needle, (event, size) in probes.items():
            matches = list(re.finditer(r"^(\t+)" + re.escape(needle) + "$", source, re.M))
            assert len(matches) == 1, needle
            match = matches[0]
            indent = match[1]
            probe = f'{indent}if mission.room in {json.dumps(args.rooms)}:\n{indent}\tprint("SEARCH ", mission.room, " {event} ", {size})\n'
            source = source[:match.start()] + probe + source[match.start():]
        combat.write_text(source, encoding="utf8", newline="\n")
        profile = work / "profile"
        profile.mkdir()
        cmd = [args.godot, "--headless", "--fixed-fps", "30", "--path", str(project),
               "--log-file", str(profile / "engine.log"), "--script", args.script,
               "--", work.as_posix(), (profile / "slot").as_posix(), args.route]
        proc = subprocess.run(cmd, env=dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile)),
                              capture_output=True, timeout=240)
        log = (proc.stdout + proc.stderr).decode("utf8", "replace")
        rows = [line.split()[1:] for line in log.splitlines() if line.startswith("SEARCH ")]
        counts = Counter((card, event) for card, event, size in rows)
        journal = (work / "trace.jsonl").read_bytes()
        reference = gzip.decompress(Path(args.reference).read_bytes())
        report = {"route": args.route, "script": args.script,
                  "source_sha256": hashlib.sha256(original).hexdigest(),
                  "instrumented_sha256": hashlib.sha256(combat.read_bytes()).hexdigest(),
                  "exit": proc.returncode, "failures": json.loads((work / "results.json").read_bytes())["failures"],
                  "logic_journal_sha256": hashlib.sha256(journal).hexdigest(),
                  "matches_reference_bytes": journal == reference, "rooms": {}}
        for card in sorted({card for card, _, _ in rows}):
            report["rooms"][card] = {event: counts[card, event] for event, size in probes.values()}
            report["rooms"][card]["max_dispatch_group"] = max(int(size) for room, event, size in rows
                                                               if room == card and event == "emitters")
        (dest / "calls.tsv.gz").write_bytes(gzip.compress(("room\tobservation\tsize\n" + "".join(
            "\t".join(row) + "\n" for row in rows)).encode(),mtime=0))
        (dest / "summary.json").write_text(json.dumps(report, indent=2) + "\n",encoding="utf8",newline="\n")
        print(report)
        return int(proc.returncode != 0 or bool(report["failures"]) or not report["matches_reference_bytes"] or not rows)

if __name__ == "__main__":
    raise SystemExit(main())
