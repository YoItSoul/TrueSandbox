"""Builds a roll-up shutter's sounds out of short metal hits.

A shutter rolling up is its slats knocking against each other and the
guides, many times a second, over the hum of the drum turning. roll() lays
hits out like that around a loop with no seam, so the game can repeat it for
as long as the shutter moves. The doors mod's importers call it with their
own recordings: Kenney's metal clicks for the public build, the licensed
build's Sonniss rusty door.
"""

import numpy
from scipy import signal

RATE = 48000


def lower(piece, ratio):
    """Plays a piece slower by ratio (1.5 is a fifth lower), as heavier metal would sound."""
    return signal.resample(piece, int(len(piece) * ratio))


def hit(piece, seconds):
    """The first moments of a recording, faded out, for one slat's knock."""
    length = min(len(piece), int(seconds * RATE))
    knock = piece[:length].copy()
    knock *= numpy.linspace(1, 0, length) ** 2
    return knock


def roll(hits, seconds, knocks_per_second, bed=None, bed_share=0.35, seed=7):
    """A loop of seconds, knocks_per_second hits from hits at uneven times and
    strengths, wrapped round so the end runs into the start. bed, if given,
    is a longer recording laid underneath (the drum and guides)."""
    random = numpy.random.default_rng(seed)
    length = int(seconds * RATE)
    loop = numpy.zeros(length)
    count = int(seconds * knocks_per_second)
    for number in range(count):
        at = int((number + random.uniform(-0.3, 0.3)) / count * length) % length
        knock = hits[random.integers(len(hits))] * random.uniform(0.3, 1.0) ** 2
        numpy.add.at(loop, (at + numpy.arange(len(knock))) % length, knock)
    if bed is not None:
        under = numpy.resize(bed, length + int(0.2 * RATE))
        seam = int(0.2 * RATE)
        under[:seam] = under[:seam] * numpy.linspace(0, 1, seam) + under[length:length + seam] * numpy.linspace(1, 0, seam)
        under = under[:length]
        loop += under / max(numpy.abs(under).max(), 1e-9) * numpy.abs(loop).max() * bed_share
    band = signal.butter(2, [120.0, 7000.0], "bandpass", fs=RATE, output="sos")
    # Filtered twice, once each way round the loop, so the filter adds no seam either.
    return signal.sosfiltfilt(band, numpy.concatenate([loop, loop, loop]))[length:2 * length]
