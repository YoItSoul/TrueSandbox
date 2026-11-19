"""Turns a Hammer map (.vmf, from Source games) into a True Sandbox map mod.

    python tools/trenchbroom/vmf_to_map.py my_map.vmf --out C:/mods

makes C:/mods/my_map/ with mod.toml, server/layout.luau, assets/models.toml, and
assets/maps/my_map.map in TrenchBroom's Valve 220 format, so you can open it there and keep
editing. It prints what came over, what each Source texture and model became, and what was left
out. Only convert maps you made or have the rights to: never Valve's or anyone else's.

Source measures in inches and the game in 32 units to the meter, so everything is scaled by
0.8128. Both put Z up and write brush faces and texture axes the same way, so brushes come over
as they are. Source keeps its textures and models in its own files, which the game can't read,
so faces and props get the closest shared `true` texture or model by name.

Options: --id and --name for the mod, --author, --scale (units per Source unit), --materials
(a file of "source text = texture" lines, checked before the built-in ones), and --force to
replace a mod folder made before.
"""

import argparse
import itertools
import json
import math
import pathlib
import re
import struct
import sys
import zlib
from collections import Counter
from dataclasses import dataclass, field

HERE = pathlib.Path(__file__).resolve().parent
BASE_MODS = HERE.parent.parent / "base"

UNITS_PER_METER = 32
SOURCE_SCALE = UNITS_PER_METER * 0.0254
# Most Source brush pictures are 512 pixels across. A face keeps the size its picture had in
# Hammer, as if it were that size.
SOURCE_PICTURE_SIZE = 512
# A Source spawn point stands on the floor; ours is the middle of a 64-unit box.
SPAWN_LIFT = 32
# Hammer's default lamp, 200, is an ordinary lamp in the game, 300.
LIGHT_PER_SOURCE_LIGHT = 1.5
MOST_LIGHT = 4800
MOST_RANGE = 2048
MOST_BRUSHES = 20000
MOST_FACES = 160000
MOST_FACES_IN_A_BRUSH = 128
MOST_LIGHTS = 256
# How far below a displacement's lowest point its solid part reaches, in Source units, and how
# thick an overhanging piece of one is.
DISPLACEMENT_DEPTH = 16
OVERHANG_THICKNESS = 4
SIDE_LENGTH = 64
FLAT = 0.05
ON_PLANE = 0.01
HUGE = 65536.0

GRID = "grid"
GRID_SIZE = 256
NODRAW = "true/nodraw"
CLIP = "true/clip"
TRIGGER = "true/trigger"
FALLBACK_PICTURE_SIZE = 1024

DRAWN, HIDDEN, TRIGGERED, WATER, HINT, DROP = "drawn", "hidden", "trigger", "water", "hint", "drop"
BRUSH, DISPLACED = "brush", "displaced"

TOOL_TEXTURES = {
    "toolsnodraw": (NODRAW, HIDDEN),
    "toolsskybox": (NODRAW, HIDDEN),
    "toolsskybox2d": (NODRAW, HIDDEN),
    "toolsblocklight": (NODRAW, HIDDEN),
    "toolsclip": (CLIP, HIDDEN),
    "toolsplayerclip": (CLIP, HIDDEN),
    "toolsinvisible": (CLIP, HIDDEN),
    "toolsblockbullets": (CLIP, HIDDEN),
    "toolsblock_los": (CLIP, HIDDEN),
    "toolstrigger": (TRIGGER, TRIGGERED),
    "toolsfog": (TRIGGER, TRIGGERED),
    "toolshint": ("", HINT),
    "toolsskip": ("", HINT),
    "toolsnpcclip": ("", DROP),
    "toolsareaportal": ("", DROP),
    "toolsoccluder": ("", DROP),
    "toolsinvisibleladder": ("", DROP),
    "toolsblack": ("true/rubber_floor", DRAWN),
}

TOOL_NOTES = {
    "toolsskybox": "Sky faces are left undrawn and stay solid, as in Source, so the game's own sky shows through.",
    "toolsnpcclip": "NPC clip brushes are left out: players walk through them in Source too.",
    "toolsinvisibleladder": "Ladders are left out: the game has no ladders to climb yet.",
    "toolsplayerclip": "Player clips are invisible walls that stop everything, not only players.",
}

# Words in a Source texture's name, and the shared texture they become. The first line whose
# words are all in the name wins, so the more particular ones come first.
MATERIAL_RULES = [
    (("fence",), "true/metal_grate"),
    (("chainlink",), "true/metal_grate"),
    (("glass",), CLIP),
    (("window",), CLIP),
    (("grass",), "true/grass"),
    (("sand",), "true/sand_01"),
    (("snow",), "true/snow_02"),
    (("gravel",), "true/gravel_road"),
    (("mud",), "true/mud_dry"),
    (("dirt",), "true/dirt"),
    (("soil",), "true/soil"),
    (("ground",), "true/ground_plain"),
    (("cliff",), "true/rock_face_03"),
    (("rock",), "true/rock_face_03"),
    (("cobble",), "true/cobblestone_floor_04"),
    (("asphalt",), "true/asphalt_02"),
    (("road",), "true/asphalt_02"),
    (("street",), "true/asphalt_02"),
    (("brick",), "true/red_brick"),
    (("marble",), "true/marble_01"),
    (("stone",), "true/stone_wall"),
    (("carpet",), "true/carpet_beige"),
    (("ceiling", "tile"), "true/ceiling_tiles"),
    (("tile",), "true/interior_tiles"),
    (("plaster",), "true/grey_plaster"),
    (("stucco",), "true/grey_plaster"),
    (("wood", "floor"), "true/wood_floor"),
    (("plywood",), "true/plywood"),
    (("wood",), "true/wood_planks"),
    (("plank",), "true/wood_planks"),
    (("rust",), "true/rusty_metal_02"),
    (("corrugated",), "true/corrugated_iron"),
    (("grate",), "true/metal_grate"),
    (("metal",), "true/metal_plate"),
    (("steel",), "true/metal_plate"),
    (("concrete", "floor"), "true/concrete_floor_02"),
    (("concrete", "wall"), "true/concrete_wall_003"),
    (("concrete",), "true/concrete"),
    (("cement",), "true/concrete"),
    (("roof",), "true/roof_slates_03"),
    (("floor",), "true/concrete_floor_02"),
    (("wall",), "true/plastered_wall"),
]

