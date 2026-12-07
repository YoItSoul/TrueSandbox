"""Builds Dynamite's fuse, assets/sounds/fuse_hiss.wav: a lit fuse's hiss and crackle, a loop of
1.5 seconds whose end runs into its start.

It's made from noise, with no recording: bright hiss (noise with its lows taken out), rising and
falling a little, with short pops scattered through it like sparks. A licensed sound pack can
give a recorded fuse instead.

    python make_fuse_hiss.py

Plain Python, no libraries.
"""

import math
import random
import struct
import wave
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds" / "fuse_hiss.wav"
RATE = 44100
SECONDS = 1.5
BLEND = 0.15  # the last seconds that blend into the first, so the loop has no seam
LOUDNESS = 0.3  # peak, out of 1
POPS_A_SECOND = 14


def made() -> list[float]:
    random.seed(7)
    count = int((SECONDS + BLEND) * RATE)
    samples = []
    low, last = 0.0, 0.0
    for index in range(count):
        noise = random.uniform(-1.0, 1.0)
        low += 0.08 * (noise - low)  # the lows, taken out below
        hiss = noise - low
        # A slow, uneven rise and fall, like a fuse burning unevenly.
        t = index / RATE
        swell = 0.75 + 0.15 * math.sin(2 * math.pi * 3.1 * t) + 0.1 * math.sin(2 * math.pi * 7.3 * t + 1.0)
        last = 0.6 * last + 0.4 * hiss  # takes the harshest top off
        samples.append(last * swell)
    pop_length = int(0.004 * RATE)
    for _ in range(int(POPS_A_SECOND * (SECONDS + BLEND))):
        start = random.randrange(0, count - pop_length)
        strength = random.uniform(1.5, 3.0)
        for at in range(pop_length):
            fade = 1.0 - at / pop_length
            samples[start + at] += random.uniform(-1.0, 1.0) * strength * fade * fade
    return samples


def looped(samples: list[float]) -> list[float]:
    length = int(SECONDS * RATE)
    blend = int(BLEND * RATE)
    out = samples[:length]
    for at in range(blend):
        share = at / blend
        out[at] = out[at] * share + samples[length + at] * (1.0 - share)
    return out


def main():
    samples = looped(made())
    peak = max(abs(s) for s in samples) or 1.0
    frames = b"".join(struct.pack("<h", int(s / peak * LOUDNESS * 32767)) for s in samples)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(frames)
    print(f"Wrote {OUT}: {SECONDS} s")


if __name__ == "__main__":
    main()
