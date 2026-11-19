"""Makes the Raptor drone's missile: a slim body, a pointed nose, four fins, and a nozzle.

    blender --background --python modding/base/drones/source/make_missile.py

About 0.7 m long, pointing along Blender's +Y, which is the game's forward once exported.
Writes assets/models/missile.glb next to this folder.
"""

import math
import pathlib

import bpy

OUT = pathlib.Path(__file__).resolve().parents[1] / "assets" / "models" / "missile.glb"

LENGTH = 0.62
RADIUS = 0.045
NOSE = 0.12


def material(name, color, metallic, roughness, glow=None):
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    shader = made.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    if glow:
        shader.inputs["Emission Color"].default_value = (*glow, 1.0)
        shader.inputs["Emission Strength"].default_value = 8.0
    return made


def along_y(item):
    item.rotation_euler = (math.radians(-90), 0, 0)


def add_body(paint):
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=RADIUS, depth=LENGTH)
    body = bpy.context.object
    along_y(body)
    body.data.materials.append(paint)
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=RADIUS, depth=NOSE,
                                    location=(0, LENGTH / 2 + NOSE / 2, 0))
    nose = bpy.context.object
    along_y(nose)
    nose.data.materials.append(paint)
    return [body, nose]


def add_band(stripe):
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=RADIUS * 1.02, depth=0.03,
                                        location=(0, LENGTH / 2 - 0.06, 0))
    band = bpy.context.object
    along_y(band)
    band.data.materials.append(stripe)
    return [band]


def add_fins(paint):
    fins = []
    for turn in range(4):
        angle = math.radians(45 + turn * 90)
        bpy.ops.mesh.primitive_cube_add(size=1)
        fin = bpy.context.object
        fin.scale = (0.006, 0.09, 0.05)
        fin.rotation_euler = (0, angle, 0)
        offset = RADIUS + 0.025
        fin.location = (math.sin(angle) * offset, -LENGTH / 2 + 0.06, math.cos(angle) * offset)
        fin.data.materials.append(paint)
        fins.append(fin)
    return fins


def add_nozzle(dark, flame):
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=RADIUS * 0.7, radius2=RADIUS * 0.9,
                                    depth=0.05, location=(0, -LENGTH / 2 - 0.025, 0))
    nozzle = bpy.context.object
    along_y(nozzle)
    nozzle.data.materials.append(dark)
    bpy.ops.mesh.primitive_circle_add(vertices=16, radius=RADIUS * 0.6, fill_type="NGON",
                                      location=(0, -LENGTH / 2 - 0.049, 0))
    glow = bpy.context.object
    glow.rotation_euler = (math.radians(90), 0, 0)
    glow.data.materials.append(flame)
    return [nozzle, glow]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    paint = material("missile_paint", (0.32, 0.34, 0.33), 0.6, 0.45)
    stripe = material("missile_stripe", (0.85, 0.55, 0.12), 0.2, 0.5)
    dark = material("missile_nozzle", (0.05, 0.05, 0.05), 0.9, 0.35)
    flame = material("missile_flame", (1.0, 0.6, 0.25), 0.0, 1.0, glow=(1.0, 0.55, 0.2))
    parts = add_body(paint) + add_band(stripe) + add_fins(paint) + add_nozzle(dark, flame)
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    bpy.ops.object.shade_smooth()
    bpy.context.object.name = "missile"
    OUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB")
    print(f"MISSILE {OUT}")


main()
