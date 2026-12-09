"""Builds a Proving Grounds map in Blender from its blueprint, bakes its light, and exports it.

    blender --background --python build_in_blender.py -- foundry
    blender --background --python build_in_blender.py -- route9_motel --size 4096 --samples 512

It reads specs/<map>.json (through blueprint.py) and the shared textures and props in
base/true, then:

1. Builds the walls, floors, ceilings, stairs, and cover as one object, each face with its
   surface's material, the textures laid at their real size. Cover with a prop in
   specs/props.json (cars, barriers, shelves, desks) becomes shared props instead.
   Rooms get everyday clutter along their walls (specs/dressing.json, placed by dressing.py),
   and leak stains run down the walls (specs/grime.json, grime.py, blender_grime.py).
2. Adds glass and the chain-link fence as a see-through object.
3. Adds the light fixtures: tubes and high bays as area lights, lamps as points, beams as
   spots. Flickering ones are marked live, so they stay real lights in the game. The sky lights
   the bake; the sun or moon comes from the map's [sky] in mod.toml, so it casts moving shadows.
4. Adds markers (empties with a kind property) for spawn points, doors, zones, and props.
5. Bakes all the other light into a high-range lightmap with Cycles (bake_lightmap.py). Frozen
   props cast their shadows into it; loose clutter, which can be knocked away, doesn't.
6. Exports base/<mod>/assets/models/<map>.glb and <map>_lightmap.png, <mod> being the blueprint's "mod". The props themselves
   aren't in it: each is a prop marker that Base's map_props puts in. Every material is named
   true/<texture> with no picture, so the game uses the shared one. The map carries only its
   shape, its light, and its own grime and paint.
"""

import argparse
import json
import math
import pathlib
import random
import sys
import tomllib

import bmesh
import bpy
import numpy
from mathutils import Matrix, Vector

HERE = pathlib.Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "blender")]

import bake_lightmap  # noqa: E402
import blender_grime  # noqa: E402
import blender_markings  # noqa: E402
import blueprint  # noqa: E402
import dressing  # noqa: E402

BASE = HERE.parents[1] / "base"
SHARED = BASE / "true" / "assets"
LIGHT_RANGE = 8.0
SEE_THROUGH = {"glass", "fence"}

# Every fixture type as a Blender light: (kind, watts, size in meters, spot cone in degrees).
FIXTURES = {
    "tube": ("AREA", 110, (1.2, 0.12), None),
    "bulb": ("POINT", 45, 0.1, None),
    "lamp": ("POINT", 55, 0.05, None),
    "pendant": ("POINT", 120, 0.12, None),
    "highbay": ("AREA", 900, (0.5, 0.5), None),
    "downlight": ("SPOT", 140, 0.05, 100),
    "pole": ("SPOT", 900, 0.2, 120),
    "spot": ("SPOT", 300, 0.08, None),
    "flood": ("SPOT", 900, 0.2, None),
    "headlight": ("SPOT", 120, 0.08, None),
    "emerg": ("POINT", 6, 0.03, None),
    "screen": ("POINT", 6, 0.15, None),
    "neon": ("AREA", 80, (1.5, 0.08), None),
    "skylight": ("AREA", 3000, None, None),
}
SPOT_PITCH = {"headlight": -20}
DEFAULT_SPOT_PITCH = -35
SKY_KEPT_PERCENT = 99.7
# The game shows a photo sky's middle due south and turns it the other way round from Blender,
# which shows it due east: a turn of t degrees in the game is 105 - t here (found by eye).
GAME_TO_BLENDER_TURN = 105.0
SKIES = {
    "sun": {"world": (0.42, 0.52, 0.72), "world_strength": 0.7},
    "moon": {"world": (0.012, 0.016, 0.03), "world_strength": 1.0},
}


