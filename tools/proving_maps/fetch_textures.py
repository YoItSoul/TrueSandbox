"""Downloads what the Proving Grounds maps need beyond the shared true mod.

The maps' surfaces and props come from base/true, which ships with the game, so
nothing is downloaded for them. This only checks that every texture and prop the
specs name is there. It downloads the ambientCG (CC0) leak stains in
specs/grime.json into a cache folder, and each map's HDRI sky in specs/skies.json
into the map mod, which ships it. Then build_in_blender.py reads everything.

    python fetch_textures.py [--cache FOLDER]

A texture in specs/textures.json without "meters" gets its real size from
Poly Haven, so the map builder can lay it at true scale.
"""

import argparse
import io
import json
import pathlib
import sys
import urllib.request
import zipfile

import blueprint
import dressing
import grime

HERE = pathlib.Path(__file__).resolve().parent
SHARED = HERE.parents[1] / "base" / "true" / "assets"
CHOICES = HERE / "specs" / "textures.json"
API = "https://api.polyhaven.com"
AGENT = {"User-Agent": "TrueSandbox-map-tools"}


def fetch(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=AGENT), timeout=120) as answer:
        return answer.read()


def download_decal(asset, cache):
    """An ambientCG decal's color picture (white where it leaves the wall alone), into
    cache/decals/<asset>/."""
    folder = cache / "decals" / asset
    wanted = {"Color": folder / "color.jpg"}
    if all(target.exists() for target in wanted.values()):
        return folder
    print(f"  downloading {asset}")
    archive = zipfile.ZipFile(io.BytesIO(fetch(f"https://ambientcg.com/get?file={asset}_1K-JPG.zip")))
    folder.mkdir(parents=True, exist_ok=True)
    for member in archive.namelist():
        for kind, target in wanted.items():
            if member.endswith(f"_{kind}.jpg"):
                target.write_bytes(archive.read(member))
    return folder


def download_sky(map_id, choice):
    """A map's HDRI sky, into the map mod's assets/skies, where the game and the bake read it."""
    folder = HERE.parents[1] / "base" / blueprint.mod_of(map_id) / "assets" / "skies"
    url = json.loads(fetch(f"{API}/files/{choice['hdri']}"))["hdri"][choice["resolution"]]["hdr"]["url"]
    target = folder / url.rsplit("/", 1)[1]
    if not target.exists():
        folder.mkdir(parents=True, exist_ok=True)
        print(f"  downloading {target.name}")
        target.write_bytes(fetch(url))
    return target


def meters_of(asset):
    info = json.loads(fetch(f"{API}/info/{asset}"))
    width, height = info.get("dimensions", [2000, 2000])
    return round(max(width, height) / 1000.0, 3)


def missing_shared(choices):
    """Textures and props the specs name that base/true doesn't have."""
    textures = {choice["asset"] for map_id, surfaces in choices.items() if map_id != "about"
                for choice in surfaces.values()}
    missing = [f"texture {name}" for name in sorted(textures) if not (SHARED / "textures" / f"{name}.webp").exists()]
    props = set(dressing.every_model())
    for listing in ("props.json", "fixtures.json"):
        items = json.loads((HERE / "specs" / listing).read_text(encoding="utf-8"))
        props |= {item["asset"] for kind, item in items.items() if kind != "about" and "asset" in item}
    missing += [f"prop {name}" for name in sorted(props) if not (SHARED / "models" / f"{name}.glb").exists()]
    return missing


def main():
    options = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    options.add_argument("--cache", type=pathlib.Path, default=HERE / ".download_cache")
    arguments = options.parse_args()
    choices = json.loads(CHOICES.read_text(encoding="utf-8"))
    missing = missing_shared(choices)
    if missing:
        sys.exit("base/true has no " + ", ".join(missing) + ". Add them with tools/polyhaven/import_polyhaven.py.")
    for map_id, surfaces in choices.items():
        for choice in surfaces.values() if map_id != "about" else []:
            if "meters" not in choice:
                choice["meters"] = meters_of(choice["asset"])
    CHOICES.write_text(json.dumps(choices, indent=1) + "\n", encoding="utf-8", newline="\n")
    arguments.cache.mkdir(parents=True, exist_ok=True)
    skies = json.loads((HERE / "specs" / "skies.json").read_text(encoding="utf-8"))
    for map_id, choice in skies.items():
        if map_id != "about":
            print(f"skies.json: {map_id} <- {choice['hdri']}")
            download_sky(map_id, choice)
    for decal in grime.every_decal():
        print(f"grime.json: {decal}")
        download_decal(decal, arguments.cache)


main()
