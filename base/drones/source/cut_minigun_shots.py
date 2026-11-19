"""Cuts single shots out of a CC0 recording for the drones' minigun.

The source is the PPSh recordings in the Free Firearm Sound Library (CC0, by Ben Jaszczak,
Brian Nelson, Kevin Heras, and Matthew Nanney; opengameart.org/content/the-free-firearm-sound-library).
Each file is a few shots with gaps between them. This finds the loudest shots that start cleanly
(their peak right at the start, not after some noise), cuts each
from just before it starts to a short fade, mixes it to mono at 48 kHz, and writes close
versions and muffled far versions into ../assets/sounds.

    python cut_minigun_shots.py <folder with the PPSh .wav files>
"""

import pathlib
import sys
import wave

import numpy

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
SHOT_SECONDS = 0.32
LEAD_SECONDS = 0.004
FADE_SECONDS = 0.08
CLOSE_SHOTS = 3
LATEST_PEAK_SECONDS = 0.02
FAR_SHOTS = 2


def read(path):
    """A 24-bit stereo wave file as mono floats, and its rate."""
    with wave.open(str(path)) as file:
        rate, channels, width = file.getframerate(), file.getnchannels(), file.getsampwidth()
        raw = numpy.frombuffer(file.readframes(file.getnframes()), dtype=numpy.uint8)
    if width != 3:
        raise SystemExit(f"{path.name}: expected 24-bit samples")
    triples = raw.reshape(-1, 3).astype(numpy.int32)
    samples = triples[:, 0] | (triples[:, 1] << 8) | (triples[:, 2] << 16)
    samples = numpy.where(samples >= 1 << 23, samples - (1 << 24), samples).astype(numpy.float64)
    return samples.reshape(-1, channels).mean(axis=1) / (1 << 23), rate


def onsets(samples, rate):
    """Where each shot starts: the envelope crossing half its peak, at least 0.3 s apart."""
    window = int(rate * 0.003)
    envelope = numpy.convolve(numpy.abs(samples), numpy.ones(window) / window, "same")
    loud = envelope > envelope.max() * 0.5
    starts = numpy.flatnonzero(loud[1:] & ~loud[:-1])
    kept = []
    for start in starts:
        if not kept or start - kept[-1] > rate * 0.3:
            kept.append(start)
    return [(envelope[start:start + window * 10].max(), start) for start in kept]


def shot(samples, rate, start):
    begin = max(0, start - int(rate * LEAD_SECONDS))
    piece = samples[begin:begin + int(rate * SHOT_SECONDS)].copy()
    fade = int(rate * FADE_SECONDS)
    piece[-fade:] *= numpy.linspace(1.0, 0.0, fade)
    halved = (piece[0::2][: len(piece[1::2])] + piece[1::2]) / 2
    return halved / max(numpy.abs(halved).max(), 1e-9) * 0.9


def muffled(piece):
    """A far shot: the sharp crack gone, mostly the low thump."""
    smoothed = numpy.convolve(piece, numpy.ones(12) / 12, "same")
    return smoothed / max(numpy.abs(smoothed).max(), 1e-9) * 0.7


def write(path, piece):
    with wave.open(str(path), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(48000)
        file.writeframes((numpy.clip(piece, -1, 1) * 32767).astype(numpy.int16).tobytes())


def main():
    folder = pathlib.Path(sys.argv[1])
    found = []
    for path in sorted(folder.glob("P_*.wav")):
        samples, rate = read(path)
        found += [(peak, samples, rate, start) for peak, start in onsets(samples, rate)]
    found.sort(key=lambda item: -item[0])
    pieces = [shot(samples, rate, start) for _, samples, rate, start in found]
    crisp = [piece for piece in pieces if numpy.argmax(numpy.abs(piece)) < 48000 * LATEST_PEAK_SECONDS]
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("minigun_*.wav"):
        old.unlink()
    for index, piece in enumerate(crisp[:CLOSE_SHOTS], 1):
        write(OUT / f"minigun_near_{index}.wav", piece)
    for index, piece in enumerate(crisp[CLOSE_SHOTS:CLOSE_SHOTS + FAR_SHOTS], 1):
        write(OUT / f"minigun_far_{index}.wav", muffled(piece))
    print(f"Cut {len(pieces)} shots, {len(crisp)} start cleanly; kept {CLOSE_SHOTS} close and {FAR_SHOTS} far")


main()