def read_options():
    parser = argparse.ArgumentParser(description="Build a Proving Grounds map in Blender.")
    parser.add_argument("map", help="The map's id, like foundry.")
    parser.add_argument("--cache", type=pathlib.Path, default=HERE / ".download_cache")
    parser.add_argument("--size", type=int, default=4096, help="Lightmap size in pixels.")
    parser.add_argument("--samples", type=int, default=384)
    parser.add_argument("--no-bake", action="store_true", help="Build and export without baking.")
    parser.add_argument("--save-blend", type=pathlib.Path, help="Also save the scene here.")
    return parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])


def to_blender(x, y, z):
    """Blueprint meters (y south) to Blender (y north, z up)."""
    return Vector((x, -y, z))


# ------------------------------------------------------------
# Materials
# ------------------------------------------------------------

def occlusion_output():
    """The node group the glTF exporter reads ambient occlusion from."""
    group = bpy.data.node_groups.get("glTF Material Output")
    if group is None:
        group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        group.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    return group


def picture(path, is_color):
    image = bpy.data.images.load(str(path), check_existing=True)
    image.colorspace_settings.name = "sRGB" if is_color else "Non-Color"
    return image


def photo_material(asset):
    """A shared texture from base/true, named the way the game finds it: true/<texture>."""
    material = bpy.data.materials.new(f"true/{asset}")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = nodes["Principled BSDF"]
    color = nodes.new("ShaderNodeTexImage")
    color.image = picture(SHARED / "textures" / f"{asset}.webp", True)
    links.new(color.outputs["Color"], shader.inputs["Base Color"])
    bumps = nodes.new("ShaderNodeTexImage")
    bumps.image = picture(SHARED / "textures" / f"{asset}_normal.webp", False)
    normal = nodes.new("ShaderNodeNormalMap")
    links.new(bumps.outputs["Color"], normal.inputs["Color"])
    links.new(normal.outputs["Normal"], shader.inputs["Normal"])
    packed = nodes.new("ShaderNodeTexImage")
    packed.image = picture(SHARED / "textures" / f"{asset}_arm.webp", False)
    split = nodes.new("ShaderNodeSeparateColor")
    links.new(packed.outputs["Color"], split.inputs["Color"])
    links.new(split.outputs["Green"], shader.inputs["Roughness"])
    links.new(split.outputs["Blue"], shader.inputs["Metallic"])
    occlusion = nodes.new("ShaderNodeGroup")
    occlusion.node_tree = occlusion_output()
    links.new(split.outputs["Red"], occlusion.inputs["Occlusion"])
    return material


def chain_link_image():
    import numpy

    size = 512
    rows, columns = numpy.mgrid[0:size, 0:size]
    wire = ((rows + columns) % 64 < 5) | ((rows - columns) % 64 < 5)
    pixels = numpy.zeros((size, size, 4), dtype=numpy.float32)
    pixels[wire] = (0.55, 0.57, 0.58, 1.0)
    image = bpy.data.images.new("chain_link", size, size, alpha=True)
    image.pixels.foreach_set(pixels.ravel())
    image.pack()
    return image


def see_through_material(name):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = material.node_tree.nodes["Principled BSDF"]
    if hasattr(material, "surface_render_method"):
        material.surface_render_method = "BLENDED"
    if hasattr(material, "blend_method"):
        material.blend_method = "BLEND"
    if name == "glass":
        shader.inputs["Base Color"].default_value = (0.62, 0.72, 0.76, 1.0)
        shader.inputs["Roughness"].default_value = 0.04
        shader.inputs["Alpha"].default_value = 0.22
        return material
    # Chain-link is a cut-out (alpha through a Round node, a glTF mask): blended, its picture
    # turns into a grey sheet as it shrinks with distance; cut out, the wires stay wires.
    if hasattr(material, "surface_render_method"):
        material.surface_render_method = "DITHERED"
    material.use_backface_culling = False
    texture = material.node_tree.nodes.new("ShaderNodeTexImage")
    texture.image = chain_link_image()
    cut = material.node_tree.nodes.new("ShaderNodeMath")
    cut.operation = "ROUND"
    links = material.node_tree.links
    links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    links.new(texture.outputs["Alpha"], cut.inputs[0])
    links.new(cut.outputs[0], shader.inputs["Alpha"])
    shader.inputs["Metallic"].default_value = 0.8
    shader.inputs["Roughness"].default_value = 0.45
    return material


