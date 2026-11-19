import json
import sys
from pathlib import Path

from PIL import Image

ATLAS_SUFFIXES = ("_fire.png", "_smoke_positive.png", "_smoke_negative.png")


def pack(folder):
    renamed = {}
    for png in sorted(folder.glob("*.png")):
        if not png.name.endswith(ATLAS_SUFFIXES):
            continue
        webp = png.with_suffix(".webp")
        Image.open(png).save(webp, lossless=True, method=6, exact=True)
        renamed[png.name] = webp.name
        png.unlink()
        print(f"{png.name} -> {webp.name} ({webp.stat().st_size // 1024} KB)")
    return renamed


def rename_references(file, renamed):
    text = file.read_text(encoding="utf-8")
    for old, new in renamed.items():
        text = text.replace(f'"{old}"', f'"{new}"')
    file.write_text(text, encoding="utf-8")


def main():
    folder = Path(sys.argv[1])
    renamed = pack(folder)
    for file in [folder / "explosions.json", *folder.glob("*.effect.json")]:
        if file.exists():
            rename_references(file, renamed)


if __name__ == "__main__":
    main()
