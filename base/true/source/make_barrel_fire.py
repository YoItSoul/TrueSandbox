"""Makes base/true's barrel fire: a 4 by 4 flipbook (assets/effects/barrel_fire.webp) of Blender's
own fire simulation, baked and rendered by barrel_fire_blender.py, then laid out in a sheet. It's
on black, for additive blending, so black is see-through.

    python base/true/source/make_barrel_fire.py [--blender PATH]
"""

import argparse
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
OUT = HERE.parent / "assets" / "effects" / "barrel_fire.webp"
FRAME = 128
COLUMNS = ROWS = 4


def main():
    options = argparse.ArgumentParser()
    options.add_argument("--blender", default="D:/Steam/steamapps/common/Blender/blender.exe")
    arguments = options.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        subprocess.run([arguments.blender, "--background", "--factory-startup", "--python-exit-code", "1",
                        "--python", str(HERE / "barrel_fire_blender.py"), "--", folder], check=True)
        frames = sorted(Path(folder).glob("fire_*.png"))
        if len(frames) != COLUMNS * ROWS:
            raise SystemExit(f"Blender rendered {len(frames)} frames, not {COLUMNS * ROWS}.")
        sheet = Image.new("RGB", (FRAME * COLUMNS, FRAME * ROWS))
        for index, path in enumerate(frames):
            frame = Image.open(path).convert("RGB").resize((FRAME, FRAME), Image.LANCZOS)
            sheet.paste(frame, ((index % COLUMNS) * FRAME, (index // COLUMNS) * FRAME))
        sheet.save(OUT, "WEBP", quality=90)
    print(f"Wrote {OUT}")


if __name__ == "__main__":
    main()
