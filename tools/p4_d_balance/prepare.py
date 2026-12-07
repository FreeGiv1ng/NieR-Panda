"""Build an isolated seven-enemy runtime from the reviewed P4-D input manifest."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from tools.p4_c.prepare import ROOT, digest, git, write

BASE = "f2ddd75f25cf3045cae65dad0ff876d468e49c1a"


def prepare(out):
    previous = json.loads(git("show", BASE + ":docs/evidence/p4-d/inputs.json"))
    overrides = ["scripts/levels/p4_b_cards.gd", "tools/p4_d/route.gd", "tools/p4_d/run_routes.py"]
    overrides += [p.relative_to(ROOT).as_posix() for p in (ROOT/"tools/p4_d_balance").glob("*") if p.is_file()]
    names = sorted({r["path"] for r in previous["sources"]} | set(overrides))
    stream = io.BytesIO(git("cat-file", "--batch", data="".join(BASE + ":" + n + "\n" for n in names).encode()))
    sources = []
    for n in names:
        header = stream.readline().split()
        content = None
        if header[-1] != b"missing":
            content = stream.read(int(header[-1]))
            assert stream.read(1) == b"\n"
        if n in overrides:
            content = (ROOT/n).read_bytes().replace(b"\r\n", b"\n")
        target = out/n
        target.parent.mkdir(parents=True,exist_ok=True)
        target.write_bytes(content)
        blob = hashlib.sha1(b"blob " + str(len(content)).encode() + b"\0" + content).hexdigest()
        sources.append(dict(path=n,git_blob=blob,sha256=digest(content),copy_sha256=digest(target.read_bytes())))
    assert all(r["copy_sha256"] == r["sha256"] for r in sources)
    assert {r["path"]:r["git_blob"] for r in sources if r["path"].startswith("assets/")} == previous["frozen"]
    write(out.parent/"inputs.json",dict(parent=BASE,p2=previous["p2"],frozen=previous["frozen"],sources=sources))


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project",type=Path)
    prepare(parser.parse_args().project.resolve())
