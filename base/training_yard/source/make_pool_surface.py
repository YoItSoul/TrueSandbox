# Builds the training yard pool's water surface: a flat 5 by 5 m sheet,
# finely split so the water shader's waves have points to move. The map
# gives it the "water" material. Run with Blender:
#   blender --background --python make_pool_surface.py -- <output.glb>
import sys

import bpy

SIZE = 5.0
CUTS = 24
output = sys.argv[sys.argv.index("--") + 1]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.mesh.primitive_grid_add(x_subdivisions=CUTS, y_subdivisions=CUTS, size=SIZE)
bpy.context.active_object.name = "pool_surface"
bpy.ops.export_scene.gltf(filepath=output, export_format="GLB", use_selection=False)
