"""Swaps one picture inside a .glb model for another, like a cleaned-up copy.

Used to paint writing off a shared prop: save the model's picture, clean it in
any image editor, and put it back:

    python tools/polyhaven/replace_picture.py base/true/assets/models/cardboard_box.glb diff cleaned.png

The second argument is part of the picture's name in the model (diff, nor_gl,
arm). The new picture is stored as WebP, like the importer's, and the old one's
bytes are dropped.

A glTF texture names a WebP picture through the EXT_texture_webp extension;
the plain "source" is only for PNG and JPEG, and Godot can't read a WebP
picture named there. So every texture that used the old picture is moved to
the extension.
"""

import io
import json
import pathlib
import struct
import sys

from PIL import Image

GLB_MAGIC = 0x46546C67
JSON_CHUNK = 0x4E4F534A
BINARY_CHUNK = 0x004E4942
WEBP_QUALITY = 85
WEBP_EXTENSION = "EXT_texture_webp"


def read_glb(path):
    data = path.read_bytes()
    json_length = struct.unpack("<I", data[12:16])[0]
    document = json.loads(data[20:20 + json_length])
    binary_length = struct.unpack("<I", data[20 + json_length:24 + json_length])[0]
    binary = data[28 + json_length:28 + json_length + binary_length]
    return document, binary


def write_glb(path, document, binary):
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    binary += b"\0" * (-len(binary) % 4)
    total = 12 + 8 + len(text) + 8 + len(binary)
    path.write_bytes(struct.pack("<III", GLB_MAGIC, 2, total)
                     + struct.pack("<II", len(text), JSON_CHUNK) + text
                     + struct.pack("<II", len(binary), BINARY_CHUNK) + binary)


def view_bytes(binary, view):
    start = view.get("byteOffset", 0)
    return binary[start:start + view["byteLength"]]


def name_through_webp_extension(document, image_index):
    for texture in document.get("textures", []):
        if texture.get("source") == image_index:
            del texture["source"]
            texture.setdefault("extensions", {})[WEBP_EXTENSION] = {"source": image_index}
    used = document.setdefault("extensionsUsed", [])
    if WEBP_EXTENSION not in used:
        used.append(WEBP_EXTENSION)


def replace_picture(path, name_part, picture, lossless=False):
    document, binary = read_glb(path)
    images = document["images"]
    matches = [index for index, image in enumerate(images) if name_part in image.get("name", "")]
    if len(matches) != 1:
        names = ", ".join(image.get("name", "?") for image in images)
        sys.exit(f"{len(matches)} pictures match '{name_part}'; the model has: {names}")
    encoded = io.BytesIO()
    if lossless:
        picture.save(encoded, "WEBP", lossless=True)
    else:
        picture.save(encoded, "WEBP", quality=WEBP_QUALITY)
    # Every view's bytes again, in order, with the picture's swapped.
    swapped = images[matches[0]]["bufferView"]
    packed = bytearray()
    for index, view in enumerate(document["bufferViews"]):
        packed += b"\0" * (-len(packed) % 4)
        chunk = encoded.getvalue() if index == swapped else view_bytes(binary, view)
        view["byteOffset"] = len(packed)
        view["byteLength"] = len(chunk)
        packed += chunk
    images[matches[0]]["mimeType"] = "image/webp"
    name_through_webp_extension(document, matches[0])
    document["buffers"][0]["byteLength"] = len(packed) + (-len(packed) % 4)
    write_glb(path, document, bytes(packed))


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    path, name_part, picture = pathlib.Path(sys.argv[1]), sys.argv[2], Image.open(sys.argv[3])
    replace_picture(path, name_part, picture)
    print(f"Replaced the {name_part} picture in {path.name}")


if __name__ == "__main__":
    main()
