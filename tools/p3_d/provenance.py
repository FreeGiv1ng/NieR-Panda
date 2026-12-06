"""Compare published run manifests with Git's staged blobs, including Windows line endings."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import subprocess


ROOT = Path(__file__).resolve().parents[2]
EVIDENCE = ROOT / "docs/evidence/p3-d"


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def index_blobs(paths):
    names = sorted(paths)
    refs = "".join(":" + name + "\n" for name in names).encode()
    stream = io.BytesIO(subprocess.check_output(["git","cat-file","--batch"], input=refs, cwd=ROOT))
    found = {}
    for name in names:
        fields = stream.readline().split()
        if len(fields) != 3 or fields[1] != b"blob":
            raise ValueError("Missing staged source: " + name)
        found[name] = stream.read(int(fields[2]))
        assert stream.read(1) == b"\n"
    return found


def compare(manifest, endings):
    blobs = index_blobs(manifest)
    exact = 0
    newline = []
    other = []
    for name, recorded in manifest.items():
        indexed = blobs[name]
        if digest(indexed) == recorded:
            exact += 1
        else:
            canonical = indexed.replace(b"\r\n",b"\n")
            # Some older Windows files mix CRLF and LF. Capture which
            # newlines carry CR so later LF-only clones can repeat the proof.
            if name not in endings:
                captured = (ROOT/name).read_bytes()
                if digest(captured) == recorded and captured.replace(b"\r\n",b"\n") == canonical:
                    lines = captured.split(b"\n")[:-1]
                    runs = []
                    for i,line in enumerate(lines):
                        if line.endswith(b"\r"):
                            if runs and runs[-1][0]+runs[-1][1] == i:
                                runs[-1][1] += 1
                            else:
                                runs.append([i,1])
                    endings[name] = runs
            pieces = canonical.split(b"\n")
            for start,count in endings.get(name,[]):
                for i in range(start,start+count):
                    pieces[i] += b"\r"
            if digest(b"\n".join(pieces)) == recorded:
                newline.append(name)
            else:
                other.append(name)
    return {"files":len(manifest),"identical":exact,"crlf_only":newline,"different":other}


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--native", required=True)
    parser.add_argument("--bench", required=True)
    args = parser.parse_args()
    map_path = EVIDENCE/"windows-line-endings.json"
    endings = json.loads(map_path.read_bytes()) if map_path.exists() else {}
    manifests = {}
    runs = ("native/"+args.native, "bench/"+args.bench)
    for name in ("final/sources.json","regression/source-sha256.json",*(f"{r}/sources.json" for r in runs)):
        raw = (EVIDENCE/name).read_bytes()
        manifests[name] = {**compare(json.loads(raw),endings), "manifest_sha256":digest(raw)}
    for name in runs:
        report = json.loads((EVIDENCE/name/"run.json").read_bytes())
        manifests[name+"/host_sources"] = compare(report["host_sources"],endings)
    traces = {name:digest((EVIDENCE/name).read_bytes()) for name in (
        "final/30/trace.jsonl","final/144/trace.jsonl","final/dash-30/curves.jsonl","final/dash-144/curves.jsonl",
        "regression/combat-30/trace.jsonl","regression/combat-144/trace.jsonl",
        "regression/motion/30/trace.csv","regression/motion/144/trace.csv")}
    assert list(traces.values())[::2] == list(traces.values())[1::2]
    assets = subprocess.check_output(["git","ls-files","--","assets"],cwd=ROOT).splitlines()
    subprocess.run(["git","diff","--cached","--exit-code","--quiet",
                    "179aabf07e2377d2dc8e31219a9c37fba470a415","--","assets"],cwd=ROOT,check=True)
    result = {"p2_unchanged_assets":len(assets),"manifests":manifests,"trace_sha256":traces}
    map_path.write_text(json.dumps(endings,indent=2,sort_keys=True)+"\n",encoding="utf8",newline="\n")
    (EVIDENCE/"provenance.json").write_text(json.dumps(result,indent=2)+"\n",encoding="utf8",newline="\n")
    return int(any(v["different"] for v in manifests.values()))


if __name__ == "__main__":
    raise SystemExit(run())
