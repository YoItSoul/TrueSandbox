"""Changes how dark a built map's grime is without building it again.

Grime isn't in the bake, so its strength can change after the fact: every grime picture in the
map's .glb drawn at one strength is redrawn at another (the darkness scales with it), and the
file is written back. Change specs/grime.json to match, so the next full build agrees.

    python retint_grime.py ../../base/traitor_foundry/assets/models/foundry.glb leak 4.5 3
"""

import argparse
import io
import json
import pathlib
import struct

from PIL import Image

JSON_CHUNK = 0x4E4F534A
BINARY_CHUNK = 0x004E4942


def read_glb(path):
    data = path.read_bytes()
    json_length = struct.unpack_from("<I", data, 12)[0]
    document = json.loads(data[20:20 + json_length])
    binary_start = 20 + json_length + 8
    binary_length = struct.unpack_from("<I", data, 20 + json_length)[0]
    return document, data[binary_start:binary_start + binary_length]


def write_glb(path, document, views):
    binary = bytearray()
    for index, view_bytes in enumerate(views):
        document["bufferViews"][index]["byteOffset"] = len(binary)
        document["bufferViews"][index]["byteLength"] = len(view_bytes)
        binary += view_bytes + b"\0" * (-len(view_bytes) % 4)
    document["buffers"][0]["byteLength"] = len(binary)
    text = json.dumps(document, separators=(",", ":")).encode("utf-8")
    text += b" " * (-len(text) % 4)
    total = 12 + 8 + len(text) + 8 + len(binary)
    header = struct.pack("<III", 0x46546C67, 2, total)
    path.write_bytes(header + struct.pack("<II", len(text), JSON_CHUNK) + text +
                     struct.pack("<II", len(binary), BINARY_CHUNK) + bytes(binary))


def retinted(picture_bytes, ratio):
    picture = Image.open(io.BytesIO(picture_bytes)).convert("RGB")
    lighter = picture.point(lambda value: round(255 - (255 - value) * ratio))
    out = io.BytesIO()
    lighter.save(out, "WEBP", quality=90)
    return out.getvalue()


def main():
    options = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    options.add_argument("glb", type=pathlib.Path)
    options.add_argument("kind", help="leak, edge, or oil")
    options.add_argument("old", type=float)
    options.add_argument("new", type=float)
    arguments = options.parse_args()
    document, binary = read_glb(arguments.glb)
    views = [binary[view.get("byteOffset", 0):view.get("byteOffset", 0) + view["byteLength"]] for view in document["bufferViews"]]
    changed = 0
    for image in document["images"]:
        name = image.get("name", "")
        if name.startswith(f"grime_{arguments.kind}_") and name.endswith(f"_{arguments.old:g}"):
            views[image["bufferView"]] = retinted(views[image["bufferView"]], arguments.new / arguments.old)
            image["name"] = name[: -len(f"{arguments.old:g}")] + f"{arguments.new:g}"
            changed += 1
    write_glb(arguments.glb, document, views)
    print(f"Redrew {changed} grime pictures in {arguments.glb.name}")


main()
