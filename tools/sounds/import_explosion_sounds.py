"""Makes the explosions mod's sounds from rubberduck's "25 CC0 bang / firework SFX".

    python tools/sounds/import_explosion_sounds.py <25-CC0-bang-sfx.zip>

The pack is public domain (CC0), from https://opengameart.org/content/25-cc0-bang-firework-sfx:
firework bangs and cannon shots recorded outdoors. They're about a second long, so each explosion
is built in layers from them: the recorded crack on top, the same bang slowed down underneath for
body (slower is lower and longer, like a bigger blast), slowed further for the rumble, and an echo
rolling away after it. A frag grenade is mostly crack, a rocket has more body, and a bomb is the
lowest and longest.

Each explosion gets near variations (crack and body), far ones (only the low thump and rumble, the
way a blast sounds across the map), one outdoor tail (the echo rolling off), and one indoor tail (a
short, dense ring). Everything is mono at 48 kHz, starts on the bang, is evened out to its loudness,
faded at the end, and written to base/explosions/assets/sounds/. The echoes use a fixed random seed,
so running this again makes the same files.
"""

import io
import pathlib
import sys
import zipfile

import numpy
import soundfile
from scipy import signal

HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE.parents[1] / "base" / "explosions" / "assets" / "sounds"
RATE = 48000
PEAK_LIMIT_DB = -1.0
FADE_OUT = 0.25
ONSET_SHARE = 0.1
LEAD_IN = 0.004
FAR_VARIATIONS = 3
SEED = 2026

EXPLOSIONS = {
    "frag": {
        "clips": ["bang_02", "bang_04", "bang_05", "bang_09", "cannon_03", "cannon_05"],
        "mix": {"crack": 1.0, "body": 0.55, "rumble": 0.45},
        "bodyPitch": 0.7, "rumblePitch": 0.35, "drive": 3.0,
        "seconds": {"near": 1.2, "far": 1.6, "tail": 3.0, "indoor": 1.0},
        "loudness": {"near": -9.0, "far": -14.0, "tail": -15.0, "indoor": -15.0},
    },
    "rocket": {
        "clips": ["cannon_01", "cannon_02", "cannon_04", "bang_01", "bang_07"],
        "mix": {"crack": 0.8, "body": 0.9, "rumble": 0.7},
        "bodyPitch": 0.58, "rumblePitch": 0.29, "drive": 2.6,
        "seconds": {"near": 1.6, "far": 2.2, "tail": 4.0, "indoor": 1.3},
        "loudness": {"near": -8.0, "far": -13.0, "tail": -14.0, "indoor": -14.0},
    },
    "bomb": {
        "clips": ["bang_10", "fw_01", "fw_06", "bang_06", "cannon_03"],
        "mix": {"crack": 0.8, "body": 1.0, "rumble": 0.9},
        "bodyPitch": 0.42, "rumblePitch": 0.2, "drive": 2.6,
        "seconds": {"near": 2.5, "far": 3.2, "tail": 6.0, "indoor": 2.0},
        "loudness": {"near": -7.0, "far": -12.0, "tail": -12.0, "indoor": -13.0},
    },
}


