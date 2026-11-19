import math
import random
import sys
from pathlib import Path

sys.path.append(str(Path(__file__).parent))

from make_weapon_sounds import SAMPLE_RATE, decay, low_pass, mix, noise, save, thump


def ring(seconds, pitch, half_life_seconds):
    samples = [math.sin(2.0 * math.pi * pitch * index / SAMPLE_RATE) for index in range(int(SAMPLE_RATE * seconds))]
    return decay(samples, half_life_seconds)


def stun_bang(generator):
    crack = decay(noise(0.05, generator), 0.006)
    blast = decay(low_pass(noise(1.2, generator), 0.3), 0.12)
    boom = thump(0.6, 60, 0.1)
    return mix((crack, 1.0), (blast, 0.9), (boom, 0.8), (ring(1.4, 3100, 0.5), 0.05))


def main():
    folder = Path(sys.argv[1]).resolve() / "assets" / "sounds"
    folder.mkdir(parents=True, exist_ok=True)
    save(folder / "stun_bang.wav", stun_bang(random.Random(11)))
    print(f"Made the stun bang in {folder}")


main()
