"""Builds assets/sounds/lock_chirp.wav: a car's lock answering its key fob, two short high beeps.
The server plays it a little lower for unlocking. Made here, with no recording.

    python make_lock_chirp.py

Plain Python, no libraries.
"""

import math
import struct
import wave
from pathlib import Path

SOUNDS = Path(__file__).resolve().parent.parent / "assets" / "sounds"
RATE = 22050
LOUDNESS = 0.5  # peak, out of 1
HERTZ = 2100.0
BEEP = 0.07  # seconds each beep sounds
GAP = 0.06  # seconds between them


def beep() -> list[float]:
    samples = []
    count = int(BEEP * RATE)
    for index in range(count):
        t = index / RATE
        edge = min(1.0, index / 60, (count - index) / 60)
        samples.append(edge * math.tanh(2.0 * math.sin(2 * math.pi * HERTZ * t)))
    return samples


samples = beep() + [0.0] * int(GAP * RATE) + beep()
SOUNDS.mkdir(parents=True, exist_ok=True)
with wave.open(str(SOUNDS / "lock_chirp.wav"), "wb") as file:
    file.setnchannels(1)
    file.setsampwidth(2)
    file.setframerate(RATE)
    file.writeframes(b"".join(struct.pack("<h", int(sample * LOUDNESS * 32767)) for sample in samples))
print("Wrote", SOUNDS / "lock_chirp.wav")
