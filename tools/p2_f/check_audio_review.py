"""Headless route smoke and authenticated decode-failure control for the F.5 review."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile

from run_target import BASE, DANGERS, ROOT, digest, make_copy, write_json


def main(godot, output):
    work = Path(tempfile.mkdtemp(prefix="f5-review-", dir=ROOT/"build"))
    project, fixed = make_copy(work)
    audio = project/"scenes/visual_tests/p2_f/audio"
    original = (audio/"track.gd").read_bytes()
    original_wav = (audio/"f5-tone.wav").read_bytes()
    # Preserve the original PCM and change only its RIFF signature. Using .bin
    # avoids asking the editor importer to treat the negative control as an asset.
    assert original_wav[:4] == b"RIFF"
    negative = b"TEST" + original_wav[4:]
    (project/"negative_control.bin").write_bytes(negative)
    original_hash = hashlib.sha256(original_wav).hexdigest().encode()
    negative_hash = hashlib.sha256(negative).hexdigest().encode()
    original_id, negative_id = b'"P2F-SINE-01"', b'"P2F-WAV-NEGATIVE-CONTROL"'
    assert original.count(original_hash) == original.count(original_id) == 1
    isolated = original.replace(original_hash, negative_hash).replace(original_id, negative_id)
    assert isolated.replace(negative_hash, original_hash).replace(negative_id, original_id) == original
    (project/"negative_control.gd").write_bytes(isolated)
    env = os.environ.copy()
    for name in ["APPDATA", "LOCALAPPDATA"]:
        (work/name).mkdir()
        env[name] = str(work/name)
    command = [str(godot), "--path", str(project), "--headless"]

    def invoke(flags):
        run = subprocess.run(command + flags, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                             text=True, encoding="utf-8", errors="replace", timeout=120)
        if run.returncode:
            raise RuntimeError(run.stdout)
        return run.stdout

    imported = invoke(["--editor", "--import", "--log-file", str(work/"import.log")])
    if DANGERS.search(imported):
        raise RuntimeError(imported)
    console = invoke(["--script", "res://tools/p2_f/audio_review_check.gd", "--log-file", str(work/"probe.log")])
    lines = console.splitlines()
    result = json.loads(next(line.removeprefix("F5_REVIEW ") for line in lines if line.startswith("F5_REVIEW ")))
    errors = [line for line in lines if DANGERS.search(line)]
    if len(errors) != 1 or "RIFF" not in errors[0]:
        raise RuntimeError(console)
    if any(digest(project/name) != sha for name, sha in fixed.items()):
        raise RuntimeError("Fixed runtime files changed")
    assert (audio/"track.gd").read_bytes() == original and (audio/"f5-tone.wav").read_bytes() == original_wav
    result.update({"fixed_commit": BASE, "fixed_files_verified": len(fixed), "expected_decoder_diagnostic": errors,
                   "original_sample_sha256": original_hash.decode(), "original_loader_sha256": digest(audio/"track.gd"),
                   "control_loader_sha256": digest(project/"negative_control.gd"),
                   "control_changes": "Original PCM with RIFF signature replaced by TEST. Isolated loader copy differs only in sample ID and SHA-256 constants."})
    write_json(output, result)
    print(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    opts = parser.parse_args()
    main(opts.godot, opts.output)