# ------------------------------------------------------------
# Geometry
# ------------------------------------------------------------

FACE_CORNERS = {
    "-x": ((0, 0, 0), (0, 1, 0), (0, 1, 1), (0, 0, 1)),
    "+x": ((1, 0, 0), (1, 0, 1), (1, 1, 1), (1, 1, 0)),
    "-y": ((0, 0, 0), (0, 0, 1), (1, 0, 1), (1, 0, 0)),
    "+y": ((0, 1, 0), (1, 1, 0), (1, 1, 1), (0, 1, 1)),
    "-z": ((0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0)),
    "+z": ((0, 0, 1), (0, 1, 1), (1, 1, 1), (1, 0, 1)),
}


# Which way each side faces in Blender (the blueprint's y points south, Blender's north).
OUTWARD = {"-x": Vector((-1, 0, 0)), "+x": Vector((1, 0, 0)), "-y": Vector((0, 1, 0)),
           "+y": Vector((0, -1, 0)), "-z": Vector((0, 0, -1)), "+z": Vector((0, 0, 1))}


def uv_for(side, point, meters):
    """World-space box mapping: each face's texture laid at its real size, upright on walls."""
    x, y, z = point
    if side in ("-x", "+x"):
        u, v = (-y if side == "+x" else y), z
    elif side in ("-y", "+y"):
        u, v = (x if side == "+y" else -x), z
    else:
        u, v = x, (-y if side == "+z" else y)
    return (u / meters, v / meters)


def mesh_object(name, boxes, materials, meters):
    mesh = bpy.data.meshes.new(name)
    built = bmesh.new()
    uv_layer = built.loops.layers.uv.new("UVMap")
    slots = {surface: index for index, surface in enumerate(materials)}
    for part in boxes:
        low, high = part["min"], part["max"]
        for side, surface in part["faces"].items():
            corners = [tuple(low[axis] + (high[axis] - low[axis]) * corner[axis] for axis in range(3))
                       for corner in FACE_CORNERS[side]]
            face = built.faces.new([built.verts.new(to_blender(*corner)) for corner in corners])
            face.normal_update()
            if face.normal.dot(OUTWARD[side]) < 0:
                face.normal_flip()
            face.material_index = slots[surface]
            for loop, corner in zip(face.loops, corners):
                loop[uv_layer].uv = uv_for(side, corner, meters.get(surface, 2.0))
    built.to_mesh(mesh)
    built.free()
    for surface in materials:
        mesh.materials.append(materials[surface])
    item = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(item)
    return item


# ------------------------------------------------------------
# Props: shared props standing in for cover boxes and clutter
# ------------------------------------------------------------
# In Blender a prop is a copy of the shared model, there to cast its shadow into the bake.
# What the map exports is a prop marker at the same spot, and Base's map_props puts the
# real one in when the map loads.

