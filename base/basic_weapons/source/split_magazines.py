"""Gives Basic Weapons' rifle and pistol a magazine of their own, a node named "magazine".

The guns are boxes, exported from basic_weapons.blend as one mesh each. A reload can only carry a
magazine that's its own node (Weapons.define's magazineNode, decision 0106), so this splits it off:

- rifle_basic: its magazine is already a box of its own, in front of the grip. It moves to a mesh
  of its own on a child node, "magazine".
- pistol_basic: its magazine sits inside the grip, so it had none. A slimmer box is added inside
  the grip, its base showing 8 mm below, on a child node, "magazine".

Each box is 24 corners (four a face, for flat faces) and 36 indices. A new box copies the grip's
corners, normals and texture coordinates, moved to its own size, so it looks like the rest.

Run from the repository, once after exporting the guns from Blender:
  python modding/base/basic_weapons/source/split_magazines.py
A gun that already has a magazine node is left as it is.
"""

import json
import struct
from pathlib import Path

MODELS = Path(__file__).parents[1] / "assets" / "models"
CORNERS = 24
INDICES = 36
FLOAT = 5126
UNSIGNED_SHORT = 5123
ARRAY_BUFFER = 34962
ELEMENT_ARRAY_BUFFER = 34963
MAGAZINE = "magazine"

# Each gun: the box that is its magazine, or the box to copy and where the new one goes (its
# lowest and highest corner, in the gun's own space: grip at the origin, barrel along -Z).
GUNS = {
    "rifle_basic.glb": {"box": 2},
    "pistol_basic.glb": {"copy": 1, "low": (-0.0105, -0.108, -0.013), "high": (0.0105, -0.005, 0.022)},
}


