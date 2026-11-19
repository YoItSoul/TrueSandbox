"""Makes the doors mod's door: a wooden panel door cut into fragments, so
shots and blasts break it where they hit.

    blender --background --factory-startup --python tools/blender/make_doors.py -- base/doors

The door is built whole (two stiles, three rails, a mullion, four thinner
panels, and on each face a lever handle on a round rose), then cut into
about ninety fragments on a
jittered grid, taller than wide like the grain. Each fragment is its own
model, `door_part_<n>`, in models/door_parts.glb, centered on itself, with
health by how much wood it holds: a bit of panel takes one bullet, a bit of
frame two. Broken fragments burst into `door_splinter_<n>` sticks.

`door` itself is only the three butt hinges (each a knuckle with its pin
caps, and a leaf set into the door's edge with three screws), drawn but
never solid: the doors
mod hangs the fragments on it and swings it. shared/door_layout.luau,
written here too, lists where each fragment sits, which fragments touch,
which hold a hinge, and which holds the lock (the handle side's latch), so
the mod knows what falls when pieces are shot away, and that a door whose
lock is shot off swings open.

The wood is the shared true/oak_veneer_01 texture, and the handles and
hinges a plain satin steel, so the files carry no pictures. Other entries
in models.toml (the roll-up door) are kept.
"""

import math
import pathlib
import random
import re
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.append(str(pathlib.Path(__file__).parent))

import model_kit

OUTPUT_FOLDER = pathlib.Path(sys.argv[sys.argv.index("--") + 1]).resolve()
MODELS = OUTPUT_FOLDER / "assets" / "models"

WOOD = "true/oak_veneer_01"
STEEL = "door_steel"
STEEL_COLOR = (0.62, 0.62, 0.6)
STEEL_ROUGHNESS = 0.35
TEXTURE_METERS = 1.0
# Boards stay a hair inside their space so neighbors never share a corner,
# which keeps each a closed solid that cuts close up cleanly.
GAP = 0.0003

# Sizes in meters in the game's directions (x across, y up, z through),
# with the door's middle at 0.
# It fills a standard doorway, 1 m wide and 2.1 m tall, with a few
# millimeters to spare all round.
WIDTH = 0.99
HEIGHT = 2.09
THICKNESS = 0.045
STILE = 0.11
TOP_RAIL = 0.115
BOTTOM_RAIL = 0.205
MIDDLE_RAIL = (-0.02, 0.11)
MULLION = 0.09
PANEL_THICKNESS = 0.02
# The lever handle: its rose (a round plate on the face, narrower on top),
# a neck out of the rose, and the lever, pointing away from the latch.
HANDLE_HEIGHT = -0.015
HANDLE_FROM_EDGE = 0.07
ROSE_RADIUS = (0.027, 0.024)
ROSE_DEPTH = 0.009
NECK_RADIUS = 0.0085
NECK_LENGTH = 0.033
LEVER_LENGTH = 0.13
LEVER_PAST_NECK = 0.012
LEVER_WIDTH = 0.018
LEVER_THICKNESS = 0.014
LEVER_ROUNDING = 0.004
# Butt hinges: the knuckle sits on the face's corner in the gap by the
# frame, with a cap on each end, and the leaf is let into the door's edge,
# standing a hair proud of it.
HINGE_FROM_END = 0.22
HINGE_RADIUS = 0.0065
HINGE_LENGTH = 0.089
HINGE_OUT_OF_EDGE = 0.0015
CAP_LENGTH = 0.005
CAP_RADIUS = 0.0035
LEAF_DEPTH = 0.03
LEAF_THICKNESS = 0.0025
LEAF_PROUD = 0.0008
SCREW_RADIUS = 0.0035
SCREW_HEAD = 0.0006
SCREW_SPACING = 0.03

# The cut: a grid of fragments, each seed moved up to this share of a cell.
COLUMNS = 8
ROWS = 11
JITTER = 0.35
SEED = 7

MASS = 18.0
# Health per cubic meter of wood: a panel fragment ends up near 20, a frame
# fragment near 50 (a rifle does 30).
HEALTH_PER_CUBIC_METER = 52000.0
LEAST_HEALTH, MOST_HEALTH = 12, 80

SPLINTERS = 6
SPLINTERS_PER_PART = 3
SPLINTER_MASS = 0.05


# ------------------------------------------------------------
# Building the door
# ------------------------------------------------------------