class SharedProp:
    """One shared prop from base/true: its model resting on z = 0 at its middle, its size,
    and where the game's origin for it sits."""

    def __init__(self, name):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(SHARED / "models" / f"{name}.glb"))
        made = [item for item in bpy.data.objects if item not in before]
        made_names = [item.name for item in made]
        meshes = [item for item in made if item.type == "MESH"]
        bpy.ops.object.select_all(action="DESELECT")
        for item in meshes:
            item.select_set(True)
        bpy.context.view_layer.objects.active = meshes[0]
        bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
        if len(meshes) > 1:
            bpy.ops.object.join()
        template = bpy.context.view_layer.objects.active
        for other in made_names:
            if other != template.name and other in bpy.data.objects:
                bpy.data.objects.remove(bpy.data.objects[other])
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        corners = [Vector(corner) for corner in template.bound_box]
        low = Vector((min(c.x for c in corners), min(c.y for c in corners), min(c.z for c in corners)))
        high = Vector((max(c.x for c in corners), max(c.y for c in corners), max(c.z for c in corners)))
        middle = Vector(((low.x + high.x) / 2, (low.y + high.y) / 2, low.z))
        template.data.transform(Matrix.Translation(-middle))
        template.location = (0, 0, 0)
        template.hide_render = True
        template.hide_set(True)
        self.name = name
        self.template = template
        self.size = high - low
        # The model's own origin, which the game places, seen from the template's.
        self.origin = -middle

    def place(self, location, turn, is_frozen, casts_shadow):
        """A prop marker for the game, and a copy at the same spot for the bake."""
        copy = self.template.copy()
        copy.hide_render = not casts_shadow
        bpy.context.scene.collection.objects.link(copy)
        copy.hide_set(False)
        copy.location = location
        copy.rotation_mode = "XYZ"
        copy.rotation_euler = (0, 0, turn)
        marker = bpy.data.objects.new(f"prop_{self.name}", None)
        bpy.context.scene.collection.objects.link(marker)
        marker.location = location + Matrix.Rotation(turn, 3, "Z") @ self.origin
        marker.rotation_euler = (0, 0, turn)
        marker.empty_display_type = "SINGLE_ARROW"
        marker["kind"] = "prop"
        marker["model"] = f"true:{self.name}"
        marker["frozen"] = "1" if is_frozen else "0"
        return copy

    def forget(self):
        bpy.data.objects.remove(self.template)


def shared_props(names):
    return {name: SharedProp(name) for name in sorted(set(names))}


def fill_box(part, prop, fill):
    """Frozen props in a cover box, at their own size: one in the middle, a row along the
    box's long side, or stacked in layers."""
    low, high = part["min"], part["max"]
    width, depth, height = high[0] - low[0], high[1] - low[1], high[2] - low[2]
    size = prop.size
    along_x = width >= depth
    box_long, box_short = (width, depth) if along_x else (depth, width)
    model_along_x = size.x >= size.y
    model_long, model_short = (size.x, size.y) if model_along_x else (size.y, size.x)
    turn = 0.0 if along_x == model_along_x else math.pi / 2
    is_stack = fill == "stack"
    count_long = 1 if fill == "fit" else max(1, round(box_long / model_long))
    count_short = max(1, round(box_short / model_short)) if is_stack else 1
    layers = max(1, round(height / size.z)) if is_stack else 1
    rng = random.Random(f"{low[0]:.2f},{low[1]:.2f}")
    copies = []
    for layer in range(layers):
        for row in range(count_long):
            for column in range(count_short):
                along = box_long / count_long * (row + 0.5) - box_long / 2
                across = box_short / count_short * (column + 0.5) - box_short / 2
                x, y = (along, across) if along_x else (across, along)
                place = to_blender((low[0] + high[0]) / 2 + x, (low[1] + high[1]) / 2 + y, low[2] + layer * size.z)
                # Stacked ones are turned a touch differently, so the stack doesn't look copied.
                wobble = rng.choice((0.0, math.pi)) + math.radians(rng.uniform(-4, 4)) if is_stack else 0.0
                copies.append(prop.place(place, turn + wobble, is_frozen=True, casts_shadow=True))
    return copies


def place_cover(boxes):
    """Swaps every cover box that has a prop for frozen shared props. Gives back the boxes
    left and the props' copies for the bake."""
    choices = json.loads((HERE / "specs" / "props.json").read_text(encoding="utf-8"))
    chosen = [part for part in boxes if part.get("kind", "") in choices]
    props = shared_props(choices[part["kind"]]["asset"] for part in chosen)
    copies = []
    for part in chosen:
        choice = choices[part["kind"]]
        copies += fill_box(part, props[choice["asset"]], choice["fill"])
    for prop in props.values():
        prop.forget()
    return [part for part in boxes if part not in chosen], copies


