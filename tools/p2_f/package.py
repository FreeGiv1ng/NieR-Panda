"""Pack the first-look evidence and exact local fixtures; verify archive bytes and local links."""
import hashlib
import json
from pathlib import Path
import re
import zipfile

ROOT = Path(__file__).resolve().parents[2]
EVIDENCE = ROOT/"docs/evidence/p2-f"
FOLDERS = [EVIDENCE, ROOT/"scenes/visual_tests/p2_f", ROOT/"tools/p2_f"]
BASE = "b6dd82c5567a3b735a500474c667ea1585a0b0dc"

def sha(data):
    return hashlib.sha256(data).hexdigest()

def main():
    manifest = EVIDENCE/"manifest.json"
    files = sorted(p for folder in FOLDERS for p in folder.rglob("*") if p.is_file()
        and "__pycache__" not in p.parts and p != manifest)
    for p in files:
        assert p.suffix in ("",".md",".ps1",".py",".gd",".tscn",".uid",".import",".wav",".json",".csv",".png",".mp4",".svg"), p
        if p.suffix == ".md":
            for ref in re.findall(r"\]\(([^)]+)\)",p.read_text(encoding="utf8")):
                if ref.startswith(("https://","#")):
                    continue
                assert (p.parent/ref.split("#")[0]).exists(), (p,ref)
    files.extend(ROOT/name for name in ("docs/ROADMAP.md","docs/DEV_LOG.md","docs/TEST_LOG.md"))
    entries = {p.relative_to(ROOT).as_posix():sha(p.read_bytes()) for p in files}
    manifest.write_text(json.dumps({"fixed_base":BASE,
        "scope":"Local F.1-F.5 fixture, verification tools and evidence. Hashes exclude this manifest.",
        "files_sha256":entries},ensure_ascii=False,indent=2)+"\n", encoding="utf8")
    target = ROOT/"build/P2-F-first-look.zip"
    with zipfile.ZipFile(target,"w",zipfile.ZIP_DEFLATED,compresslevel=6) as archive:
        for p in files+[manifest]:
            archive.write(p,p.relative_to(ROOT).as_posix())
    with zipfile.ZipFile(target) as archive:
        assert archive.testzip() is None
        assert set(archive.namelist()) == set(entries)|{manifest.relative_to(ROOT).as_posix()}
        for n,h in entries.items():
            assert sha(archive.read(n))==h, n
    print("files",len(files)+1,"bytes",target.stat().st_size,"sha256",sha(target.read_bytes()))

if __name__ == "__main__":
    main()

