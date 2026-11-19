"""Makes the splashes mod's sounds from rubberduck's "40 CC0 water / splash / slime SFX".

    python tools/sounds/import_splash_sounds.py <water-splash-slime-sfx.zip>

The pack is public domain (CC0), from
https://opengameart.org/content/40-cc0-water-splash-slime-sfx. Its splashes are sorted by how
long they splash: short plops for small things, longer ones for people and heavy things. Each is
made mono at 48 kHz, trimmed of silence at the start, evened out to its sound's loudness, faded at
the end, and written to base/splashes/assets/sounds/<name>_<n>.wav, which the game plays as
random variations of <name>.
"""

import io
import pathlib
import sys
import zipfile

import numpy
import soundfile
from scipy import signal

HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE.parents[1] / "base" / "splashes" / "assets" / "sounds"
RATE = 48000
PEAK_LIMIT_DB = -1.0
FADE_OUT = 0.08

# name: (loudness in its loudest 50 ms, the pack's clips)
SOUNDS = {
    "splash_small": (-18.0, ["splash_03", "splash_06", "splash_09", "splash_10", "splash_12", "splash_14", "splash_15"]),
    "splash_big": (-13.0, ["splash_01", "splash_02", "splash_04", "splash_05", "splash_07", "splash_08", "splash_11", "splash_13"]),
}


def load(archive, name):
    sound, rate = soundfile.read(io.BytesIO(archive.read(f"{name}.ogg")), dtype="float64", always_2d=True)
    mono = sound.mean(axis=1)
    if rate != RATE:
        divisor = numpy.gcd(rate, RATE)
        mono = signal.resample_poly(mono, RATE // divisor, rate // divisor)
    start = int(numpy.argmax(numpy.abs(mono) > numpy.abs(mono).max() * 0.02))
    return mono[max(0, start - int(0.004 * RATE)):]


def finish(piece, target_db):
    window = int(0.05 * RATE)
    loudest = max(numpy.sqrt(numpy.mean(piece[start:start + window] ** 2))
                  for start in range(0, max(1, len(piece) - window), window // 2))
    gain = 10 ** (target_db / 20) / max(loudest, 1e-9)
    gain = min(gain, 10 ** (PEAK_LIMIT_DB / 20) / max(numpy.abs(piece).max(), 1e-9))
    piece = piece * gain
    fade_out = int(FADE_OUT * RATE)
    piece[-fade_out:] *= numpy.linspace(1, 0, fade_out)
    return piece


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    archive = zipfile.ZipFile(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (target_db, clips) in SOUNDS.items():
        for old in OUT.glob(f"{name}_*.wav"):
            old.unlink()
        for number, clip in enumerate(clips, start=1):
            piece = finish(load(archive, clip), target_db)
            soundfile.write(OUT / f"{name}_{number}.wav", piece.astype(numpy.float32), RATE, subtype="PCM_16")
            print(f"{name}_{number}: {clip}, {len(piece) / RATE:.2f} s")


main()