def place_dressing(spec, parts):
    """Everyday clutter along the walls (dressing.py picks where): loose props, left out of
    the bake, since they can be knocked somewhere else."""
    props = shared_props(dressing.every_model())
    sizes = {name: (prop.size.x, prop.size.y, prop.size.z) for name, prop in props.items()}
    copies = []
    for piece in dressing.dress(spec, parts, sizes):
        x0, y0, x1, y1 = piece["area"]
        location = to_blender((x0 + x1) / 2, (y0 + y1) / 2, piece["bottom"])
        turn = math.pi - math.radians(piece["bearing"])
        copies.append(props[piece["model"]].place(location, turn, is_frozen=False, casts_shadow=False))
    for prop in props.values():
        prop.forget()
    print(f"Dressed {spec['id']} with {len(copies)} props")
    return copies


# ------------------------------------------------------------
# Lights, sky, markers
# ------------------------------------------------------------

def aim(item, bearing, pitch):
    """Points a light along a compass bearing, tipped down by pitch degrees."""
    heading = math.radians(bearing)
    tilt = math.radians(pitch)
    direction = Vector((math.cos(tilt) * math.sin(heading), math.cos(tilt) * math.cos(heading), math.sin(tilt)))
    item.rotation_mode = "QUATERNION"
    item.rotation_quaternion = direction.to_track_quat("-Z", "Y")


def add_fixture(fixture):
    kind, watts, size, cone = FIXTURES[fixture["type"]]
    if fixture["live"] and kind == "AREA":
        kind, size = "POINT", 0.1
    light = bpy.data.lights.new(fixture["tag"], kind)
    light.energy = watts
    light.color = fixture["color"]
    if kind == "AREA":
        light.shape = "RECTANGLE"
        light.size, light.size_y = fixture.get("size") or size
    else:
        light.shadow_soft_size = size
    item = bpy.data.objects.new(fixture["tag"], light)
    bpy.context.scene.collection.objects.link(item)
    item.location = to_blender(*fixture["position"])
    if kind == "SPOT":
        light.spot_size = math.radians(fixture.get("cone", cone or 60))
        light.spot_blend = 0.4
        if "bearing" in fixture:
            aim(item, fixture["bearing"], SPOT_PITCH.get(fixture["type"], DEFAULT_SPOT_PITCH))
    if fixture["live"]:
        item["live"] = True
        item["flicker"] = True


def glow_material(name, color, strength):
    material = bpy.data.materials.new(name)
    shader = material.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Emission Color"].default_value = (*color, 1.0)
    shader.inputs["Emission Strength"].default_value = strength
    return material


def glowing_shape(fixture, look):
    """A simple lit shape for a fixture, like a fluorescent tube or a bulb."""
    width, depth, height = look["shape"]
    mesh = bmesh.new()
    bmesh.ops.create_cube(mesh, size=1.0)
    bmesh.ops.scale(mesh, vec=(width, depth, height), verts=mesh.verts)
    data = bpy.data.meshes.new(f"{fixture['tag']}_glow")
    mesh.to_mesh(data)
    mesh.free()
    data.materials.append(glow_material(f"{fixture['tag']}_glow", fixture["color"], look["glow"]))
    item = bpy.data.objects.new(f"{fixture['tag']}_glow", data)
    bpy.context.scene.collection.objects.link(item)
    item.location = to_blender(*fixture["position"]) + Vector((0, 0, height / 2 + 0.02))
    return [item]


def pole_under(fixture, materials):
    x, y, height = fixture["position"]
    part = blueprint.box(x - 0.08, y - 0.08, 0.0, x + 0.08, y + 0.08, height, "cover_metal")
    return mesh_object(f"{fixture['tag']}_pole", [part], {"cover_metal": materials["cover_metal"]}, {})