# Words in a Source model's file name, and the shared model it becomes. First match wins.
PROP_RULES = [
    ("explosive", "true:barrel_red"),
    ("oildrum", "true:oil_drum"),
    ("barrel", "true:oil_drum"),
    ("milk", "true:milk_crate"),
    ("plastic_crate", "true:plastic_crate"),
    ("plasticcrate", "true:plastic_crate"),
    ("crate", "crates:crate_small"),
    ("cardboard", "true:cardboard_box"),
    ("box", "true:cardboard_box"),
    ("bucket", "true:wooden_bucket"),
    ("armchair", "true:armchair_classic"),
    ("couch", "true:armchair_classic"),
    ("sofa", "true:armchair_classic"),
    ("stool", "true:bar_stool"),
    ("chair", "true:plastic_chair"),
    ("desk", "true:office_desk"),
    ("table", "true:round_table"),
    ("shel", "true:shelf_tall"),
    ("cabinet", "true:drawer_cabinet"),
    ("drawer", "true:drawer_cabinet"),
    ("dresser", "true:drawer_cabinet"),
    ("nightstand", "true:nightstand"),
    ("tire", "true:old_tyre"),
    ("tyre", "true:old_tyre"),
    ("trash", "true:trash_cans"),
    ("garbage", "true:trash_cans"),
    ("gascan", "true:jerrycan"),
    ("gas_can", "true:jerrycan"),
    ("jerrycan", "true:jerrycan"),
    ("bottle", "true:wine_bottle_green"),
    ("vase", "true:white_vase"),
    ("plant", "true:potted_plant"),
    ("ladder", "true:ladder"),
    ("barricade", "true:road_barrier"),
    ("barrier", "true:road_barrier"),
    ("handtruck", "true:hand_truck"),
    ("dolly", "true:hand_truck"),
    ("cart", "true:storage_cart"),
    ("chest", "true:wooden_chest"),
    ("stove", "true:barrel_stove"),
    ("aircon", "true:aircon_units"),
    ("lamp", "true:desk_lamp"),
    ("car0", "true:covered_car"),
    ("hatchback", "true:covered_car"),
    ("sedan", "true:covered_car"),
]

SPAWN_TEAMS = {
    "info_player_start": None,
    "info_player_deathmatch": None,
    "info_player_counterterrorist": "Blue",
    "info_player_combine": "Blue",
    "info_player_terrorist": "Red",
    "info_player_rebel": "Red",
}
TF2_TEAMS = {"2": "Red", "3": "Blue"}
PROP_CLASSES = {
    "prop_static", "prop_dynamic", "prop_dynamic_override", "prop_physics", "prop_physics_override",
    "prop_physics_multiplayer", "prop_ragdoll", "prop_door_rotating",
}
PISTOL_WORDS = ("pistol", "357", "deagle", "glock", "usp", "p228", "fiveseven", "elite", "revolver")
STILL_BRUSHES = {"func_detail", "func_wall", "func_wall_toggle", "func_lod", "func_brush"}
OPEN_BRUSHES = {"func_illusionary", "func_door", "func_door_rotating"}
MOVING_BRUSHES = {
    "func_movelinear", "func_rotating", "func_tracktrain", "func_train", "func_tanktrain",
    "func_button", "func_rot_button", "momentary_rot_button", "func_breakable",
    "func_breakable_surf", "func_physbox", "func_physbox_multiplayer", "func_pushable",
    "func_conveyor", "func_plat", "func_platrot", "func_water_analog", "func_reflective_glass",
    "func_monitor", "func_guntarget",
}
ZONE_BRUSHES = {
    "func_buyzone", "func_bomb_target", "func_hostage_rescue", "func_nobuild", "func_respawnroom",
    "func_regenerate", "func_capturezone",
}
LEFT_OUT_BRUSHES = {
    "func_areaportal", "func_areaportalwindow", "func_occluder", "func_viscluster",
    "func_clip_vphysics", "func_vehicleclip", "func_ladder", "func_dustmotes", "func_dustcloud",
    "func_smokevolume", "func_precipitation", "func_fish_pool",
}
LEFT_OUT_POINTS = {
    "env_cubemap", "info_lighting", "info_overlay", "info_overlay_accessor", "infodecal",
    "info_no_dynamic_shadow", "info_node", "info_node_air", "info_node_climb", "info_node_hint",
    "info_node_link", "info_node_link_controller", "info_hint", "info_ladder_dismount",
}
LEFT_OUT_NOTES = {
    "func_instance": "Instances aren't brought over: collapse them in Hammer first (Instancing > Collapse > All).",
    "sky_camera": "The 3D skybox isn't brought over: its small room comes over as ordinary brushes where it was built.",
    "info_overlay": "Overlays and decals are left out: the game has no picture of them.",
    "infodecal": "Overlays and decals are left out: the game has no picture of them.",
    "prop_door_rotating": "Doors (prop_door_rotating) come over as source_prop markers: put door markers in TrenchBroom where you want the doors mod's doors.",
}


