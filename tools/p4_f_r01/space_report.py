"""Archive both complete branch streams and compare every field of the fixed R6 samples."""
import argparse
from collections import Counter
import gzip
import hashlib
import json
from pathlib import Path
import shutil


def rows(data):
    return [json.loads(line) for line in data.splitlines()]


def differences(old, current, field=""):
    if isinstance(old, dict) and isinstance(current, dict):
        for key in old.keys() | current.keys():
            path = field + "." + key if field else key
            if key not in old or key not in current:
                yield path
            else:
                yield from differences(old[key], current[key], path)
    elif old != current:
        yield field


def archive(raw, baseline, output):
    output.mkdir(parents=True, exist_ok=True)
    summary = {"branch": {}, "r6": {}}
    original = None
    for rate in (30, 144):
        source = raw / f"branch-{rate}"
        data = (source / "side.jsonl").read_bytes()
        zipped = output / f"side-{rate}.jsonl.gz"
        zipped.write_bytes(gzip.compress(data, mtime=0))
        assert gzip.decompress(zipped.read_bytes()) == data
        result = (source / "space.json").read_bytes()
        assert not json.loads(result)["failures"]
        if original is None:
            original = (data, result)
        else:
            assert original == (data, result)
        for name in ("space.json", "engine.log"):
            shutil.copyfile(source / name, output / f"{rate}-{name}")
        summary["branch"][rate] = dict(steps=len(data.splitlines()), bytes=len(data),
            sha256=hashlib.sha256(data).hexdigest(), checks=len(json.loads(result)["checks"]))
    for name in ("camera", "visibility"):
        old = gzip.decompress((baseline / (name + ".jsonl.gz")).read_bytes())
        current = (raw / "camera-120" / (name + ".jsonl")).read_bytes()
        changed = Counter()
        for left, right in zip(rows(old), rows(current), strict=True):
            changed.update(differences(left, right))
        summary["r6"][name] = {"rows": len(rows(current)), "same_bytes": old == current,
            "differing_fields": dict(sorted(changed.items()))}
        if name == "camera":
            assert set(changed) == {"gates.R5_SIDE", "gates.R5-S_ENTRY"}
        else:
            assert current == old
    (output / "comparison.json").write_text(json.dumps(summary,indent=2)+"\n",encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for argument in ("raw","baseline","output"):
        parser.add_argument(argument,type=Path)
    archive(**vars(parser.parse_args()))