def add_box(mesh, uv_layer, low, high, material_index=0):
    """A box from corner to corner, its wood grain along its longest side."""
    low = low + Vector((GAP, GAP, GAP))
    high = high - Vector((GAP, GAP, GAP))
    size = high - low
    long_axis = max(range(3), key=lambda axis: size[axis])
    made = bmesh.ops.create_cube(mesh, size=1.0)
    for vert in made["verts"]:
        vert.co = Vector([low[axis] + (vert.co[axis] + 0.5) * size[axis] for axis in range(3)])
    for face in {face for vert in made["verts"] for face in vert.link_faces}:
        face.material_index = material_index
        normal_axis = max(range(3), key=lambda axis: abs(face.normal[axis]))
        across = sorted((axis for axis in range(3) if axis != normal_axis), key=lambda axis: axis != long_axis)
        for loop in face.loops:
            loop[uv_layer].uv = (loop.vert.co[across[0]] / TEXTURE_METERS, loop.vert.co[across[1]] / TEXTURE_METERS)


def add_round(mesh, uv_layer, middle, axis, radii, length, material_index, sides=16):
    """A cylinder, or a cone cut short when its two radii differ: radii[0] at
    the low end along the axis, radii[1] at the high end. Its side is shaded
    smooth and its ends flat."""
    made = bmesh.ops.create_cone(mesh, cap_ends=True, segments=sides, radius1=radii[0], radius2=radii[1],
                                 depth=length)
    for vert in made["verts"]:
        x, y, z = vert.co
        # The cone stands along z; turn it to the axis asked for.
        local = {"z": Vector((x, y, z)), "y": Vector((x, z, y)), "x": Vector((z, y, x))}[axis]
        vert.co = local + middle
    for face in {face for vert in made["verts"] for face in vert.link_faces}:
        face.material_index = material_index
        face.smooth = len(face.verts) == 4
        for loop in face.loops:
            loop[uv_layer].uv = (loop.vert.co.x * 4, loop.vert.co.y * 4)


def add_cylinder(mesh, uv_layer, middle, axis, radius, length, material_index, sides=16):
    add_round(mesh, uv_layer, middle, axis, (radius, radius), length, material_index, sides)


def add_rounded_box(mesh, uv_layer, low, high, material_index):
    """A box with its edges rounded off, like a cast lever."""
    before = set(mesh.faces)
    made = bmesh.ops.create_cube(mesh, size=1.0)
    size = high - low
    for vert in made["verts"]:
        vert.co = Vector([low[axis] + (vert.co[axis] + 0.5) * size[axis] for axis in range(3)])
    edges = list({edge for vert in made["verts"] for edge in vert.link_edges})
    rounded = bmesh.ops.bevel(mesh, geom=edges, offset=LEVER_ROUNDING, segments=3, profile=0.5,
                              affect="EDGES", clamp_overlap=True)
    for face in rounded["faces"]:
        face.smooth = True
    for face in set(mesh.faces) - before:
        face.material_index = material_index
        for loop in face.loops:
            loop[uv_layer].uv = (loop.vert.co.x * 4, loop.vert.co.y * 4)


def add_lever_handle(mesh, uv_layer, side):
    """The handle on one face (side 1 is +z, -1 is -z): rose, neck, lever."""
    x, y, face = WIDTH / 2 - HANDLE_FROM_EDGE, HANDLE_HEIGHT, THICKNESS / 2
    rose_radii = ROSE_RADIUS if side > 0 else ROSE_RADIUS[::-1]
    add_round(mesh, uv_layer, Vector((x, y, side * (face + ROSE_DEPTH / 2))), "z", rose_radii, ROSE_DEPTH, 1,
              sides=32)
    neck_from = face + ROSE_DEPTH + GAP
    add_cylinder(mesh, uv_layer, Vector((x, y, side * (neck_from + NECK_LENGTH / 2))), "z", NECK_RADIUS,
                 NECK_LENGTH, 1, sides=20)
    lever_from = neck_from + NECK_LENGTH + GAP
    near, far = sorted((side * lever_from, side * (lever_from + LEVER_THICKNESS)))
    add_rounded_box(mesh, uv_layer, Vector((x - LEVER_LENGTH + LEVER_PAST_NECK, y - LEVER_WIDTH / 2, near)),
                    Vector((x + LEVER_PAST_NECK, y + LEVER_WIDTH / 2, far)), 1)