class VmfError(Exception):
    pass


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def mul(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def unit(a):
    size = math.sqrt(dot(a, a))
    return mul(a, 1.0 / size) if size > 1e-12 else (0.0, 0.0, 0.0)


def lerp(a, b, share):
    return add(a, mul(sub(b, a), share))


NUMBER = re.compile(r"[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?")


def numbers(text):
    return [float(found) for found in NUMBER.findall(text)]


def vector(text, fallback=(0.0, 0.0, 0.0)):
    values = numbers(text)
    return (values[0], values[1], values[2]) if len(values) >= 3 else fallback


# ----------------------------------------------------------------------------------------------
# Reading the .vmf: KeyValues text, blocks of "key" "value" lines and named blocks in braces.
# ----------------------------------------------------------------------------------------------

TOKENS = re.compile(r'"([^"]*)"|//[^\n]*|([{}])|([^\s{}"]+)')


@dataclass
class Block:
    name: str
    pairs: list = field(default_factory=list)
    blocks: list = field(default_factory=list)

    def get(self, key, fallback=""):
        key = key.lower()
        for name, value in reversed(self.pairs):
            if name.lower() == key:
                return value
        return fallback

    def children(self, name):
        return [block for block in self.blocks if block.name.lower() == name]

    def child(self, name):
        found = self.children(name)
        return found[0] if found else None


def read_vmf(text):
    root = Block("")
    stack = [root]
    word = None
    for match in TOKENS.finditer(text):
        quoted, brace, bare = match.groups()
        if quoted is None and brace is None and bare is None:
            continue
        if brace == "{":
            if word is None:
                raise VmfError(problem_at(text, match.start(), "A block has no name"))
            block = Block(word)
            stack[-1].blocks.append(block)
            stack.append(block)
            word = None
        elif brace == "}":
            if word is not None or len(stack) == 1:
                raise VmfError(problem_at(text, match.start(), "A } doesn't close anything"))
            stack.pop()
        elif word is None:
            word = quoted if quoted is not None else bare
        else:
            stack[-1].pairs.append((word, quoted if quoted is not None else bare))
            word = None
    if len(stack) != 1 or word is not None:
        raise VmfError("The file ends inside a block: it may have been cut short.")
    return root


def problem_at(text, position, what):
    return f"{what} near line {text.count(chr(10), 0, position) + 1}. Is this a .vmf saved by Hammer?"


def with_hidden(block, name):
    found = block.children(name)
    for hidden in block.children("hidden"):
        found += hidden.children(name)
    return found


@dataclass
class TextureAxis:
    vector: tuple
    offset: float
    scale: float


@dataclass
class Side:
    points: tuple
    material: str
    u: TextureAxis
    v: TextureAxis
    rotation: float
    displacement: Block = None


def axis_of(text):
    values = numbers(text)
    if len(values) < 5:
        raise VmfError(f'A texture axis "{text}" should be [x y z offset] scale.')
    return TextureAxis((values[0], values[1], values[2]), values[3], values[4] or 0.25)


def side_of(block):
    values = numbers(block.get("plane"))
    if len(values) != 9:
        raise VmfError(f'A plane "{block.get("plane")}" should be three points.')
    points = (tuple(values[0:3]), tuple(values[3:6]), tuple(values[6:9]))
    return Side(points, block.get("material", "tools/toolsnodraw"), axis_of(block.get("uaxis")),
                axis_of(block.get("vaxis")), float(block.get("rotation", "0") or 0),
                block.child("dispinfo"))


# ----------------------------------------------------------------------------------------------
# Brush shapes: the same reading of a face's three points as the game's (map_brushes.cpp).
# ----------------------------------------------------------------------------------------------

def plane_of(points):
    normal = unit(cross(sub(points[2], points[0]), sub(points[1], points[0])))
    return normal, dot(normal, points[0])


def clip(polygon, normal, distance):
    kept = []
    for index, here in enumerate(polygon):
        after = polygon[(index + 1) % len(polygon)]
        here_side = dot(normal, here) - distance
        after_side = dot(normal, after) - distance
        if here_side <= ON_PLANE:
            kept.append(here)
        if (here_side < -ON_PLANE and after_side > ON_PLANE) or (here_side > ON_PLANE and after_side < -ON_PLANE):
            kept.append(lerp(here, after, here_side / (here_side - after_side)))
    return kept


def face_polygons(planes):
    polygons = []
    for index, (normal, distance) in enumerate(planes):
        helper = (0.0, 0.0, 1.0) if abs(normal[2]) < 0.9 else (1.0, 0.0, 0.0)
        across = mul(unit(cross(normal, helper)), HUGE)
        up = mul(unit(cross(normal, across)), HUGE)
        center = mul(normal, distance)
        polygon = [sub(sub(center, across), up), add(sub(center, across), up),
                   add(add(center, across), up), sub(add(center, across), up)]
        for other, (other_normal, other_distance) in enumerate(planes):
            if other != index and len(polygon) >= 3:
                polygon = clip(polygon, other_normal, other_distance)
        polygons.append(polygon)
    return polygons


def corners_of(polygon):
    corners = []
    for point in polygon:
        if all(dot(sub(point, kept), sub(point, kept)) > ON_PLANE * ON_PLANE for kept in corners):
            corners.append(point)
    return corners


def turning(polygon):
    """The polygon's normal, pointing the way its corners turn anticlockwise (Newell's method)."""
    total = (0.0, 0.0, 0.0)
    for index, here in enumerate(polygon):
        total = add(total, cross(here, polygon[(index + 1) % len(polygon)]))
    return total


def is_whole(faces):
    planes = [plane_of(face.points) for face in faces]
    return sum(len(corners_of(polygon)) >= 3 for polygon in face_polygons(planes)) >= 4


def plane_points(normal, point):
    """Three points on a plane, in the order that makes the game read `normal` as its outside."""
    helper = (0.0, 0.0, 1.0) if abs(normal[2]) < 0.9 else (1.0, 0.0, 0.0)
    along = mul(unit(cross(normal, helper)), SIDE_LENGTH)
    return point, add(point, cross(normal, along)), add(point, along)


def paraxial(normal):
    x, y, z = (abs(value) for value in normal)
    if z >= x and z >= y:
        return (1.0, 0.0, 0.0), (0.0, -1.0, 0.0)
    return ((0.0, 1.0, 0.0), (0.0, 0.0, -1.0)) if x >= y else ((1.0, 0.0, 0.0), (0.0, 0.0, -1.0))


# ----------------------------------------------------------------------------------------------
# Picture and model sizes, read from the base mods' own files.
# ----------------------------------------------------------------------------------------------

def picture_size(path):
    data = path.read_bytes()[:65536]
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return struct.unpack_from(">II", data, 16)
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        kind = data[12:16]
        if kind == b"VP8 ":
            width, height = struct.unpack_from("<HH", data, 26)
            return width & 0x3FFF, height & 0x3FFF
        if kind == b"VP8L":
            bits = int.from_bytes(data[21:25], "little")
            return (bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1
        if kind == b"VP8X":
            return int.from_bytes(data[24:27], "little") + 1, int.from_bytes(data[27:30], "little") + 1
    if data[:2] == b"\xff\xd8":
        index = 2
        while index + 9 < len(data) and data[index] == 0xFF:
            marker = data[index + 1]
            length = struct.unpack_from(">H", data, index + 2)[0]
            if 0xC0 <= marker <= 0xCF and marker not in (0xC4, 0xC8, 0xCC):
                height, width = struct.unpack_from(">HH", data, index + 5)
                return width, height
            index += 2 + length
    return None


def node_matrix(node):
    if "matrix" in node:
        m = node["matrix"]
        return [[m[0], m[4], m[8], m[12]], [m[1], m[5], m[9], m[13]], [m[2], m[6], m[10], m[14]]]
    x, y, z, w = node.get("rotation", [0.0, 0.0, 0.0, 1.0])
    sx, sy, sz = node.get("scale", [1.0, 1.0, 1.0])
    tx, ty, tz = node.get("translation", [0.0, 0.0, 0.0])
    turn = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
            [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
            [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    return [[turn[row][0] * sx, turn[row][1] * sy, turn[row][2] * sz, (tx, ty, tz)[row]] for row in range(3)]


def combined(outer, inner):
    return [[sum(outer[row][k] * inner[k][column] for k in range(3)) + (outer[row][3] if column == 3 else 0.0)
             for column in range(4)] for row in range(3)]


def glb_lowest(path):
    """How far below its origin a .glb model reaches, in meters, or None if it can't be read."""
    data = path.read_bytes()
    if data[:4] != b"glTF" or struct.unpack_from("<I", data, 16)[0] != 0x4E4F534A:
        return None
    length = struct.unpack_from("<I", data, 12)[0]
    gltf = json.loads(data[20:20 + length])
    lowest = math.inf
    pending = [(index, [[1.0, 0, 0, 0], [0, 1.0, 0, 0], [0, 0, 1.0, 0]])
               for index in gltf["scenes"][gltf.get("scene", 0)]["nodes"]]
    while pending:
        index, parent = pending.pop()
        node = gltf["nodes"][index]
        matrix = combined(parent, node_matrix(node))
        for primitive in gltf["meshes"][node["mesh"]]["primitives"] if "mesh" in node else []:
            accessor = gltf["accessors"][primitive["attributes"]["POSITION"]]
            for corner in itertools.product(*zip(accessor["min"], accessor["max"])):
                lowest = min(lowest, sum(matrix[1][k] * corner[k] for k in range(3)) + matrix[1][3])
        pending += [(child, matrix) for child in node.get("children", [])]
    return -lowest if lowest < math.inf else None


def model_files(models_toml):
    files, name = {}, None
    for line in models_toml.read_text(encoding="utf-8").splitlines():
        found = re.match(r'\s*(name|file)\s*=\s*"([^"]*)"', line)
        if line.strip() == "[[model]]":
            name = None
        elif found and found.group(1) == "name":
            name = found.group(2)
        elif found and name is not None:
            files[name] = found.group(2)
    return files


# ----------------------------------------------------------------------------------------------
# What each Source texture and model becomes.
# ----------------------------------------------------------------------------------------------

@dataclass(frozen=True)
class Surface:
    texture: str
    role: str


def plain_material(material):
    name = material.lower().replace("\\", "/")
    name = re.sub(r"^maps/[^/]+/", "", name)
    name = re.sub(r"_wvt_patch$", "", name)
    return re.sub(r"(_-?\d+){3}$", "", name)


def is_water(name):
    last = name.rsplit("/", 1)[-1]
    return (last.startswith("water") or "_water" in last) and "tower" not in last


def role_of(texture):
    last = texture.rsplit("/", 1)[-1]
    if last in ("nodraw", "clip", "skip", "caulk"):
        return HIDDEN
    return TRIGGERED if last == "trigger" else DRAWN


class Textures:
    def __init__(self, base_mods, overrides, report):
        self.base_mods = base_mods
        self.overrides = overrides
        self.report = report
        self.sizes = {GRID: (GRID_SIZE, GRID_SIZE)}

    def surface(self, material):
        name = plain_material(material)
        for pattern, texture in self.overrides:
            if pattern in name:
                return Surface(texture, role_of(texture))
        if name.startswith("tools/"):
            tool = name[len("tools/"):]
            if tool in TOOL_NOTES:
                self.report.note(TOOL_NOTES[tool])
            if tool in TOOL_TEXTURES:
                return Surface(*TOOL_TEXTURES[tool])
            self.report.note(f"Other tool textures, like {name}, became {NODRAW}: solid, not drawn.")
            return Surface(NODRAW, HIDDEN)
        if is_water(name):
            return Surface("", WATER)
        for words, texture in MATERIAL_RULES:
            if all(word in name for word in words):
                if texture == CLIP:
                    self.report.note("There's no see-through glass picture yet, so glass became invisible, solid panes (true/clip).")
                return Surface(texture, role_of(texture))
        return Surface(GRID, DRAWN)

    def size(self, texture):
        if texture not in self.sizes:
            mod, _, name = texture.partition("/")
            found = None
            for kind in (".png", ".webp", ".jpg", ".jpeg"):
                path = self.base_mods / mod / "assets" / "textures" / (name + kind)
                if path.is_file():
                    found = picture_size(path)
                    break
            if not found:
                self.report.note(f"No picture for {texture} was found in {self.base_mods}, so its size is taken as {FALLBACK_PICTURE_SIZE}.")
            self.sizes[texture] = found or (FALLBACK_PICTURE_SIZE, FALLBACK_PICTURE_SIZE)
        return self.sizes[texture]


class Models:
    def __init__(self, base_mods):
        self.base_mods = base_mods
        self.lifts = {}

    def lift(self, model):
        """How far to raise a model whose origin is its middle so it stands where Source's stood."""
        if model not in self.lifts:
            mod, _, name = model.partition(":")
            listed = self.base_mods / mod / "assets" / "models.toml"
            files = model_files(listed) if listed.is_file() else {}
            path = self.base_mods / mod / "assets" / files.get(name, "")
            lowest = glb_lowest(path) if name in files and path.is_file() else None
            self.lifts[model] = (lowest or 0.0) * UNITS_PER_METER
        return self.lifts[model]


def prop_for(model_path):
    name = model_path.lower().replace("\\", "/").rsplit("/", 1)[-1].removesuffix(".mdl")
    for word, model in PROP_RULES:
        if word in name:
            return model
    return None


# ----------------------------------------------------------------------------------------------
# The map being made: entities with keys and brushes, in the game's units.
# ----------------------------------------------------------------------------------------------

@dataclass
class MapFace:
    points: tuple
    texture: str
    u: TextureAxis
    v: TextureAxis
    rotation: float = 0.0


@dataclass
class MapEntity:
    keys: dict
    brushes: list = field(default_factory=list)


class Report:
    def __init__(self):
        self.counts = Counter()
        self.left_out = Counter()
        self.textures = {}
        self.props = Counter()
        self.unmatched = Counter()
        self.notes = []

    def note(self, text):
        if text not in self.notes:
            self.notes.append(text)

    def texture(self, material, texture):
        name = plain_material(material)
        kept = self.textures.setdefault(name, [texture, 0])
        kept[1] += 1


class Conversion:
    def __init__(self, base_mods=BASE_MODS, overrides=(), scale=SOURCE_SCALE):
        self.report = Report()
        self.textures = Textures(base_mods, list(overrides), self.report)
        self.models = Models(base_mods)
        self.scale = scale
        self.world = MapEntity({"classname": "worldspawn", "mapversion": "220"})
        self.entities = []
        self.dependencies = set()

    def point(self, text):
        return mul(vector(text), self.scale)

    def face(self, points, texture, u, v, rotation=0.0):
        """A face from Source units, its texture axes changed to keep the texture's size."""
        width, height = self.textures.size(texture)
        across, down = width / SOURCE_PICTURE_SIZE, height / SOURCE_PICTURE_SIZE
        return MapFace(tuple(mul(point, self.scale) for point in points), texture,
                       TextureAxis(u.vector, u.offset * across, u.scale * self.scale / across),
                       TextureAxis(v.vector, v.offset * down, v.scale * self.scale / down), rotation)

    def plain_face(self, points, texture):
        u, v = paraxial(plane_of(points)[0])
        return self.face(points, texture, TextureAxis(u, 0.0, 0.25), TextureAxis(v, 0.0, 0.25))

    # ------------------------------------------------------------------------------------------
    # Brushes
    # ------------------------------------------------------------------------------------------

    def solid(self, block, as_zone=False):
        """The brushes a Source solid becomes, and what they are: BRUSH, WATER, or DISPLACED."""
        try:
            sides = [side_of(side) for side in block.children("side")]
        except VmfError as problem:
            self.report.left_out[f"broken brushes ({problem})"] += 1
            return [], BRUSH
        if as_zone:
            faces = [self.face(side.points, TRIGGER, side.u, side.v, side.rotation) for side in sides]
            return ([faces] if self.checked(faces) else []), BRUSH
        surfaces = [self.textures.surface(side.material) for side in sides]
        if any(side.displacement for side in sides):
            return self.displacements(sides, surfaces), DISPLACED
        roles = {surface.role for surface in surfaces}
        if DROP in roles or roles <= {HINT}:
            self.report.left_out["hint, area portal, and occluder brushes"] += 1
            return [], BRUSH
        faces = []
        for side, surface in zip(sides, surfaces):
            texture = NODRAW if surface.role in (HINT, WATER) else surface.texture
            self.report.texture(side.material, "water" if surface.role == WATER else texture)
            faces.append(self.face(side.points, texture, side.u, side.v, side.rotation))
        if not self.checked(faces):
            return [], BRUSH
        return [faces], WATER if WATER in roles else BRUSH

    def checked(self, faces):
        if len(faces) > MOST_FACES_IN_A_BRUSH or not is_whole(faces):
            self.report.left_out["broken brushes (the game would skip them too)"] += 1
            return False
        return True

    def displacements(self, sides, surfaces):
        planes = [plane_of(side.points) for side in sides]
        polygons = face_polygons(planes)
        brushes = []
        for side, surface, polygon, plane in zip(sides, surfaces, polygons, planes):
            if side.displacement is None:
                continue
            made = self.displacement(side, surface, corners_of(polygon), plane[0])
            if made:
                self.report.counts["displacements"] += 1
                self.report.texture(side.material, surface.texture)
                brushes += made
        return brushes

    def displacement(self, side, surface, corners, normal):
        info = side.displacement
        power = int(float(info.get("power", "0") or 0))
        if len(corners) != 4 or power not in (2, 3, 4):
            self.report.left_out["displacements on faces without four corners"] += 1
            return []
        start = vector(info.get("startposition"), corners[0])
        rows = grid_of(info, 2 ** power + 1, displacement_corners(corners, normal, start), normal)
        texture = surface.texture if surface.role == DRAWN else NODRAW
        outline = [rows[0][0], rows[-1][0], rows[-1][-1], rows[0][-1]]
        facing = unit(turning(outline))
        if all(abs(dot(sub(point, outline[0]), facing)) < FLAT for row in rows for point in row):
            pieces = [outline]
        else:
            pieces = triangles_of(rows)
            self.report.note("Displacements come in as many small, flat-shaded brushes (a blend of two textures keeps the first).")
        bottom = min(dot(point, normal) for row in rows for point in row) - DISPLACEMENT_DEPTH
        brushes = []
        for piece in pieces:
            faces = self.piece(piece, normal, bottom, side, texture)
            if faces and self.checked(faces):
                brushes.append(faces)
        return brushes

    def piece(self, piece, normal, bottom, side, texture):
        """One brush under one piece of a displacement: its top is the piece, the rest nodraw."""
        facing = turning(piece)
        if dot(facing, normal) < 0:
            piece, facing = piece[::-1], mul(facing, -1)
        if dot(facing, facing) < 1e-6:
            return None
        facing = unit(facing)
        if dot(facing, normal) > 0.1:
            along = normal
            floor = sub(piece[0], mul(along, dot(piece[0], along) - bottom))
        else:
            along = facing
            floor = sub(piece[0], mul(along, OVERHANG_THICKNESS))
        faces = [self.face((piece[0], piece[2], piece[1]), texture, side.u, side.v, side.rotation)]
        for here, after in zip(piece, piece[1:] + piece[:1]):
            faces.append(self.plain_face((here, after, sub(here, mul(along, SIDE_LENGTH))), NODRAW))
        faces.append(self.plain_face(plane_points(mul(along, -1), floor), NODRAW))
        return faces

    # ------------------------------------------------------------------------------------------
    # Entities
    # ------------------------------------------------------------------------------------------

    def convert(self, root):
        world = root.child("world")
        if world is None:
            raise VmfError("There's no world block: is this a .vmf saved by Hammer?")
        for block in with_hidden(world, "solid"):
            self.add_world_solid(block, self.world)
        for block in with_hidden(root, "entity"):
            if with_hidden(block, "solid"):
                self.brush_entity(block)
            else:
                self.point_entity(block)
        sky = world.get("skyname")
        if sky:
            self.report.note(f"The map's sky ({sky}) is Source's; the map uses the game's own sky.")

    def add_world_solid(self, block, entity):
        brushes, kind = self.solid(block)
        if not brushes:
            return
        if kind == WATER:
            self.entities.append(MapEntity({"classname": "water"}, brushes))
            self.report.counts["water"] += 1
        elif kind == DISPLACED:
            self.entities.append(MapEntity({"classname": "func_detail"}, brushes))
            self.report.counts["displacement brushes"] += len(brushes)
        else:
            entity.brushes += brushes
            self.report.counts["brushes"] += len(brushes)

    def brush_entity(self, block):
        kind = block.get("classname").lower()
        solids = with_hidden(block, "solid")
        if kind in LEFT_OUT_BRUSHES:
            self.report.left_out[kind] += 1
            return
        if kind.startswith("trigger_") or kind in ZONE_BRUSHES:
            keys = {"classname": "zone", "name": block.get("targetname") or kind, "source_class": kind}
            keys.update(self.other_keys(block, ("targetname",)))
            zone = MapEntity(keys)
            for solid in solids:
                zone.brushes += self.solid(solid, as_zone=True)[0]
            if zone.brushes:
                self.entities.append(zone)
                self.report.counts["zones"] += 1
            return
        if kind in OPEN_BRUSHES or (kind == "func_brush" and block.get("solidity") == "1"):
            classname = "func_illusionary"
            if kind != "func_illusionary":
                self.report.note("Doors made of brushes (func_door) are seen but not solid, so doorways stay open.")
        else:
            classname = "func_detail"
            if kind in MOVING_BRUSHES:
                self.report.note("Moving and breakable brushes (like func_movelinear, func_breakable) stand still and solid.")
            elif kind not in STILL_BRUSHES:
                self.report.note(f"{kind} isn't known here, so it came over as still, solid brushes.")
        entity = MapEntity({"classname": classname} | ({"source_class": kind} if kind != classname else {}))
        for solid in solids:
            self.add_world_solid(solid, entity)
        if entity.brushes:
            self.entities.append(entity)
        self.report.counts[f"{kind} entities"] += 1

    def point_entity(self, block):
        kind = block.get("classname").lower()
        if kind in ("light", "light_spot", "light_environment"):
            self.light(block, kind)
        elif kind in SPAWN_TEAMS or kind == "info_player_teamspawn":
            self.spawn(block, kind)
        elif kind in PROP_CLASSES:
            self.prop(block, kind)
        elif kind.startswith("weapon_"):
            weapon = "secondary" if any(word in kind for word in PISTOL_WORDS) else "any"
            self.marker("weapon_spot", block, {"weapon": weapon, "chance": "100"})
            self.report.counts["weapon spots"] += 1
        elif kind.startswith("item_ammo") or kind.startswith("item_box_"):
            self.marker("ammo_spot", block, {"chance": "100"})
            self.report.counts["ammo spots"] += 1
        elif kind in LEFT_OUT_POINTS or kind in LEFT_OUT_NOTES or kind.startswith("func_instance"):
            self.report.left_out[kind] += 1
            if kind in LEFT_OUT_NOTES:
                self.report.note(LEFT_OUT_NOTES[kind])
        else:
            keys = {"classname": kind, "origin": self.origin(block)}
            if block.get("angles"):
                keys["angle"] = number_text(vector(block.get("angles"))[1])
            keys.update(self.other_keys(block))
            self.entities.append(MapEntity(keys))
            self.report.counts["other markers"] += 1

    def origin(self, block, lift=0.0):
        return points_text(add(self.point(block.get("origin")), (0.0, 0.0, lift)))

    def other_keys(self, block, skipped=()):
        left_out = {"id", "classname", "origin", *skipped}
        keys = {}
        for key, value in block.pairs:
            if key.lower() not in left_out:
                keys[key] = value
        return keys

    def marker(self, classname, block, keys, lift=0.0):
        made = {"classname": classname, "origin": self.origin(block, lift)}
        made["angle"] = number_text(yaw_of(block))
        made.update(keys)
        self.entities.append(MapEntity(made))

    def light(self, block, kind):
        color, brightness = source_light(block.get("_light", "255 255 255 200"))
        keys = {"classname": {"light": "light", "light_spot": "light_spot", "light_environment": "light_sun"}[kind]}
        if kind != "light_environment":
            keys["origin"] = self.origin(block)
        keys["light"] = number_text(min(max(brightness, 0.0) * LIGHT_PER_SOURCE_LIGHT, MOST_LIGHT), 0)
        if block.get("targetname") or block.get("style", "0") not in ("", "0"):
            self.report.note("Lamps that switched or flickered in Source (a name or a style) are steady lamps.")
        keys["_color"] = " ".join(number_text(channel, 0) for channel in color)
        reach = float(block.get("_zero_percent_distance", "0") or 0) or float(block.get("_distance", "0") or 0)
        if reach > 0 and kind != "light_environment":
            keys["range"] = number_text(min(reach * self.scale, MOST_RANGE), 0)
        if kind != "light":
            keys["angles"] = f"{number_text(pitch_of(block))} {number_text(yaw_of(block))} 0"
        if kind == "light_spot":
            cone = float(block.get("_cone", "45") or 45)
            keys["_cone"] = number_text(min(max(cone, 1.0), 89.0))
        self.entities.append(MapEntity(keys))
        self.report.counts[{"light": "lamps", "light_spot": "spotlights", "light_environment": "suns"}[kind]] += 1

    def spawn(self, block, kind):
        team = TF2_TEAMS.get(block.get("TeamNum")) if kind == "info_player_teamspawn" else SPAWN_TEAMS[kind]
        if team:
            self.marker("info_team_spawn", block, {"team": team}, SPAWN_LIFT)
            self.report.counts["team spawns"] += 1
        else:
            self.marker("info_player_start", block, {}, SPAWN_LIFT)
            self.report.counts["spawns"] += 1

    def prop(self, block, kind):
        source_model = block.get("model")
        model = None if kind in ("prop_ragdoll", "prop_door_rotating") else prop_for(source_model)
        angles = vector(block.get("angles"))
        if abs(angles[0]) > 1 or abs(angles[2]) > 1:
            self.report.note("Props only turn around the up axis in the game, so tilted ones stand upright.")
        if kind in LEFT_OUT_NOTES:
            self.report.note(LEFT_OUT_NOTES[kind])
        if model is None:
            self.marker("source_prop", block, {"source_class": kind, "source_model": source_model})
            self.report.unmatched[source_model] += 1
            return
        moves = kind.startswith("prop_physics") and not int(block.get("spawnflags", "0") or 0) & 8
        self.marker("prop", block, {"model": model, "frozen": "0" if moves else "1"}, self.models.lift(model))
        self.report.props[(source_model, model)] += 1
        mod = model.split(":", 1)[0]
        if mod != "true":
            self.dependencies.add(mod)

    def map_text(self, source_name):
        lines = ["// Game: TrueSandbox", "// Format: Valve", f"// Made by vmf_to_map.py from {source_name}"]
        for index, entity in enumerate([self.world, *self.entities]):
            lines.append(f"// entity {index}")
            lines.append("{")
            lines += [f'"{key}" "{value}"' for key, value in entity.keys.items()]
            for brush_index, brush in enumerate(entity.brushes):
                lines += [f"// brush {brush_index}", "{", *(face_text(face) for face in brush), "}"]
            lines.append("}")
        return "\n".join(lines) + "\n"


def grid_of(info, size, corners, normal):
    """The displacement's points, row by row: rows go from its first corner to its second, and
    each row from the first corner's side to the fourth's, the way Hammer and vbsp lay them out."""
    normals = rows_of(info.child("normals"), size, 3)
    distances = rows_of(info.child("distances"), size, 1)
    offsets = rows_of(info.child("offsets"), size, 3)
    lift = mul(normal, float(info.get("elevation", "0") or 0))
    rows = []
    for row in range(size):
        start = lerp(corners[0], corners[1], row / (size - 1))
        end = lerp(corners[3], corners[2], row / (size - 1))
        points = []
        for column in range(size):
            flat = lerp(start, end, column / (size - 1))
            moved = mul(normals[row][column], distances[row][column][0])
            points.append(add(add(add(flat, moved), offsets[row][column]), lift))
        rows.append(points)
    return rows


def rows_of(block, size, width):
    rows = []
    for row in range(size):
        values = numbers(block.get(f"row{row}")) if block else []
        values = (values + [0.0] * (size * width))[: size * width]
        rows.append([tuple(values[column * width:(column + 1) * width]) for column in range(size)])
    return rows


def triangles_of(rows):
    size = len(rows)
    triangles = []
    for row in range(size - 1):
        for column in range(size - 1):
            a, b = rows[row][column], rows[row + 1][column]
            c, d = rows[row + 1][column + 1], rows[row][column + 1]
            if (row * size + column) % 2 == 0:
                triangles += [[a, b, c], [a, c, d]]
            else:
                triangles += [[a, b, d], [b, c, d]]
    return triangles


def displacement_corners(polygon_corners, normal, start):
    """The face's corners in Hammer's order: clockwise seen from outside, from the start point."""
    corners = list(polygon_corners)
    if dot(turning(corners), normal) > 0:
        corners.reverse()
    first = min(range(len(corners)), key=lambda index: dot(sub(corners[index], start), sub(corners[index], start)))
    return corners[first:] + corners[:first]


def source_light(text):
    values = numbers(text)
    if len(values) >= 4:
        return values[:3], values[3]
    if len(values) == 3:
        return values, 255.0
    return [255.0, 255.0, 255.0], values[0] if values else 200.0


def pitch_of(block):
    """Where a Source light points up or down, the way vrad reads it: the pitch key, or else
    the first of angles. Like the game's, -90 is straight down."""
    pitch = float(block.get("pitch", "0") or 0)
    angle = float(block.get("angle", "0") or 0)
    if angle == -1:
        return 90.0
    if angle == -2:
        return -90.0
    return pitch or vector(block.get("angles"))[0]


def yaw_of(block):
    angle = numbers(block.get("angle"))
    return angle[0] if angle and angle[0] not in (-1, -2) else vector(block.get("angles"))[1]


def number_text(value, places=4):
    text = f"{value:.{places}f}".rstrip("0").rstrip(".") if places else f"{round(value)}"
    return "0" if text in ("", "-0") else text


def points_text(point):
    return " ".join(number_text(value) for value in point)


def face_text(face):
    points = " ".join(f"( {points_text(point)} )" for point in face.points)
    u = f"[ {' '.join(number_text(value, 6) for value in face.u.vector)} {number_text(face.u.offset)} ]"
    v = f"[ {' '.join(number_text(value, 6) for value in face.v.vector)} {number_text(face.v.offset)} ]"
    return f"{points} {face.texture} {u} {v} {number_text(face.rotation)} {number_text(face.u.scale, 6)} {number_text(face.v.scale, 6)}"


# ----------------------------------------------------------------------------------------------
# The mod folder
# ----------------------------------------------------------------------------------------------

LAYOUT = """--!strict

-- Made by vmf_to_map.py from {source}. The walls, floors, lamps, and
-- props come in with the map (Base's map_props addon puts in the props).
-- This places the map and tells game modes where its spawn points are.
-- Zones and every other marker reach scripts through Maps.points.

local MODEL = "{model}"

Entities.spawn(MODEL, vector.create(0, 0, 0), {{ frozen = true, tags = {{ "map" }} }})

type SpawnPoint = {{ x: number, y: number, z: number, facing: number, team: string? }}

local spawns: {{ SpawnPoint }} = {{}}
for _, point in Maps.points(MODEL) do
    if point.kind == "info_player_start" or point.kind == "info_team_spawn" then
        table.insert(spawns, {{
            x = point.position.x,
            y = point.position.y,
            z = point.position.z,
            facing = point.facing,
            team = point.properties.team,
        }})
    end
end

Messages.post("map:spawns", {{ points = spawns }})
"""


def grid_png():
    rows = []
    for y in range(GRID_SIZE):
        row = bytearray([0])
        for x in range(GRID_SIZE):
            if x % 128 == 0 or y % 128 == 0:
                shade = 96
            elif x % 32 == 0 or y % 32 == 0:
                shade = 124
            else:
                shade = 148
            row += bytes((shade, shade, shade))
        rows.append(bytes(row))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    header = struct.pack(">IIBBBBB", GRID_SIZE, GRID_SIZE, 8, 2, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(b"".join(rows), 9))
            + chunk(b"IEND", b""))


def toml_text(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def mod_files(conversion, mod_id, name, author, source_name):
    offers = ["spawns"] + (["team_spawns"] if conversion.report.counts["team spawns"] else [])
    manifest = [
        f"id = {toml_text(mod_id)}",
        f"name = {toml_text(name)}",
        'version = "0.1.0"',
        'api_version = "0.2"',
        'kind = "map"',
        f"description = {toml_text(f'Converted from {source_name} by vmf_to_map.py.')}",
        f"authors = [{toml_text(author)}]",
        f"offers = [{', '.join(toml_text(offer) for offer in offers)}]",
        "",
        "[dependencies]",
        'true = "0.1"',
        *(f'{mod} = {{ version = "0.1", optional = true }}' for mod in sorted(conversion.dependencies)),
    ]
    models = [
        "[[model]]",
        f"name = {toml_text(mod_id)}",
        f'file = "maps/{mod_id}.map"',
        'collision = "exact"',
        "mass = 1000",
        'surface = "concrete"',
    ]
    files = {
        "mod.toml": "\n".join(manifest) + "\n",
        "assets/models.toml": "\n".join(models) + "\n",
        f"assets/maps/{mod_id}.map": conversion.map_text(source_name),
        "server/layout.luau": LAYOUT.format(source=source_name, model=mod_id),
    }
    uses_grid = any(face.texture == GRID for entity in [conversion.world, *conversion.entities]
                    for brush in entity.brushes for face in brush)
    if uses_grid:
        files["assets/textures/grid.png"] = grid_png()
    return files


def convert_file(source, base_mods=BASE_MODS, overrides=(), scale=SOURCE_SCALE):
    conversion = Conversion(base_mods, overrides, scale)
    conversion.convert(read_vmf(source.read_text(encoding="utf-8", errors="replace")))
    return conversion


def read_overrides(path):
    overrides = []
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.split("#", 1)[0].strip()
        if line:
            pattern, _, texture = line.partition("=")
            if not texture.strip():
                raise VmfError(f'"{line}" in {path.name} should be: source text = texture')
            overrides.append((plain_material(pattern.strip()), texture.strip().lower()))
    return overrides


COUNTED = [
    ("brushes", "brush", "brushes"),
    ("displacements", "displacement", "displacements"),
    ("displacement brushes", "brush made from them", "brushes made from them"),
    ("water", "pool of water", "pools of water"),
    ("zones", "zone", "zones"),
    ("lamps", "lamp", "lamps"),
    ("spotlights", "spotlight", "spotlights"),
    ("suns", "sun", "suns"),
    ("spawns", "spawn point", "spawn points"),
    ("team spawns", "team spawn point", "team spawn points"),
    ("weapon spots", "weapon spot", "weapon spots"),
    ("ammo spots", "ammo spot", "ammo spots"),
    ("other markers", "other marker", "other markers"),
]


def summary(conversion, folder):
    report = conversion.report
    counts = report.counts
    lines = [f"Made {folder}", ""]
    made = [f"{counts[key]} {one if counts[key] == 1 else many}" for key, one, many in COUNTED if counts[key]]
    lines.append("Came over: " + ", ".join(made) + ".")
    entity_counts = [f"{count} {kind.removesuffix(' entities')}" for kind, count in sorted(counts.items())
                     if kind.endswith(" entities")]
    if entity_counts:
        lines.append("Brush entities: " + ", ".join(entity_counts) + ".")
    lines += ["", "Textures (Source texture -> game texture, faces):"]
    for material, (texture, faces) in sorted(report.textures.items()):
        lines.append(f"  {material:<44} {texture:<28} {faces}")
    if report.props:
        lines += ["", "Props (Source model -> game model):"]
        for (source, model), count in sorted(report.props.items()):
            lines.append(f"  {source:<52} {model}{f'  x{count}' if count > 1 else ''}")
    if report.unmatched:
        lines += ["", "Models with no match (left as source_prop markers):"]
        for source, count in sorted(report.unmatched.items()):
            lines.append(f"  {source}{f'  x{count}' if count > 1 else ''}")
    if report.left_out:
        lines += ["", "Left out:"]
        lines += [f"  {count} {what}" for what, count in sorted(report.left_out.items())]
    lines += ["", *[f"Note: {note}" for note in report.notes], *limit_warnings(conversion)]
    return "\n".join(lines)


def limit_warnings(conversion):
    everything = [conversion.world, *conversion.entities]
    brushes = sum(len(entity.brushes) for entity in everything)
    faces = sum(len(brush) for entity in everything for brush in entity.brushes)
    lights = sum(entity.keys["classname"] in ("light", "light_spot", "light_sun") for entity in everything)
    warnings = []
    if brushes > MOST_BRUSHES or faces > MOST_FACES:
        warnings.append(f"Warning: the map has {brushes} brushes and {faces} faces; the game takes at most {MOST_BRUSHES} and {MOST_FACES}.")
    if lights > MOST_LIGHTS:
        warnings.append(f"Warning: the map has {lights} lights; the game takes at most {MOST_LIGHTS}.")
    return warnings


def main(arguments=None):
    parser = argparse.ArgumentParser(description="Turns a Hammer map (.vmf) into a True Sandbox map mod.")
    parser.add_argument("vmf", type=pathlib.Path)
    parser.add_argument("--out", type=pathlib.Path, default=pathlib.Path("."), help="where to make the mod's folder")
    parser.add_argument("--id", help="the mod's id (lowercase letters, digits, and _); the file's name by default")
    parser.add_argument("--name", help="the map's name as players see it")
    parser.add_argument("--author", default="You", help="your name, for mod.toml")
    parser.add_argument("--scale", type=float, default=SOURCE_SCALE, help="game units per Source unit (0.8128)")
    parser.add_argument("--materials", type=pathlib.Path, help='a file of "source text = texture" lines')
    parser.add_argument("--base", type=pathlib.Path, default=BASE_MODS, help="the base mods folder, for picture and model sizes")
    parser.add_argument("--force", action="store_true", help="replace the mod's folder if it's there")
    options = parser.parse_args(arguments)
    mod_id = options.id or re.sub(r"[^a-z0-9_]+", "_", options.vmf.stem.lower()).strip("_")
    if not re.fullmatch(r"[a-z][a-z0-9_]{0,63}", mod_id):
        parser.error(f'"{mod_id}" can\'t be a mod id: use lowercase letters, digits, and _, starting with a letter (--id).')
    folder = options.out / mod_id
    if folder.exists() and not options.force:
        parser.error(f"{folder} is already there. Pick another --out or --id, or add --force to replace it.")
    try:
        overrides = read_overrides(options.materials) if options.materials else []
        conversion = convert_file(options.vmf, options.base, overrides, options.scale)
    except (OSError, VmfError) as problem:
        print(f"Couldn't convert {options.vmf}: {problem}", file=sys.stderr)
        return 1
    name = options.name or options.vmf.stem.replace("_", " ").title()
    for relative, content in mod_files(conversion, mod_id, name, options.author, options.vmf.name).items():
        path = folder / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        if isinstance(content, bytes):
            path.write_bytes(content)
        else:
            path.write_text(content, encoding="utf-8", newline="\n")
    print(summary(conversion, folder))
    return 0


if __name__ == "__main__":
    sys.exit(main())