def load(archive, name):
    sound, rate = soundfile.read(io.BytesIO(archive.read(f"{name}.ogg")), dtype="float64", always_2d=True)
    mono = sound.mean(axis=1)
    if rate != RATE:
        divisor = numpy.gcd(rate, RATE)
        mono = signal.resample_poly(mono, RATE // divisor, rate // divisor)
    start = int(numpy.argmax(numpy.abs(mono) > numpy.abs(mono).max() * ONSET_SHARE))
    return mono[max(0, start - int(LEAD_IN * RATE)):]


def lowpass(sound, hertz):
    return signal.sosfilt(signal.butter(4, hertz, "low", fs=RATE, output="sos"), sound)


def highpass(sound, hertz):
    return signal.sosfilt(signal.butter(2, hertz, "high", fs=RATE, output="sos"), sound)


def slowed(sound, speed):
    stretch = round(1 / speed * 100)
    return signal.resample_poly(sound, stretch, 100)


def padded(sound, seconds):
    length = int(seconds * RATE)
    return numpy.pad(sound, (0, max(0, length - len(sound))))[:length]


def echo_response(seconds, onset, hertz, random):
    time = numpy.arange(int(seconds * RATE)) / RATE
    swell = numpy.clip((time - onset) / 0.12, 0, 1)
    decay = numpy.exp(-6.9 * time / seconds)
    return lowpass(random.standard_normal(len(time)) * swell * decay, hertz)


def echoed(sound, response, seconds):
    rolled = padded(signal.fftconvolve(sound, response), seconds)
    return rolled / max(numpy.abs(rolled).max(), 1e-9)


def weighted(sound, drive):
    level = numpy.abs(sound).max()
    return numpy.tanh(drive * sound / max(level, 1e-9)) * level


def finish(piece, target_db):
    window = int(0.05 * RATE)
    loudest = max(numpy.sqrt(numpy.mean(piece[start:start + window] ** 2))
                  for start in range(0, max(1, len(piece) - window), window // 2))
    gain = 10 ** (target_db / 20) / max(loudest, 1e-9)
    gain = min(gain, 10 ** (PEAK_LIMIT_DB / 20) / max(numpy.abs(piece).max(), 1e-9))
    piece = piece * gain
    fade_out = int(FADE_OUT * RATE)
    piece[-fade_out:] *= numpy.linspace(1, 0, fade_out) ** 2
    return piece


def near(bang, explosion):
    mix, seconds = explosion["mix"], explosion["seconds"]["near"]
    body = lowpass(slowed(bang, explosion["bodyPitch"]), 2500)
    rumble = lowpass(slowed(bang, explosion["rumblePitch"]), 300)
    layered = (mix["crack"] * padded(highpass(bang, 40), seconds)
               + mix["body"] * padded(body, seconds)
               + mix["rumble"] * padded(rumble, seconds))
    return weighted(layered, explosion["drive"])


def far(bang, explosion, random):
    mix, seconds = explosion["mix"], explosion["seconds"]["far"]
    thump = mix["body"] * padded(slowed(bang, explosion["bodyPitch"] * 0.9), seconds)
    rumble = 1.5 * mix["rumble"] * padded(slowed(bang, explosion["rumblePitch"]), seconds)
    response = echo_response(seconds * 0.6, 0.03, 600, random)
    rolled = 0.4 * numpy.abs(rumble).max() * echoed(rumble, response, seconds)
    return weighted(lowpass(thump + rumble + rolled, 900), explosion["drive"])


def tail(bang, explosion, random):
    seconds = explosion["seconds"]["tail"]
    source = lowpass(slowed(bang, explosion["rumblePitch"] * 1.5), 900)
    return echoed(source, echo_response(seconds, 0.05, 1200, random), seconds)


def indoor_tail(bang, explosion, random):
    seconds = explosion["seconds"]["indoor"]
    source = lowpass(slowed(bang, explosion["bodyPitch"]), 5000)
    return echoed(source, echo_response(seconds, 0.008, 4000, random), seconds)


def write(name, piece, target_db, clip):
    piece = finish(piece, target_db)
    soundfile.write(OUT / f"{name}.wav", piece.astype(numpy.float32), RATE, subtype="PCM_16")
    print(f"{name}: {clip}, {len(piece) / RATE:.2f} s")


def make_explosion(archive, kind, explosion, random):
    name = f"explosion_{kind}"
    for old in OUT.glob(f"{name}_*.wav"):
        old.unlink()
    loudness = explosion["loudness"]
    bangs = [(clip, load(archive, clip)) for clip in explosion["clips"]]
    for number, (clip, bang) in enumerate(bangs, start=1):
        write(f"{name}_near_{number}", near(bang, explosion), loudness["near"], clip)
    for number, (clip, bang) in enumerate(bangs[:FAR_VARIATIONS], start=1):
        write(f"{name}_far_{number}", far(bang, explosion, random), loudness["far"], clip)
    clip, bang = bangs[0]
    write(f"{name}_tail", tail(bang, explosion, random), loudness["tail"], clip)
    write(f"{name}_tail_indoor", indoor_tail(bang, explosion, random), loudness["indoor"], clip)


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    archive = zipfile.ZipFile(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    random = numpy.random.default_rng(SEED)
    for kind, explosion in EXPLOSIONS.items():
        make_explosion(archive, kind, explosion, random)


main()
