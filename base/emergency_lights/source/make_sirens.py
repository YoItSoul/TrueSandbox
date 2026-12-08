"""Builds the emergency lights' sounds in assets/sounds, all made here with no recording, each a
loop that goes round without a click:

- wail.wav: the slow siren, rising over 2.4 seconds and falling over 1.6.
- yelp.wav: the same rise and fall, eight times faster.
- phaser.wav: a very fast rise, again and again, like a buzz that wobbles.
- hilo.wav: two notes taking turns, high then low.
- manual.wav: one steady siren note. The server bends its pitch up while the key is held and
  lets it sink back after, like a siren wound by hand.
- air_horn.wav: three low notes together, the way a truck's air horn has three trumpets.

A siren's speaker gives a sound between a sine and a square, so each note is a sine pushed
through tanh, then softened by a gentle low-pass filter. A note's pitch climbs smoothly, so the
phase is added up as it goes; the whole loop is stretched a hair so that it ends on a whole
number of turns, which is what lets it go round without a click. The filter runs over the loop
twice and the second time is kept, so it starts warmed up.

    python make_sirens.py

Plain Python, no libraries.
"""

import math
import struct
import wave
from pathlib import Path
from typing import Callable

SOUNDS = Path(__file__).resolve().parent.parent / "assets" / "sounds"
RATE = 22050
LOUDNESS = 0.6  # peak, out of 1
LOW = 650.0  # hertz, where a siren's sweep starts
HIGH = 1450.0  # and where it tops out
EDGE = 2.5  # how far toward a square wave tanh pushes a note
SOFTEN = 0.45  # the low-pass filter's step, out of 1: smaller is softer


def eased(share: float) -> float:
    return 0.5 - 0.5 * math.cos(math.pi * share)


def sweep(rise: float, fall: float) -> Callable[[float], float]:
    """A pitch that rises over `rise` seconds and falls over `fall`, round and round."""
    cycle = rise + fall

    def pitch(t: float) -> float:
        into = t % cycle
        share = into / rise if into < rise else 1.0 - (into - rise) / fall
        return LOW + (HIGH - LOW) * eased(share)

    return pitch


def turns(notes: list[Callable[[float], float]], seconds: float) -> list[float]:
    """How much to stretch each note's pitch so it ends the loop on a whole number of turns."""
    stretches = []
    for note in notes:
        phase = sum(note(index / RATE) for index in range(int(seconds * RATE))) / RATE
        stretches.append(round(phase) / phase)
    return stretches


def loop(notes: list[Callable[[float], float]], seconds: float, wobble: float = 0.0) -> list[float]:
    count = int(seconds * RATE)
    stretches = turns(notes, seconds)
    phases = [0.0] * len(notes)
    filtered = 0.0
    samples = []
    for lap in range(2):
        for index in range(count):
            t = index / RATE
            mixed = 0.0
            for at, note in enumerate(notes):
                phases[at] += note(t) * stretches[at] / RATE
                mixed += math.tanh(EDGE * math.sin(2 * math.pi * phases[at]))
            if wobble:
                mixed *= 1.0 + wobble * math.sin(2 * math.pi * 6 * t)
            filtered += SOFTEN * (mixed - filtered)
            if lap == 1:
                samples.append(filtered)
    peak = max(abs(sample) for sample in samples)
    return [sample / peak * LOUDNESS for sample in samples]


def steady(hertz: float) -> Callable[[float], float]:
    return lambda _t: hertz


def two_notes(high: float, low: float, each: float) -> Callable[[float], float]:
    return lambda t: high if t % (2 * each) < each else low


def save(name: str, samples: list[float]) -> None:
    SOUNDS.mkdir(parents=True, exist_ok=True)
    with wave.open(str(SOUNDS / (name + ".wav")), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(b"".join(struct.pack("<h", int(sample * 32767)) for sample in samples))
    print("Wrote", SOUNDS / (name + ".wav"))


save("wail", loop([sweep(2.4, 1.6)], 4.0))
save("yelp", loop([sweep(0.3, 0.2)], 2.0))
save("phaser", loop([sweep(0.07, 0.02)], 0.9))
save("hilo", loop([two_notes(960.0, 770.0, 0.55)], 2.2))
save("manual", loop([steady(HIGH)], 1.0))
save("air_horn", loop([steady(155.0), steady(196.0), steady(233.0)], 1.0, wobble=0.04))
