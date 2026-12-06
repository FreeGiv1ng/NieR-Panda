"""Generate the project's F.5 mono PCM technical fixture, with no external material."""
import math
import struct
import wave
from pathlib import Path

RATE = 48000
LENGTH = 1
OUTPUT = Path(__file__).resolve().parents[2] / "scenes/visual_tests/p2_f/audio/f5-tone.wav"


def generate(output):
    # Integer cycles and a gentle gain modulation keep the loop boundary continuous.
    frames = bytearray()
    for i in range(RATE * LENGTH):
        t = i / RATE
        envelope = 0.7 - 0.3 * math.cos(math.tau * t)
        level = math.sin(math.tau * 220 * t) + 0.25 * math.sin(math.tau * 440 * t)
        frames.extend(struct.pack("<h", round(2100 * envelope * level)))
    output.parent.mkdir(exist_ok=True, parents=True)
    with wave.open(str(output), "wb") as track:
        track.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        track.writeframes(frames)


if __name__ == "__main__":
    generate(OUTPUT)
