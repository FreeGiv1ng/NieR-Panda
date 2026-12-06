"""Pack the local R1 handoff, or independently verify it with --verify PATH."""
import argparse
import hashlib
import io
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo


ROOT = Path(__file__).resolve().parents[2]
EVIDENCE = "docs/evidence/p2-f"
R1 = EVIDENCE + "/r1"
FIRST = "build/P2-F-first-look.zip"
FIRST_SHA = "7dbc7f525cc9e09b0237644800d2086cb939ae396bf1b6b57b0e6cbefce8a0ae"
ORIGINAL_MANIFEST = EVIDENCE + "/manifest.json"
MANIFEST = R1 + "/manifest.json"
TARGET = ROOT / "build/P2-F-R1.zip"
UPDATED = {
    "docs/DEV_LOG.md", "docs/ROADMAP.md", "docs/TEST_LOG.md",
    *(EVIDENCE + "/" + name for name in (
        "FIRST_LOOK.md", "PERFORMANCE.md", "RVT.md", "events/REVIEW.md", "input/FIRST_LOOK.md",
    )),
}
D_ARCHIVE = "docs/evidence/p2-d/ARCHIVE.md"
SCRIPTS = {
    "tools/p2_f/" + name for name in (
        "run_target.py", "r1_measure.gd", "r1_background.ps1",
        "r1_run.py", "r1_report.py", "r1_package.py",
    )
}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def verify_members(archive, expected, manifest_name):
    names = archive.namelist()
    require(len(names) == len(set(names)), "Duplicate ZIP entries")
    require(set(names) == set(expected) | {manifest_name}, "ZIP membership differs from manifest")
    require(manifest_name not in expected, "Self-referencing manifest")
    for name, sha in expected.items():
        require(digest(archive.read(name)) == sha, f"ZIP content hash mismatch: {name}")


def first_look(data):
    require(digest(data) == FIRST_SHA, "First-look ZIP SHA-256 mismatch")
    with ZipFile(io.BytesIO(data)) as z:
        require(len(z.namelist()) == 247, "Expected 247 first-look members")
        manifest = z.read(ORIGINAL_MANIFEST)
        original = json.loads(manifest)["files_sha256"]
        verify_members(z, original, ORIGINAL_MANIFEST)
        original[ORIGINAL_MANIFEST] = digest(manifest)
    return original


def check_historical_edits(original, current):
    changes = {}
    for name, old_sha in original.items():
        new_sha = current(name)
        if new_sha != old_sha:
            changes[name] = {"first_look": old_sha, "r1": new_sha}
    require(set(changes) == UPDATED,
            f"Unexpected first-look differences: {sorted(set(changes) ^ UPDATED)}")
    return changes


def verify(path):
    with ZipFile(path) as z:
        manifest = json.loads(z.read(MANIFEST))
        entries = manifest["files_sha256"]
        verify_members(z, entries, MANIFEST)
        original = first_look(z.read(FIRST))
        require(manifest["first_look_members"] == len(original), "First-look count mismatch")
        require(set(original) & set(entries) == UPDATED | {"tools/p2_f/run_target.py"},
                "Unexpected duplicate or missing first-look overlay")
        require(SCRIPTS | {D_ARCHIVE, R1 + "/REPORT.md", R1 + "/summary.json", R1 + "/RESULTS.md"} <= entries.keys(),
                "R1 package lacks a required report, archive or script")
        differences = check_historical_edits(original, lambda n: entries.get(n, original[n]))
        require(manifest["first_look_document_updates"] == differences, "Document history mismatch")
    return len(entries) + 1


def build():
    original = first_look((ROOT / FIRST).read_bytes())
    changes = check_historical_edits(original, lambda n: digest((ROOT / n).read_bytes()))
    files = SCRIPTS | UPDATED | {FIRST, D_ARCHIVE}
    for p in (ROOT / R1).rglob("*"):
        if p.is_file() and p != ROOT / MANIFEST:
            files.add(p.relative_to(ROOT).as_posix())
    for p in (ROOT / "tools/p2_f").glob("r1_*"):
        if p.is_file() and p.suffix in {".gd", ".uid", ".ps1", ".py"}:
            files.add(p.relative_to(ROOT).as_posix())
    run = json.loads((ROOT / R1 / "run.json").read_bytes())
    results = json.loads((ROOT / R1 / "summary.json").read_bytes())
    require(len(set(run["completed"])) == 18 and len(results["trials"]) == 18,
            "Expected 18 completed and analyzed R1 trials")
    require(not run["altered_files"], "Runtime files changed during the R1 run")
    for trial in results["trials"]:
        csv = ROOT / R1 / "raw" / trial["source_csv"]
        require(digest(csv.read_bytes()) == trial["csv_sha256"] and
                digest(csv.with_suffix(".json").read_bytes()) == trial["metadata_sha256"],
                f"Result differs from its raw source: {csv.name}")
    entries = {n: digest((ROOT / n).read_bytes()) for n in sorted(files)}
    for field, script in (("probe_sha256", "r1_measure.gd"), ("runner_sha256", "r1_run.py"),
                          ("background_script_sha256", "r1_background.ps1")):
        require(entries["tools/p2_f/" + script] == run[field], f"Acquisition script changed: {script}")
    manifest = {
        "scope": "Local P2-F-R1 evidence, scripts, document updates and the intact first-look ZIP",
        "first_look_members": len(original),
        "first_look_document_updates": changes,
        "files_sha256": entries,
    }
    encoded = (json.dumps(manifest, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")
    with TemporaryDirectory(dir=TARGET.parent) as temp:
        draft = Path(temp) / TARGET.name
        with ZipFile(draft, "w") as z:
            for name in sorted(files | {MANIFEST}):
                payload = encoded if name == MANIFEST else (ROOT / name).read_bytes()
                compression = ZIP_STORED if name == FIRST else ZIP_DEFLATED
                z.writestr(ZipInfo(name), payload, compress_type=compression)
        count = verify(draft)
        local_manifest = Path(temp) / "manifest.json"
        local_manifest.write_bytes(encoded)
        local_manifest.replace(ROOT / MANIFEST)
        draft.replace(TARGET)
    return count


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify", type=Path, metavar="ZIP", help="verify an existing ZIP without changing files")
    options = parser.parse_args()
    count = verify(options.verify) if options.verify else build()
    path = options.verify or TARGET
    print(f"{path}: {count} members, SHA-256 {digest(path.read_bytes())}")
