"""Run by make_barrel_fire.py inside Blender: simulates Blender's own fire (Quick Smoke, as fire) rising
from a barrel-sized disc, and renders 16 frames of it from the front, on black, into the folder
named after `--`.

    blender --background --factory-startup --python barrel_fire_blender.py -- <folder>
"""

import sys
import tempfile
from pathlib import Path

import bpy

OUT = Path(sys.argv[sys.argv.index("--") + 1])
SIZE = 256
FIRST, COUNT = 60, 16  # frames once the fire has settled into a steady flame


def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


def emitter() -> bpy.types.Object:
    bpy.ops.mesh.primitive_cylinder_add(radius=0.28, depth=0.05, location=(0, 0, 0))
    disc = bpy.context.active_object
    bpy.ops.object.quick_smoke(style="FIRE")
    disc.hide_render = True
    flow = next(m for m in disc.modifiers if m.type == "FLUID").flow_settings
    flow.fuel_amount = 1.4
    flow.subframes = 2
    return disc


def domain() -> bpy.types.Object:
    found = [o for o in bpy.data.objects if any(m.type == "FLUID" and m.fluid_type == "DOMAIN" for m in o.modifiers)]
    box = found[0]
    box.location = (0, 0, 1.1)
    box.scale = (0.7, 0.7, 1.2)
    settings = next(m for m in box.modifiers if m.type == "FLUID").domain_settings
    settings.resolution_max = 96
    # Swirl and fine detail, and fuel that burns fast, for short, lively tongues of flame.
    settings.vorticity = 0.4
    settings.use_noise = True
    settings.noise_scale = 2
    settings.burning_rate = 0.9
    settings.flame_vorticity = 0.6
    settings.flame_smoke = 0.3
    settings.cache_frame_start = 1
    settings.cache_frame_end = FIRST + COUNT
    settings.cache_directory = tempfile.mkdtemp(prefix="barrel_fire_")
    # Replay simulates as the frames go by, which works without Blender's window.
    settings.cache_type = "REPLAY"
    return box


def glow(box: bpy.types.Object):
    """The fire's own shader, from Quick Smoke, burning brighter and its smoke thinner, so the hot
    middle shows bright and the edges dark on black."""
    for slot in box.material_slots:
        for node in slot.material.node_tree.nodes:
            if node.type == "PRINCIPLED_VOLUME":
                node.inputs["Blackbody Intensity"].default_value = 2.5
                node.inputs["Density"].default_value = 2.0


def camera():
    bpy.ops.object.camera_add(location=(0, -5, 0.95), rotation=(1.5708, 0, 0))
    cam = bpy.context.active_object
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.0
    bpy.context.scene.camera = cam


def render():
    scene = bpy.context.scene
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    scene.render.resolution_x = scene.render.resolution_y = SIZE
    scene.render.film_transparent = False
    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.0
    scene.view_settings.view_transform = "Standard"
    OUT.mkdir(parents=True, exist_ok=True)
    # Every frame in order, so the fire simulates; the last COUNT are rendered.
    for frame in range(1, FIRST + COUNT):
        scene.frame_set(frame)
        if frame >= FIRST:
            scene.render.filepath = str(OUT / f"fire_{frame - FIRST:02d}.png")
            bpy.ops.render.render(write_still=True)


clear()
emitter()
box = domain()
bpy.context.scene.frame_end = FIRST + COUNT
glow(box)
camera()
render()
