"""Builds the sounds of a vehicle hitting something, in assets/sounds, with no recording:

- crash_light.wav: a knock, a dull thump with a short rattle of loose panels.
- crash_heavy.wav: a crash, a deep thud with metal crumpling and settling after it.

The thump is a low tone that drops in pitch as it dies away, the way a panel's boom does. The
rattle and the crumple are noise rung through a few narrow filters, like sheet metal, chopped into
short bursts that come further apart as they fade.

    python make_crash_sounds.py

Plain Python, no libraries.
"""

import math
import random
import struct
import wave
from pathlib import Path

SOUNDS = Path(__file__).resolve().parent.parent / "assets" / "sounds"
RATE = 22050
LOUDNESS = 0.7  # peak, out of 1


def thump(seconds: float, start_hertz: float, end_hertz: float, fade: float) -> list[float]:
    samples = []
    phase = 0.0
    for index in range(int(seconds * RATE)):
        t = index / RATE
        hertz = end_hertz + (start_hertz - end_hertz) * math.exp(-t / 0.05)
        phase += hertz / RATE
        samples.append(math.sin(2 * math.pi * phase) * math.exp(-t / fade))
    return samples


def ring(noise: list[float], hertz: float, keep: float) -> list[float]:
    turn = 2 * math.cos(2 * math.pi * hertz / RATE)
    first = second = 0.0
    out = []
    for sample in noise:
        value = sample + turn * keep * first - keep * keep * second
        second, first = first, value
        out.append(value)
    peak = max(abs(value) for value in out) or 1.0
    return [value / peak for value in out]


def metal(seconds: float, rings: list[float], bursts: int, fade: float, seed: int) -> list[float]:
    random.seed(seed)
    count = int(seconds * RATE)
    gate = [0.0] * count
    at = 0.0
    for burst in range(bursts):
        start = int(at * RATE)
        length = int(random.uniform(0.01, 0.04) * RATE)
        for index in range(start, min(count, start + length)):
            gate[index] = math.exp(-at / fade)
        at += 0.015 + 0.02 * burst * random.uniform(0.5, 1.5)
    noise = [random.uniform(-1.0, 1.0) * gate[index] for index in range(count)]
    rung = [ring(noise, hertz, 0.993) for hertz in rings]
    return [sum(each[index] for each in rung) / len(rung) for index in range(count)]


def mix(*layers: tuple[float, list[float]]) -> list[float]:
    count = max(len(samples) for _, samples in layers)
    mixed = [0.0] * count
    for share, samples in layers:
        for index, sample in enumerate(samples):
            mixed[index] += share * sample
    peak = max(abs(sample) for sample in mixed)
    return [sample / peak * LOUDNESS for sample in mixed]


def save(name: str, samples: list[float]) -> None:
    SOUNDS.mkdir(parents=True, exist_ok=True)
    with wave.open(str(SOUNDS / (name + ".wav")), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(b"".join(struct.pack("<h", int(sample * 32767)) for sample in samples))
    print("Wrote", SOUNDS / (name + ".wav"))


save("crash_light", mix((0.8, thump(0.35, 140.0, 75.0, 0.07)), (0.35, metal(0.35, [900.0, 1700.0, 2900.0], 6, 0.08, 1))))
save("crash_heavy", mix((0.9, thump(0.9, 90.0, 42.0, 0.16)), (0.6, metal(0.9, [520.0, 1100.0, 2300.0, 3700.0], 18, 0.25, 2))))
