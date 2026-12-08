"""Builds the loops a hurt tyre makes as it turns, in assets/sounds, with no recording:

- tyre_flap.wav: a flat tyre's loose rubber slapping the road, six slaps a second. Each player's
  game bends its pitch so the slaps keep up with the wheel's turns.
- rim_grind.wav: a bare rim grinding on the road, metal on stone.

Each slap is a short, low thump with a burst of noise on top, dying away before the next, so the
loop goes round without a click. The grind is noise rung through three narrow filters, like
metal, roughened by a fast wobble; its last tenth of a second is faded into its first, so it
goes round without a seam too.

    python make_tyre_sounds.py

Plain Python, no libraries.
"""

import math
import random
import struct
import wave
from pathlib import Path

SOUNDS = Path(__file__).resolve().parent.parent / "assets" / "sounds"
RATE = 22050
LOUDNESS = 0.6  # peak, out of 1
SLAPS = 6  # in the one-second flap loop
GRIND_SECONDS = 1.5
SEAM = 0.1  # seconds of the grind faded into its start
RINGS = [(1150.0, 0.985), (2600.0, 0.99), (4100.0, 0.992)]  # each filter's hertz and how long it rings


def normalized(samples: list[float]) -> list[float]:
    peak = max(abs(sample) for sample in samples)
    return [sample / peak * LOUDNESS for sample in samples]


def flaps() -> list[float]:
    random.seed(1)
    each = RATE // SLAPS
    samples = []
    for _ in range(SLAPS):
        low = 0.0
        for index in range(each):
            t = index / RATE
            thump = math.sin(2 * math.pi * 95 * t) * math.exp(-t / 0.035)
            noise = random.uniform(-1.0, 1.0)
            low += 0.25 * (noise - low)
            slap = low * math.exp(-t / 0.012)
            samples.append(0.7 * thump + 0.5 * slap)
    return normalized(samples)


def ring(noise: list[float], hertz: float, keep: float) -> list[float]:
    """A two-pole resonant filter: noise in, a ringing metal tone out."""
    turn = 2 * math.cos(2 * math.pi * hertz / RATE)
    first = second = 0.0
    out = []
    for sample in noise:
        value = sample + turn * keep * first - keep * keep * second
        second, first = first, value
        out.append(value)
    peak = max(abs(value) for value in out)
    return [value / peak for value in out]


def grind() -> list[float]:
    random.seed(2)
    count = int((GRIND_SECONDS + SEAM) * RATE)
    noise = [random.uniform(-1.0, 1.0) for _ in range(count)]
    rings = [ring(noise, hertz, keep) for hertz, keep in RINGS]
    samples = []
    for index in range(count):
        t = index / RATE
        rough = 0.6 + 0.4 * abs(math.sin(2 * math.pi * 23 * t + 3 * math.sin(2 * math.pi * 3 * t)))
        samples.append(rough * (0.5 * rings[0][index] + 0.3 * rings[1][index] + 0.2 * rings[2][index]) + 0.15 * noise[index])
    body = int(GRIND_SECONDS * RATE)
    seam = count - body
    for index in range(seam):
        share = index / seam
        samples[index] = samples[index] * share + samples[body + index] * (1 - share)
    return normalized(samples[:body])


def save(name: str, samples: list[float]) -> None:
    SOUNDS.mkdir(parents=True, exist_ok=True)
    with wave.open(str(SOUNDS / (name + ".wav")), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(b"".join(struct.pack("<h", int(sample * 32767)) for sample in samples))
    print("Wrote", SOUNDS / (name + ".wav"))


save("tyre_flap", flaps())
save("rim_grind", grind())
