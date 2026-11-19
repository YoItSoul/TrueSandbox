import math
import random
import struct
import sys
import wave
from pathlib import Path

SAMPLE_RATE = 44100
VARIATIONS = 3


def low_pass(samples, strength):
    smoothed = []
    last = 0.0
    for sample in samples:
        last += (sample - last) * strength
        smoothed.append(last)
    return smoothed


def noise(seconds, generator):
    return [generator.uniform(-1.0, 1.0) for _ in range(int(SAMPLE_RATE * seconds))]


def decay(samples, half_life_seconds):
    rate = math.log(2.0) / (half_life_seconds * SAMPLE_RATE)
    return [sample * math.exp(-rate * index) for index, sample in enumerate(samples)]


def thump(seconds, frequency, half_life_seconds):
    samples = [math.sin(2.0 * math.pi * frequency * index / SAMPLE_RATE * (1.0 - index / (SAMPLE_RATE * seconds * 3)))
               for index in range(int(SAMPLE_RATE * seconds))]
    return decay(samples, half_life_seconds)


def mix(*layers):
    length = max(len(layer) for layer, _ in layers)
    total = [0.0] * length
    for layer, loudness in layers:
        for index, sample in enumerate(layer):
            total[index] += sample * loudness
    peak = max(abs(sample) for sample in total) or 1.0
    return [sample / peak * 0.9 for sample in total]


def gunshot(generator, crack_strength, body_half_life, thump_frequency, tail_seconds):
    crack = decay(noise(0.03, generator), 0.003)
    body = decay(low_pass(noise(tail_seconds, generator), 0.35), body_half_life)
    rumble = decay(low_pass(noise(tail_seconds, generator), 0.04), body_half_life * 3)
    boom = thump(min(tail_seconds, 0.4), thump_frequency, 0.05)
    return mix((crack, crack_strength), (body, 1.0), (rumble, 0.8), (boom, 0.7))


def click(generator, pitch):
    tone = [math.sin(2.0 * math.pi * pitch * index / SAMPLE_RATE) for index in range(int(SAMPLE_RATE * 0.04))]
    snap = noise(0.04, generator)
    return decay([tone_sample * 0.6 + snap_sample * 0.4 for tone_sample, snap_sample in zip(tone, snap)], 0.006)


def silence(seconds):
    return [0.0] * int(SAMPLE_RATE * seconds)


def sequence(*parts):
    joined = []
    for part in parts:
        joined.extend(part)
    peak = max(abs(sample) for sample in joined) or 1.0
    return [sample / peak * 0.6 for sample in joined]


def save(path, samples):
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(SAMPLE_RATE)
        output.writeframes(b"".join(struct.pack("<h", int(sample * 32767)) for sample in samples))


def delayed(samples, seconds):
    return silence(seconds) + samples


def far_shot(generator, thump_frequency, tail_seconds):
    pop = decay(low_pass(noise(tail_seconds, generator), 0.06), 0.06)
    roll = decay(low_pass(noise(tail_seconds * 1.5, generator), 0.015), 0.3)
    boom = thump(min(tail_seconds, 0.5), thump_frequency * 0.8, 0.12)
    return mix((pop, 1.0), (roll, 0.9), (boom, 0.8))


def outdoor_tail(generator, tail_seconds):
    echoes = [(delayed(decay(low_pass(noise(tail_seconds, generator), 0.03), 0.25), start), loudness)
              for start, loudness in ((0.12, 1.0), (0.38, 0.7), (0.8, 0.5), (1.4, 0.3))]
    return mix(*echoes)


def indoor_tail(generator):
    slaps = [(delayed(decay(low_pass(noise(0.4, generator), 0.25), 0.04), start), loudness)
             for start, loudness in ((0.008, 1.0), (0.019, 0.8), (0.031, 0.6), (0.047, 0.45))]
    ring = (delayed(decay(low_pass(noise(0.7, generator), 0.12), 0.12), 0.02), 0.5)
    return mix(*slaps, ring)


def mechanism(generator, pitch):
    return sequence(silence(0.015), click(generator, pitch), silence(0.035), click(generator, pitch * 0.7))


def make_gun(folder, name, crack_strength, body_half_life, thump_frequency, tail_seconds, reload_gap):
    for variation in range(1, VARIATIONS + 1):
        generator = random.Random(f"{name}-{variation}")
        save(folder / f"{name}_near_{variation}.wav",
             gunshot(generator, crack_strength, body_half_life, thump_frequency, tail_seconds))
        generator = random.Random(f"{name}-far-{variation}")
        save(folder / f"{name}_far_{variation}.wav", far_shot(generator, thump_frequency, tail_seconds))
    generator = random.Random(f"{name}-tails")
    save(folder / f"{name}_tail.wav", outdoor_tail(generator, tail_seconds * 1.5))
    save(folder / f"{name}_tail_indoor.wav", indoor_tail(generator))
    save(folder / f"{name}_mechanism.wav", mechanism(generator, 1800 / crack_strength))
    generator = random.Random(f"{name}-handling")
    save(folder / f"{name}_reload.wav",
         sequence(click(generator, 900), silence(reload_gap), click(generator, 1400), silence(0.15), click(generator, 700)))
    save(folder / f"{name}_draw.wav", sequence(decay(low_pass(noise(0.18, generator), 0.2), 0.05), click(generator, 1100)))
    save(folder / f"{name}_holster.wav", sequence(click(generator, 800), decay(low_pass(noise(0.15, generator), 0.15), 0.04)))


def main():
    folder = Path(sys.argv[1])
    make_gun(folder, "pistol_basic", 1.0, 0.035, 110, 0.6, 0.6)
    make_gun(folder, "rifle_basic", 1.3, 0.05, 80, 0.9, 0.9)
    make_gun(folder, "shotgun_basic", 0.9, 0.09, 55, 1.2, 0.5)
    print(f"Wrote weapon sounds to {folder}")


if __name__ == "__main__":
    main()