def add_fixture_looks(fixtures, materials):
    """Something to see at every light. Lamps are frozen shared props: hung from above, aimed
    down their beam, on a pole, or standing on a nightstand. The rest are glowing shapes in the
    map. All are left out of the bake, so they don't shade their own light, and nothing
    collides with the shapes. Gives back the lamps' copies."""
    looks = json.loads((HERE / "specs" / "fixtures.json").read_text(encoding="utf-8"))
    lit = [(fixture, looks[fixture["type"]]) for fixture in fixtures if fixture["type"] in looks]
    props = shared_props(look["asset"] for _, look in lit if "asset" in look)
    shapes, lamps = [], []
    for fixture, look in lit:
        if "asset" not in look:
            shapes += glowing_shape(fixture, look)
            continue
        x, y, height = fixture["position"]
        is_standing = look["mount"] == "stand"
        place = to_blender(x, y, fixture["base"]) if is_standing else to_blender(x, y, height) + Vector((0, 0, 0.05))
        turn = math.radians(-fixture.get("bearing", 0.0)) if look["mount"] in ("aim", "pole") else 0.0
        lamps.append(props[look["asset"]].place(place, turn, is_frozen=True, casts_shadow=False))
        if look["mount"] == "pole":
            shapes.append(pole_under(fixture, materials))
    for prop in props.values():
        prop.forget()
    for item in shapes:
        item.hide_render = True
        item["collision"] = "none"
    return lamps


def map_sky(map_id):
    """The [sky] table in the map mod's mod.toml, which the game uses too."""
    return tomllib.loads((BASE / blueprint.mod_of(map_id) / "mod.toml").read_text(encoding="utf-8")).get("sky", {})


def brightest_sky(image):
    """How bright the sky itself gets, leaving out the few brightest spots: the sun or moon,
    which the game adds as its own light."""
    values = numpy.empty(len(image.pixels), dtype=numpy.float32)
    image.pixels.foreach_get(values)
    return float(numpy.percentile(values.reshape(-1, 4)[:, :3].max(axis=1), SKY_KEPT_PERCENT))


def add_photo_sky(world, settings, map_id):
    """The map's HDRI lights the bake, turned the way the game turns it, with its sun or moon
    disc capped away."""
    tree = world.node_tree
    image = bpy.data.images.load(str(BASE / blueprint.mod_of(map_id) / "assets" / settings["hdri"]))
    coordinates = tree.nodes.new("ShaderNodeTexCoord")
    turn = tree.nodes.new("ShaderNodeMapping")
    turn.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(GAME_TO_BLENDER_TURN - settings.get("hdri_rotation", 0.0)))
    picture = tree.nodes.new("ShaderNodeTexEnvironment")
    picture.image = image
    cap = tree.nodes.new("ShaderNodeVectorMath")
    cap.operation = "MINIMUM"
    cap.inputs[1].default_value = (brightest_sky(image),) * 3
    tree.links.new(coordinates.outputs["Generated"], turn.inputs["Vector"])
    tree.links.new(turn.outputs["Vector"], picture.inputs["Vector"])
    tree.links.new(picture.outputs["Color"], cap.inputs[0])
    background = tree.nodes["Background"]
    tree.links.new(cap.outputs["Vector"], background.inputs["Color"])
    background.inputs["Strength"].default_value = settings.get("hdri_brightness", 1.0)


def add_sky(sky, map_id):
    """The sky's light for the bake: the map's photographed sky when it has one, else a plain
    color. The sun or moon itself is the game's, set by the map's [sky] in mod.toml, so it casts
    moving shadows and isn't baked."""
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    settings = map_sky(map_id)
    if "hdri" in settings:
        add_photo_sky(world, settings, map_id)
    else:
        look = SKIES[sky["source"]]
        background = world.node_tree.nodes["Background"]
        background.inputs["Color"].default_value = (*look["world"], 1.0)
        background.inputs["Strength"].default_value = look["world_strength"]
    bpy.context.scene.world = world