def whole_door():
    mesh = bmesh.new()
    uv = mesh.loops.layers.uv.verify()
    w, h, t = WIDTH / 2, HEIGHT / 2, THICKNESS / 2
    frame = [
        ((-w, -h), (-w + STILE, h)),
        ((w - STILE, -h), (w, h)),
        ((-w + STILE, h - TOP_RAIL), (w - STILE, h)),
        ((-w + STILE, -h), (w - STILE, -h + BOTTOM_RAIL)),
        ((-w + STILE, MIDDLE_RAIL[0]), (w - STILE, MIDDLE_RAIL[1])),
        ((-MULLION / 2, -h + BOTTOM_RAIL), (MULLION / 2, MIDDLE_RAIL[0])),
        ((-MULLION / 2, MIDDLE_RAIL[1]), (MULLION / 2, h - TOP_RAIL)),
    ]
    for (x0, y0), (x1, y1) in frame:
        add_box(mesh, uv, Vector((x0, y0, -t)), Vector((x1, y1, t)))
    columns = [(-w + STILE, -MULLION / 2), (MULLION / 2, w - STILE)]
    rows = [(-h + BOTTOM_RAIL, MIDDLE_RAIL[0]), (MIDDLE_RAIL[1], h - TOP_RAIL)]
    for y0, y1 in rows:
        for x0, x1 in columns:
            add_box(mesh, uv, Vector((x0, y0, -PANEL_THICKNESS / 2)), Vector((x1, y1, PANEL_THICKNESS / 2)))
    for side in (-1, 1):
        add_lever_handle(mesh, uv, side)
    return mesh


def hinge_points():
    """Top, middle, and bottom, on the left edge."""
    y = HEIGHT / 2 - HINGE_FROM_END
    return [Vector((-WIDTH / 2, -y, 0)), Vector((-WIDTH / 2, 0, 0)), Vector((-WIDTH / 2, y, 0))]


def lock_point():
    """The latch, in the edge by the handle."""
    return Vector((WIDTH / 2 - 0.02, HANDLE_HEIGHT, 0))


def add_hinge(mesh, uv_layer, point):
    """One butt hinge on the hinge edge at `point`: the knuckle with a cap on
    each end, and the leaf in the door's edge with its screws."""
    pin = point + Vector((-HINGE_OUT_OF_EDGE, 0, THICKNESS / 2))
    knuckle = HINGE_LENGTH - 2 * (CAP_LENGTH + GAP)
    add_cylinder(mesh, uv_layer, pin, "y", HINGE_RADIUS, knuckle, 0, sides=20)
    for end in (-1, 1):
        cap_middle = pin + Vector((0, end * (knuckle / 2 + GAP + CAP_LENGTH / 2), 0))
        radii = (HINGE_RADIUS, CAP_RADIUS) if end > 0 else (CAP_RADIUS, HINGE_RADIUS)
        add_round(mesh, uv_layer, cap_middle, "y", radii, CAP_LENGTH, 0, sides=20)
    edge = point.x - LEAF_PROUD
    leaf_top = THICKNESS / 2 - HINGE_RADIUS - GAP
    add_box(mesh, uv_layer, Vector((edge, point.y - HINGE_LENGTH / 2, leaf_top - LEAF_DEPTH)),
            Vector((edge + LEAF_THICKNESS, point.y + HINGE_LENGTH / 2, leaf_top)), 0)
    screw_x, screw_z = edge + GAP / 2 - SCREW_HEAD / 2, leaf_top - LEAF_DEPTH / 2
    for step in (-1, 0, 1):
        head = Vector((screw_x, point.y + step * SCREW_SPACING, screw_z))
        add_cylinder(mesh, uv_layer, head, "x", SCREW_RADIUS, SCREW_HEAD, 0, sides=12)


def hinges():
    mesh = bmesh.new()
    uv = mesh.loops.layers.uv.verify()
    for point in hinge_points():
        add_hinge(mesh, uv, point)
    return mesh


# ------------------------------------------------------------
# Cutting it into fragments
# ------------------------------------------------------------

def grid_seeds():
    rng = random.Random(SEED)
    width, height = WIDTH / COLUMNS, HEIGHT / ROWS
    seeds = []
    for row in range(ROWS):
        for column in range(COLUMNS):
            x = -WIDTH / 2 + (column + 0.5 + rng.uniform(-JITTER, JITTER)) * width
            y = -HEIGHT / 2 + (row + 0.5 + rng.uniform(-JITTER, JITTER)) * height
            seeds.append(Vector((x, y, 0)))
    return seeds


