# Builds the rubber ball: a smooth sphere 22 cm across (a playground ball),
# in a light rubber the paint color tints. Run with Blender:
#   blender --background --python make_rubber_ball.py -- <output.glb>
import sys

import bpy

RADIUS = 0.11
output = sys.argv[sys.argv.index("--") + 1]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=RADIUS)
ball = bpy.context.active_object
ball.name = "rubber_ball"
bpy.ops.object.shade_smooth()

rubber = bpy.data.materials.new("rubber")
rubber.use_nodes = True
shader = rubber.node_tree.nodes["Principled BSDF"]
shader.inputs["Base Color"].default_value = (0.85, 0.85, 0.85, 1.0)
shader.inputs["Roughness"].default_value = 0.55
ball.data.materials.append(rubber)

bpy.ops.export_scene.gltf(filepath=output, export_format="GLB", use_selection=False)