def read_glb(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    json_length = struct.unpack_from("<I", data, 12)[0]
    document = json.loads(data[20 : 20 + json_length])
    binary_start = 20 + json_length
    binary_length = struct.unpack_from("<I", data, binary_start)[0]
    return document, data[binary_start + 8 : binary_start + 8 + binary_length]


def accessor_values(document: dict, binary: bytes, index: int) -> list:
    accessor = document["accessors"][index]
    view = document["bufferViews"][accessor["bufferView"]]
    start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[accessor["type"]]
    kind = "H" if accessor["componentType"] == UNSIGNED_SHORT else "f"
    size = 2 if kind == "H" else 4
    stride = view.get("byteStride", width * size)
    values = []
    for item in range(accessor["count"]):
        found = struct.unpack_from(f"<{width}{kind}", binary, start + item * stride)
        values.append(found[0] if width == 1 else found)
    return values


def boxes_of(document: dict, binary: bytes) -> list[dict]:
    primitive = document["meshes"][0]["primitives"][0]
    attributes = primitive["attributes"]
    positions = accessor_values(document, binary, attributes["POSITION"])
    normals = accessor_values(document, binary, attributes["NORMAL"])
    uvs = accessor_values(document, binary, attributes["TEXCOORD_0"])
    indices = accessor_values(document, binary, primitive["indices"])
    boxes = []
    for box in range(len(positions) // CORNERS):
        first = box * CORNERS
        local = [index - first for index in indices[box * INDICES : (box + 1) * INDICES]]
        if any(index < 0 or index >= CORNERS for index in local):
            raise SystemExit(f"box {box}'s faces use corners of another box: not the boxes this expects")
        boxes.append({
            "positions": positions[first : first + CORNERS],
            "normals": normals[first : first + CORNERS],
            "uvs": uvs[first : first + CORNERS],
            "indices": local,
        })
    return boxes


def resized(box: dict, low: tuple, high: tuple) -> dict:
    """The box with each corner moved to the new box's matching corner."""
    old_low = [min(corner[axis] for corner in box["positions"]) for axis in range(3)]
    moved = [tuple(low[axis] if abs(corner[axis] - old_low[axis]) < 1e-6 else high[axis] for axis in range(3)) for corner in box["positions"]]
    return {**box, "positions": moved}


class Writer:
    """Builds the new binary chunk with its buffer views and accessors."""

    def __init__(self) -> None:
        self.binary = bytearray()
        self.views: list[dict] = []
        self.accessors: list[dict] = []

    def add(self, values: list, kind: str, accessor_type: str, target: int, bounds: bool = False) -> int:
        while len(self.binary) % 4:
            self.binary.append(0)
        start = len(self.binary)
        width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[accessor_type]
        for value in values:
            self.binary += struct.pack(f"<{width}{kind}", *(value if width > 1 else (value,)))
        self.views.append({"buffer": 0, "byteOffset": start, "byteLength": len(self.binary) - start, "target": target})
        accessor = {
            "bufferView": len(self.views) - 1,
            "componentType": UNSIGNED_SHORT if kind == "H" else FLOAT,
            "count": len(values),
            "type": accessor_type,
        }
        if bounds:
            accessor["min"] = [min(value[axis] for value in values) for axis in range(width)]
            accessor["max"] = [max(value[axis] for value in values) for axis in range(width)]
        self.accessors.append(accessor)
        return len(self.accessors) - 1

    def raw(self, data: bytes) -> int:
        """Bytes kept as they are, like a picture packed in the file: a buffer view of their own."""
        while len(self.binary) % 4:
            self.binary.append(0)
        start = len(self.binary)
        self.binary += data
        self.views.append({"buffer": 0, "byteOffset": start, "byteLength": len(data)})
        return len(self.views) - 1

    def mesh(self, name: str, boxes: list[dict], material: int) -> dict:
        positions, normals, uvs, indices = [], [], [], []
        for box in boxes:
            first = len(positions)
            positions += box["positions"]
            normals += box["normals"]
            uvs += box["uvs"]
            indices += [first + index for index in box["indices"]]
        attributes = {
            "POSITION": self.add(positions, "f", "VEC3", ARRAY_BUFFER, bounds=True),
            "NORMAL": self.add(normals, "f", "VEC3", ARRAY_BUFFER),
            "TEXCOORD_0": self.add(uvs, "f", "VEC2", ARRAY_BUFFER),
        }
        primitive = {"attributes": attributes, "indices": self.add(indices, "H", "SCALAR", ELEMENT_ARRAY_BUFFER), "material": material}
        return {"name": name, "primitives": [primitive]}


def write_glb(path: Path, document: dict, binary: bytes) -> None:
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    binary += b"\0" * (-len(binary) % 4)
    total = 12 + 8 + len(text) + 8 + len(binary)
    path.write_bytes(
        struct.pack("<III", 0x46546C67, 2, total)
        + struct.pack("<II", len(text), 0x4E4F534A) + text
        + struct.pack("<II", len(binary), 0x004E4942) + binary
    )


def split(file_name: str, plan: dict) -> None:
    path = MODELS / file_name
    document, binary = read_glb(path)
    if any(node.get("name") == MAGAZINE for node in document["nodes"]):
        print(f"{file_name} already has a magazine node")
        return
    boxes = boxes_of(document, binary)
    if "box" in plan:
        magazine = boxes.pop(plan["box"])
    else:
        magazine = resized(boxes[plan["copy"]], plan["low"], plan["high"])
    gun_name = document["nodes"][0]["name"]
    material = document["meshes"][0]["primitives"][0].get("material", 0)
    writer = Writer()
    meshes = [writer.mesh(gun_name, boxes, material), writer.mesh(MAGAZINE, [magazine], material)]
    # Pictures packed in the file (the brushed metal) come along as they are.
    for image in document.get("images", []):
        if "bufferView" in image:
            view = document["bufferViews"][image["bufferView"]]
            start = view.get("byteOffset", 0)
            image["bufferView"] = writer.raw(binary[start : start + view["byteLength"]])
    document["meshes"] = meshes
    document["nodes"] = [{"name": gun_name, "mesh": 0, "children": [1]}, {"name": MAGAZINE, "mesh": 1}]
    document["scenes"] = [{"name": document["scenes"][0].get("name", "Scene"), "nodes": [0]}]
    document["scene"] = 0
    document["accessors"] = writer.accessors
    document["bufferViews"] = writer.views
    document["buffers"] = [{"byteLength": len(writer.binary)}]
    write_glb(path, document, bytes(writer.binary))
    print(f"{file_name}: {len(boxes)} boxes and a magazine")


if __name__ == "__main__":
    for name, plan in GUNS.items():
        split(name, plan)