def cut_cell(whole, seeds, index):
    """The part of the door nearer seeds[index] than any other seed, with
    its cut faces closed, and which seeds' cells it touches."""
    cell = whole.copy()
    uv = cell.loops.layers.uv.verify()
    center = seeds[index]
    reach = 2.6 * max(WIDTH / COLUMNS, HEIGHT / ROWS)
    planes = []
    for other_index, other in enumerate(seeds):
        if other_index == index or (other - center).length > reach or not cell.faces:
            continue
        normal = (other - center).normalized()
        middle = (center + other) / 2
        planes.append((other_index, middle, normal))
        result = bmesh.ops.bisect_plane(cell, geom=cell.verts[:] + cell.edges[:] + cell.faces[:], dist=1e-6,
                                        plane_co=middle, plane_no=normal, clear_outer=True)
        edges = [item for item in result["geom_cut"]
                 if isinstance(item, bmesh.types.BMEdge) and item.is_valid and item.is_boundary]
        if not edges:
            continue
        material = edges[0].link_faces[0].material_index if edges[0].link_faces else 0
        filled = bmesh.ops.triangle_fill(cell, use_beauty=True, use_dissolve=False, edges=edges, normal=normal)
        across = normal.cross(Vector((0, 0, 1)))
        for face in [item for item in filled["geom"] if isinstance(item, bmesh.types.BMFace)]:
            face.material_index = material
            if face.normal.dot(normal) < 0.0:
                face.normal_flip()
            for loop in face.loops:
                loop[uv].uv = (loop.vert.co.dot(across) / TEXTURE_METERS, loop.vert.co.z / TEXTURE_METERS)
    touching = sorted({other_index for other_index, middle, normal in planes
                       if any(abs((vert.co - middle).dot(normal)) < 1e-4 for vert in cell.verts)})
    return cell, touching


def nearest_seed(seeds, point):
    return min(range(len(seeds)), key=lambda index: (seeds[index] - point).length)


# ------------------------------------------------------------
# Splinters
# ------------------------------------------------------------

def splinter(index):
    """A thin stick, pointed at one end, set a little off the middle so the
    three a fragment bursts into never start inside each other."""
    rng = random.Random(100 + index)
    length = rng.uniform(0.07, 0.15)
    width = rng.uniform(0.012, 0.022)
    mesh = bmesh.new()
    uv = mesh.loops.layers.uv.verify()
    made = bmesh.ops.create_cone(mesh, cap_ends=True, segments=4, radius1=width, radius2=width * 0.25, depth=length)
    angle = index * 2 * math.pi / SPLINTERS
    offset = Vector((math.cos(angle) * 0.03, math.sin(angle) * 0.05, 0))
    for vert in made["verts"]:
        x, y, z = vert.co
        vert.co = Vector((x, z, y * 0.55)) + offset
    for face in mesh.faces:
        for loop in face.loops:
            loop[uv].uv = (loop.vert.co.y / TEXTURE_METERS, loop.vert.co.x / TEXTURE_METERS)
    return mesh


# ------------------------------------------------------------
# Saving
# ------------------------------------------------------------

def to_blender_axes(mesh):
    """Built in the game's directions (y up); glTF export turns Blender's z
    up into y, so turn the mesh first."""
    for vert in mesh.verts:
        x, y, z = vert.co
        vert.co = Vector((x, -z, y))


def add_object(name, mesh, materials):
    to_blender_axes(mesh)
    data = bpy.data.meshes.new(name)
    mesh.to_mesh(data)
    mesh.free()
    for material in materials:
        data.materials.append(material)
    model = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(model)
    return model


def export(objects, file_name):
    for model in bpy.context.scene.objects:
        model.select_set(model in objects)
    bpy.ops.export_scene.gltf(filepath=str(MODELS / file_name), export_format="GLB",
                              use_selection=True, export_image_format="NONE")


def write_entries(parts):
    path = OUTPUT_FOLDER / "assets" / "models.toml"
    blocks = path.read_text(encoding="utf-8").split("[[model]]\n")[1:] if path.exists() else []
    ours = re.compile(r'^name = "(door|door_panel.*|door_piece_\d+|door_part_\d+|door_splinter_\d+)"$', re.M)
    kept = [block for block in blocks if not ours.search(block)]
    entries = ['name = "door"\nsurface = "metal"\nfile = "models/door.glb"\ncollision = "none"\nmass = 1\n\n']
    for index, part in enumerate(parts, start=1):
        splinters = ", ".join(f'"door_splinter_{(index + step * 2) % SPLINTERS + 1}"' for step in range(SPLINTERS_PER_PART))
        entries.append(f'name = "door_part_{index}"\nsurface = "wood"\nfile = "models/door_parts.glb"\n'
                       f'node = "part_{index}"\ncollision = "convex"\nmass = {part["mass"]:.3g}\n'
                       f'health = {part["health"]}\npieces = [{splinters}]\n\n')
    for index in range(1, SPLINTERS + 1):
        entries.append(f'name = "door_splinter_{index}"\nsurface = "wood"\nfile = "models/door_splinters.glb"\n'
                       f'node = "splinter_{index}"\ncollision = "convex"\nmass = {SPLINTER_MASS:g}\n\n')
    text = "".join("[[model]]\n" + block for block in entries + kept)
    path.write_text(text.rstrip("\n") + "\n", encoding="utf-8", newline="\n")