def add_marker(found):
    item = bpy.data.objects.new(f"{found['kind']}", None)
    bpy.context.scene.collection.objects.link(item)
    item.location = to_blender(*found["position"])
    item.rotation_euler = (0, 0, math.radians(found["yaw"]))
    if found["size"]:
        width, depth, height = found["size"]
        item.empty_display_type = "CUBE"
        item.scale = (width / 2, depth / 2, height / 2)
    else:
        item.empty_display_type = "SINGLE_ARROW"
    item["kind"] = found["kind"]
    for key, value in found["properties"].items():
        item[key] = value


# ------------------------------------------------------------
# Building it
# ------------------------------------------------------------

def texture_choices(map_id):
    """Each surface's shared material (one for each texture, however many surfaces use it) and
    how many meters one picture of it covers."""
    choices = json.loads((HERE / "specs" / "textures.json").read_text(encoding="utf-8"))[map_id]
    shared = {asset: photo_material(asset) for asset in sorted({choice["asset"] for choice in choices.values()})}
    materials = {surface: shared[choice["asset"]] for surface, choice in choices.items()}
    meters = {surface: choice.get("meters", 2.0) for surface, choice in choices.items()}
    return materials, meters


def leave_out_props(copies):
    """The props' copies were only for the bake; the game puts the real ones in."""
    for copy in copies:
        bpy.data.objects.remove(copy)


def leave_out_shared_pictures():
    """A true/ material keeps only its name in the export: the game uses the shared texture,
    so nobody downloads its pictures again with the map."""
    for material in bpy.data.materials:
        if material.name.startswith("true/") and material.use_nodes:
            nodes = material.node_tree.nodes
            for node in [node for node in nodes if node.type != "BSDF_PRINCIPLED" and node.type != "OUTPUT_MATERIAL"]:
                nodes.remove(node)


def build(options):
    """Builds the scene. Gives back what the bake lights, and the props' copies, which only
    the bake uses."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec = blueprint.load(options.map)
    parts = blueprint.parts_of(spec)
    materials, meters = texture_choices(options.map)
    boxes, props = place_cover(parts.boxes)
    props += place_dressing(spec, parts)
    used = sorted({surface for part in boxes for surface in part["faces"].values()})
    missing = [surface for surface in used if surface not in materials]
    if missing:
        sys.exit(f"specs/textures.json has no texture for: {', '.join(missing)}")
    walls = mesh_object(options.map, boxes, {surface: materials[surface] for surface in used}, meters)
    see_through = {surface: see_through_material(surface) for surface in SEE_THROUGH}
    glass = mesh_object(f"{options.map}_glass", parts.glass, see_through, {"glass": 2.0, "fence": 0.5})
    glass.hide_render = True
    for fixture in parts.fixtures:
        if fixture["type"] in FIXTURES and fixture["lit"]:
            add_fixture(fixture)
    props += add_fixture_looks(parts.fixtures, materials)
    add_sky(blueprint.sky_of(spec), options.map)
    blender_grime.add_grime(spec, options.cache)
    for found in parts.markers:
        add_marker(found)
    markings = blender_markings.add_markings(spec)
    return [walls, *([markings] if markings else [])], props


def main():
    options = read_options()
    out = BASE / blueprint.mod_of(options.map) / "assets" / "models"
    out.mkdir(parents=True, exist_ok=True)
    baked, props = build(options)
    if not options.no_bake:
        bake_lightmap.bake_lightmap(baked, out / f"{options.map}_lightmap.png", options.size, options.samples,
                                    margin=4, light_range=LIGHT_RANGE)
    leave_out_props(props)
    leave_out_shared_pictures()
    if options.save_blend:
        bpy.ops.wm.save_as_mainfile(filepath=str(options.save_blend))
    bake_lightmap.export_glb(out / f"{options.map}.glb", image_format="WEBP")
    print(f"Built {options.map}: {out / (options.map + '.glb')}")


main()
