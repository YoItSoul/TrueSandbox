import math
import pathlib
import re

import bmesh
import bpy
import mathutils

SPACING_IN_BLEND_METERS = 1.0
TUBE_SIDES = 24
ALONG_Y = mathutils.Matrix.Rotation(math.radians(-90.0), 4, "X")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_image(name, pixels_per_side, color_at, folder):
    image = bpy.data.images.new(name, pixels_per_side, pixels_per_side)
    pixels = []
    for row in range(pixels_per_side):
        for column in range(pixels_per_side):
            pixels.extend((*color_at(column, row), 1.0))
    image.pixels.foreach_set(pixels)
    folder.mkdir(parents=True, exist_ok=True)
    image.filepath_raw = str(folder / f"{name}.png")
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


def make_material(name, image, roughness):
    material = bpy.data.materials.new(name)
    nodes = material.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    material.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = roughness
    return material


def box_map(mesh, size, meters_per_tile):
    uv_layer = mesh.loops.layers.uv.verify()
    half = [length / 2 for length in size]
    for face in mesh.faces:
        normal = [abs(component) for component in face.normal]
        dominant = normal.index(max(normal))
        across = [axis for axis in range(3) if axis != dominant]
        for loop in face.loops:
            point = loop.vert.co
            loop[uv_layer].uv = (
                (point[across[0]] + half[across[0]]) / meters_per_tile,
                (point[across[1]] + half[across[1]]) / meters_per_tile,
            )


def make_box_mesh(size):
    mesh = bmesh.new()
    bmesh.ops.create_cube(mesh, size=1.0)
    for vertex in mesh.verts:
        vertex.co = (vertex.co.x * size[0], vertex.co.y * size[1], vertex.co.z * size[2])
    return mesh


def make_ramp_mesh(size):
    x, y, z = size[0] / 2, size[1] / 2, size[2] / 2
    mesh = bmesh.new()
    corners = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, y, z), (x, y, z)]
    verts = [mesh.verts.new(corner) for corner in corners]
    for face in [(0, 3, 2, 1), (2, 3, 4, 5), (0, 1, 5, 4), (1, 2, 5), (0, 4, 3)]:
        mesh.faces.new([verts[index] for index in face])
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
    return mesh


def make_object(name, mesh, material):
    data = bpy.data.meshes.new(name)
    mesh.to_mesh(data)
    mesh.free()
    data.materials.append(material)
    model = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(model)
    return model


def export_glb(model, models_folder):
    models_folder.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    model.select_set(True)
    bpy.context.view_layer.objects.active = model
    bpy.ops.export_scene.gltf(
        filepath=str(models_folder / f"{model.name}.glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
    )


def manifest_entry(name, collision, mass, surface=None):
    surface_line = f'surface = "{surface}"\n' if surface else ""
    return f'[[model]]\nname = "{name}"\nfile = "models/{name}.glb"\ncollision = "{collision}"\nmass = {mass}\n{surface_line}'


def save_mod_assets(made, entries, output_folder, blend_name):
    assets_folder = output_folder / "assets"
    for model, size in made:
        export_glb(model, assets_folder / "models")
    (assets_folder / "models.toml").write_text("\n".join(entries), encoding="utf-8", newline="\n")
    position = 0.0
    for model, size in made:
        model.location.x = position + size[0] / 2
        position += size[0] + SPACING_IN_BLEND_METERS
    source_folder = output_folder / "source"
    source_folder.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(source_folder / blend_name))


def make_look(name, color, roughness, metallic=0.0, glow=0.0):
    """A plain material: a color, how rough it is, how metal, and how strongly it glows."""
    material = bpy.data.materials.new(name)
    shader = material.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    if glow > 0.0:
        shader.inputs["Emission Color"].default_value = (*color, 1.0)
        shader.inputs["Emission Strength"].default_value = glow
    return material


def box(size, at, look):
    """A block part: its size and middle in meters, and its look's name."""
    return ("box", size, at, look)


def tube(radius, length, at, look, along="y"):
    """A round part along Blender's y (forward) or z (up)."""
    return ("tube", (radius, length, along), at, look)


def _part_mesh(shape, size, at):
    mesh = bmesh.new()
    place = mathutils.Matrix.Translation(at)
    if shape == "box":
        bmesh.ops.create_cube(mesh, size=1.0, matrix=place @ mathutils.Matrix.Diagonal((*size, 1.0)))
        return mesh
    radius, length, along = size
    turn = ALONG_Y if along == "y" else mathutils.Matrix.Identity(4)
    made = bmesh.ops.create_cone(mesh, cap_ends=True, segments=TUBE_SIDES, radius1=radius, radius2=radius,
                                 depth=length, matrix=place @ turn)
    for face in {face for vertex in made["verts"] for face in vertex.link_faces}:
        face.smooth = len(face.verts) == 4
    return mesh


def parts_model(name, parts, looks):
    """One object made of block and tube parts, each with its own look, with its middle at the
    origin. Gives back the object and its size."""
    pieces = []
    for shape, size, at, look in parts:
        data = bpy.data.meshes.new(f"{name}_part")
        mesh = _part_mesh(shape, size, at)
        mesh.to_mesh(data)
        mesh.free()
        data.materials.append(looks[look])
        piece = bpy.data.objects.new(f"{name}_part", data)
        bpy.context.scene.collection.objects.link(piece)
        pieces.append(piece)
    bpy.ops.object.select_all(action="DESELECT")
    for piece in pieces:
        piece.select_set(True)
    bpy.context.view_layer.objects.active = pieces[0]
    bpy.ops.object.join()
    model = bpy.context.view_layer.objects.active
    model.name = name
    model.data.name = name
    corners = [mathutils.Vector(corner) for corner in model.bound_box]
    low = mathutils.Vector([min(corner[axis] for corner in corners) for axis in range(3)])
    high = mathutils.Vector([max(corner[axis] for corner in corners) for axis in range(3)])
    middle = (low + high) / 2
    for vertex in model.data.vertices:
        vertex.co -= middle
    return model, tuple(high - low)


def keep_manifest_entry(models_toml, name, entry):
    """Puts one model's entry in a mod's models.toml, in place of an older one with its name, and
    leaves the other entries as they are."""
    text = models_toml.read_text(encoding="utf-8") if models_toml.exists() else ""
    older = re.compile(r'\[\[model\]\]\nname = "' + re.escape(name) + r'"\n.*?(?=\n\s*(?:#[^\n]*\n)*\[\[model\]\]|\Z)', re.S)
    kept = older.sub("", text).rstrip()
    models_toml.parent.mkdir(parents=True, exist_ok=True)
    models_toml.write_text((kept + "\n\n" if kept else "") + entry.strip() + "\n", encoding="utf-8", newline="\n")
