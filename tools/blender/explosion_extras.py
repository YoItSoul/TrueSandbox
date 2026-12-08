import bmesh
import bpy
import numpy

import explosion_kit
import explosion_scene

SPARK_PIXELS = 64
PUFF_COLUMNS = 4
PUFF_ROWS = 4
PUFF_PIXELS = 128
PUFF_OVERSAMPLE = 2
PUFF_SAMPLES = 128
PUFF_COLOR = (0.46, 0.41, 0.35)
PUFF_FRAME_SIZE = 1.9
SPARK_GLOW = (1.0, 0.72, 0.38)
LAST_PUFF = PUFF_COLUMNS * PUFF_ROWS
SMALL_PUFF = {
    "entry": "dustPuff",
    "roughness": 2.5,
    "radius": [(1, 0.4), (LAST_PUFF // 2, 0.65), (LAST_PUFF, 0.75)],
    "strength": [(1, 8.0), (LAST_PUFF // 2, 3.0), (LAST_PUFF, 0.0)],
}
BIG_CLOUD = {
    "entry": "dustCloud",
    "roughness": 1.6,
    "radius": [(1, 0.6), (LAST_PUFF // 2, 0.82), (LAST_PUFF, 0.9)],
    "strength": [(1, 5.0), (LAST_PUFF // 2, 2.5), (LAST_PUFF, 0.6)],
}


def make_spark(folder):
    steps = numpy.arange(SPARK_PIXELS, dtype=numpy.float32) - (SPARK_PIXELS - 1) / 2.0
    across, along = numpy.meshgrid(steps, steps)
    distance = numpy.sqrt(across ** 2 + along ** 2)
    core = numpy.exp(-(distance / 2.5) ** 2)
    halo = numpy.exp(-(distance / 8.0) ** 2) * 0.55
    streak = numpy.exp(-(across / 1.6) ** 2) * numpy.exp(-(along / 8.0) ** 2) * 0.7
    glow = numpy.clip(halo + streak, 0.0, 1.0)[..., None] * numpy.array(SPARK_GLOW, dtype=numpy.float32)
    light = numpy.clip(glow + core[..., None], 0.0, 1.0)
    color = explosion_kit.to_srgb(light)
    pixels = numpy.concatenate([color, color.max(axis=2, keepdims=True)], axis=2)
    explosion_kit.write_png(folder / "spark.png", pixels)
    return {"spark": {"texture": "spark.png"}}


def puff_density(tree, radius, strength, roughness):
    coordinates = tree.nodes.new("ShaderNodeTexCoord")
    length = tree.nodes.new("ShaderNodeVectorMath")
    length.operation = "LENGTH"
    tree.links.new(coordinates.outputs["Object"], length.inputs[0])
    noise = tree.nodes.new("ShaderNodeTexNoise")
    noise.noise_dimensions = "4D"
    noise.inputs["Scale"].default_value = roughness
    noise.inputs["Detail"].default_value = 6.0
    tree.links.new(coordinates.outputs["Object"], noise.inputs["Vector"])
    explosion_scene.key_value(noise.inputs["W"], [(1, 0.0), (PUFF_COLUMNS * PUFF_ROWS, 1.2)])
    inside = explosion_scene.math_node(tree, "DIVIDE", length.outputs["Value"], radius)
    shape = explosion_scene.math_node(tree, "SUBTRACT", 1.0, inside)
    wobble = explosion_scene.math_node(tree, "SUBTRACT", noise.outputs["Fac"], 0.5)
    rough = explosion_scene.math_node(tree, "MULTIPLY_ADD", wobble, 1.4)
    tree.links.new(shape, rough.node.inputs[2])
    clamped = explosion_scene.math_node(tree, "MAXIMUM", rough, 0.0)
    return explosion_scene.math_node(tree, "MULTIPLY", clamped, strength)


def make_puff_object(scene, look):
    mesh = bmesh.new()
    bmesh.ops.create_cube(mesh, size=3.0)
    puff = explosion_scene.make_mesh_object(scene, "Puff", mesh)
    material = bpy.data.materials.new("Puff")
    tree = material.node_tree
    tree.nodes.clear()
    shader = tree.nodes.new("ShaderNodeVolumePrincipled")
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs[0], output.inputs["Volume"])
    shader.inputs["Color"].default_value = (*PUFF_COLOR, 1.0)
    shader.inputs["Density Attribute"].default_value = ""
    radius = explosion_scene.value_node(tree, 0.3)
    strength = explosion_scene.value_node(tree, 1.0)
    explosion_scene.key_value(radius, [(frame, size) for frame, size in look["radius"]])
    explosion_scene.key_value(strength, [(frame, amount) for frame, amount in look["strength"]])
    tree.links.new(puff_density(tree, radius, strength, look["roughness"]), shader.inputs["Density"])
    puff.data.materials.append(material)
    return puff


def make_dust_puff(folder, work_folder, name, look):
    scene = explosion_kit.clear_scene()
    scene.frame_start = 1
    scene.frame_end = PUFF_COLUMNS * PUFF_ROWS
    explosion_kit.make_camera(scene, PUFF_FRAME_SIZE, 0.5)
    explosion_kit.make_daylight(scene, 4.0, 0.6)
    make_puff_object(scene, look)
    explosion_kit.setup_render(scene, PUFF_PIXELS * PUFF_OVERSAMPLE, PUFF_SAMPLES)
    paths = explosion_kit.render_frames(scene, work_folder, name)
    frames = [explosion_kit.smoke_pixels(explosion_kit.shrink(explosion_kit.read_exr(path), PUFF_OVERSAMPLE))
              for path in paths]
    frames = explosion_kit.finish_frames(frames, False)
    atlas = explosion_kit.pack_atlas(frames, PUFF_COLUMNS, PUFF_ROWS)
    explosion_kit.write_png(folder / f"{name}.png", atlas)
    return {look["entry"]: {"texture": f"{name}.png", "columns": PUFF_COLUMNS, "rows": PUFF_ROWS}}


def make_extras(folder, work_folder):
    entries = make_spark(folder)
    entries.update(make_dust_puff(folder, work_folder, "dust_puff", SMALL_PUFF))
    entries.update(make_dust_puff(folder, work_folder, "dust_cloud", BIG_CLOUD))
    return entries
