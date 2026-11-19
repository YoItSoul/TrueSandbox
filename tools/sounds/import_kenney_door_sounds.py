"""Makes the doors mod's sounds from Kenney's "RPG sounds" pack (CC0).

    python tools/sounds/import_kenney_door_sounds.py <RPGsounds_Kenney.zip>

The pack is public domain (CC0), from https://opengameart.org/content/50-rpg-sound-effects
or https://kenney.nl/assets/rpg-audio. Each clip is made mono at 48 kHz,
trimmed of silence at the start, evened out to its sound's loudness, and
written to base/doors/assets/sounds/<name>_<n>.wav, which the game plays as
random variations of <name>. The roll-up shutter's rattle and clunk are
put together from the pack's metal clicks (shutter_mix.py). The licensed
build swaps in recorded doors (the doors mod's "doors:sounds" setting).
"""

import io
import pathlib
import sys
import zipfile

import numpy
import soundfile
from scipy import signal

import shutter_mix

HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE.parents[1] / "base" / "doors" / "assets" / "sounds"
RATE = 48000
PEAK_LIMIT_DB = -1.0

# name: (loudness in its loudest 50 ms, the pack's clips)
SOUNDS = {
    "door_open": (-21.0, ["doorOpen_1", "doorOpen_2"]),
    "door_close": (-15.0, ["doorClose_1", "doorClose_2", "doorClose_3", "doorClose_4"]),
    "door_burst": (-11.0, ["doorClose_1", "doorClose_3"]),
    "door_locked": (-19.0, ["metalLatch", "metalClick"]),
}
SHUTTER_ROLL_DB = -24.0
SHUTTER_STOP_DB = -14.0


def load(archive, name):
    data = archive.read(f"OGG/{name}.ogg")
    sound, rate = soundfile.read(io.BytesIO(data), dtype="float64", always_2d=True)
    mono = sound.mean(axis=1)
    if rate != RATE:
        divisor = numpy.gcd(rate, RATE)
        mono = signal.resample_poly(mono, RATE // divisor, rate // divisor)
    start = int(numpy.argmax(numpy.abs(mono) > numpy.abs(mono).max() * 0.02))
    return mono[max(0, start - int(0.004 * RATE)):]


def finish(piece, target_db, fade=True):
    window = int(0.05 * RATE)
    loudest = max(numpy.sqrt(numpy.mean(piece[start:start + window] ** 2))
                  for start in range(0, max(1, len(piece) - window), window // 2))
    gain = 10 ** (target_db / 20) / max(loudest, 1e-9)
    gain = min(gain, 10 ** (PEAK_LIMIT_DB / 20) / max(numpy.abs(piece).max(), 1e-9))
    piece = piece * gain
    if fade:
        fade_out = int(0.05 * RATE)
        piece[-fade_out:] *= numpy.linspace(1, 0, fade_out)
    return piece


def write(name, piece):
    for old in OUT.glob(f"{name}_*.wav"):
        old.unlink()
    soundfile.write(OUT / f"{name}_1.wav", piece.astype(numpy.float32), RATE, subtype="PCM_16")
    print(f"{name}_1: made, {len(piece) / RATE:.2f} s")


def make_shutter(archive):
    clicks = [load(archive, name) for name in ("metalClick", "metalLatch", "metalPot1", "metalPot2")]
    hits = [shutter_mix.hit(shutter_mix.lower(click, ratio), 0.07) for click in clicks for ratio in (1.6, 2.2)]
    jingle = shutter_mix.lower(numpy.concatenate([load(archive, "beltHandle1"), load(archive, "beltHandle2")]), 2.0)
    write("shutter_roll", finish(shutter_mix.roll(hits, 1.5, 34, bed=jingle), SHUTTER_ROLL_DB, fade=False))
    slam = load(archive, "doorClose_2")
    latch = load(archive, "metalLatch")
    stop = shutter_mix.lower(slam, 1.4)
    rattle = shutter_mix.lower(latch, 1.3)[:len(stop)]
    stop[:len(rattle)] += rattle * 0.5
    write("shutter_stop", finish(stop, SHUTTER_STOP_DB))


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    archive = zipfile.ZipFile(sys.argv[1])
    for name, (target_db, clips) in SOUNDS.items():
        for old in OUT.glob(f"{name}_*.wav"):
            old.unlink()
        old = OUT / f"{name}.wav"
        if old.exists():
            old.unlink()
        for number, clip in enumerate(clips, start=1):
            piece = finish(load(archive, clip), target_db)
            soundfile.write(OUT / f"{name}_{number}.wav", piece.astype(numpy.float32), RATE, subtype="PCM_16")
            print(f"{name}_{number}: {clip}, {len(piece) / RATE:.2f} s")
    make_shutter(archive)


main()