def write_layout(parts):
    lines = [
        "--!strict",
        "",
        "-- Written by tools/blender/make_doors.py: don't change it by hand.",
        "-- Where each fragment of the door sits (from the door's middle, in",
        "-- meters), which fragments it touches, and whether it holds a hinge or",
        "-- the lock. A fragment with no unbroken path to a hinge falls out, and",
        "-- a door that loses its lock fragment swings open.",
        "",
        "export type Part = { model: string, offset: vector, touching: { number }, hinge: boolean, lock: boolean }",
        "",
        "local PARTS: { Part } = {",
    ]
    for index, part in enumerate(parts, start=1):
        x, y, z = part["offset"]
        touching = ", ".join(str(other) for other in part["touching"])
        lines.append(f'    {{ model = "doors:door_part_{index}", offset = vector.create({x:.4f}, {y:.4f}, {z:.4f}), '
                     f'touching = {{ {touching} }}, hinge = {"true" if part["hinge"] else "false"}, '
                     f'lock = {"true" if part["lock"] else "false"} }},')
    lines += [
        "}",
        "",
        "return table.freeze({",
        f"    WIDTH = {WIDTH},",
        f"    HEIGHT = {HEIGHT},",
        "    PARTS = table.freeze(PARTS),",
        "})",
        "",
    ]
    (OUTPUT_FOLDER / "shared" / "door_layout.luau").write_text("\n".join(lines), encoding="utf-8", newline="\n")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    wood = bpy.data.materials.new(WOOD)
    wood.diffuse_color = (0.55, 0.38, 0.22, 1.0)
    metal = model_kit.make_look(STEEL, STEEL_COLOR, STEEL_ROUGHNESS, metallic=1.0)
    MODELS.mkdir(parents=True, exist_ok=True)
    for old in ["door_pieces.glb", "door_panel.glb", "door_panel_pieces.glb"]:
        (MODELS / old).unlink(missing_ok=True)
    for old in MODELS.glob("door_panel_piece_*_pieces.glb"):
        old.unlink()

    whole = whole_door()
    seeds = grid_seeds()
    hinge_cells = {nearest_seed(seeds, point + Vector((0.02, 0, 0))) for point in hinge_points()}
    lock_cell = nearest_seed(seeds, lock_point())
    cells, numbers = [], {}
    for index in range(len(seeds)):
        cell, touching = cut_cell(whole, seeds, index)
        if len(cell.faces) < 4:
            cell.free()
            continue
        numbers[index] = len(cells) + 1
        cells.append((index, cell, touching))
    whole.free()
    total_volume = sum(cell.calc_volume() for _, cell, _ in cells)
    parts, objects = [], []
    for index, cell, touching in cells:
        low = Vector([min(vert.co[axis] for vert in cell.verts) for axis in range(3)])
        high = Vector([max(vert.co[axis] for vert in cell.verts) for axis in range(3)])
        middle = (low + high) / 2
        bmesh.ops.translate(cell, verts=cell.verts[:], vec=-middle)
        volume = cell.calc_volume()
        parts.append({
            "offset": middle,
            "touching": [numbers[other] for other in touching if other in numbers],
            "hinge": index in hinge_cells,
            "lock": index == lock_cell,
            "mass": MASS * volume / total_volume,
            "health": int(min(MOST_HEALTH, max(LEAST_HEALTH, round(volume * HEALTH_PER_CUBIC_METER)))),
        })
        objects.append(add_object(f"part_{numbers[index]}", cell, [wood, metal]))
    export(objects, "door_parts.glb")
    export([add_object("door", hinges(), [metal])], "door.glb")
    export([add_object(f"splinter_{index}", splinter(index), [wood]) for index in range(1, SPLINTERS + 1)],
           "door_splinters.glb")
    write_entries(parts)
    write_layout(parts)
    healths = sorted(part["health"] for part in parts)
    print(f"Made the door in {OUTPUT_FOLDER}: {len(parts)} fragments, health {healths[0]} to {healths[-1]}, "
          f"{sum(part['hinge'] for part in parts)} holding hinges, {sum(part['lock'] for part in parts)} the lock")


main()
