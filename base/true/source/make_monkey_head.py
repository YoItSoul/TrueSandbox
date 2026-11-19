# Builds the monkey head: Blender's own test monkey (Add > Mesh > Monkey),
# smoothed twice and shaded smooth so it holds up close, 40 cm across with its
# ears, in a plain glazed ceramic like a figurine. Its middle is at the origin.
# Run with Blender:
#   blender --background --python make_monkey_head.py -- <output.glb>
# then cut its pieces with tools/blender/break_into_pieces.py (see the README).
import sys

import bpy
from mathutils import Vector

WIDTH = 0.4
SMOOTHING_LEVELS = 2
GLAZE_COLOR = (0.82, 0.8, 0.76, 1.0)
GLAZE_ROUGHNESS = 0.25
output = sys.argv[sys.argv.index("--") + 1]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.mesh.primitive_monkey_add()
head = bpy.context.active_object
head.name = "monkey_head"

smoothing = head.modifiers.new("Subdivision", "SUBSURF")
smoothing.levels = SMOOTHING_LEVELS
smoothing.render_levels = SMOOTHING_LEVELS
bpy.ops.object.modifier_apply(modifier=smoothing.name)

corners = [Vector(corner) for corner in head.bound_box]
low = Vector(tuple(min(corner[axis] for corner in corners) for axis in range(3)))
high = Vector(tuple(max(corner[axis] for corner in corners) for axis in range(3)))
for vertex in head.data.vertices:
    vertex.co = (vertex.co - (low + high) / 2) * (WIDTH / (high.x - low.x))
bpy.ops.object.shade_smooth()

glaze = bpy.data.materials.new("glazed_ceramic")
shader = glaze.node_tree.nodes["Principled BSDF"]
shader.inputs["Base Color"].default_value = GLAZE_COLOR
shader.inputs["Roughness"].default_value = GLAZE_ROUGHNESS
head.data.materials.append(glaze)

bpy.ops.export_scene.gltf(filepath=output, export_format="GLB", use_selection=False)
