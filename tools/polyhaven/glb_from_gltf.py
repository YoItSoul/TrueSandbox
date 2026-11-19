import json
import pathlib
import struct
import sys

import bpy
import mathutils

ARGUMENTS = sys.argv[sys.argv.index("--") + 1 :]
GLTF_FILE = pathlib.Path(ARGUMENTS[0]).resolve()
GLB_FILE = pathlib.Path(ARGUMENTS[1]).resolve()
MODEL_NAME = ARGUMENTS[2]


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_gltf():
    bpy.ops.import_scene.gltf(filepath=str(GLTF_FILE))


def mesh_objects():
    return [thing for thing in bpy.context.scene.objects if thing.type == "MESH"]


def bake_world_transform(model):
    world = model.matrix_world.copy()
    model.data = model.data.copy()
    model.parent = None
    model.data.transform(world)
    model.matrix_world.identity()


def remove_everything_but(kept):
    for thing in list(bpy.context.scene.objects):
        if thing not in kept:
            bpy.data.objects.remove(thing, do_unlink=True)


def join_into_one(models):
    bpy.ops.object.select_all(action="DESELECT")
    for model in models:
        model.select_set(True)
    bpy.context.view_layer.objects.active = models[0]
    if len(models) > 1:
        bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = MODEL_NAME
    joined.data.name = MODEL_NAME
    return joined


def lowest_and_highest_corners(model):
    corners = [corner for corner in model.bound_box]
    lowest = [min(corner[axis] for corner in corners) for axis in range(3)]
    highest = [max(corner[axis] for corner in corners) for axis in range(3)]
    return lowest, highest


def move_origin_to_center(model):
    lowest, highest = lowest_and_highest_corners(model)
    center = mathutils.Vector([(low + high) / 2 for low, high in zip(lowest, highest)])
    model.data.transform(mathutils.Matrix.Translation(-center))
    model.data.update()


def size_in_meters(model):
    lowest, highest = lowest_and_highest_corners(model)
    return [high - low for low, high in zip(lowest, highest)]


# Props share the screen with everything else, so 1K pictures are plenty.
LARGEST_PICTURE = 1024


# A see-through mask can come in as a one-channel picture, which WebP can't
# hold, so each picture whose alpha is used is copied into a fresh color one.
def give_masks_full_color():
    for material in bpy.data.materials:
        if not material.node_tree:
            continue
        for node in material.node_tree.nodes:
            if node.type != "TEX_IMAGE" or not node.image or not node.outputs["Alpha"].links:
                continue
            old = node.image
            wide = bpy.data.images.new(old.name + "_rgba", old.size[0], old.size[1], alpha=True)
            wide.pixels.foreach_set(old.pixels[:])
            node.image = wide


# Cuts big pictures down and packs them, so the export uses the cut copy
# instead of reading the full-size file from disk again.
def shrink_pictures():
    give_masks_full_color()
    for image in bpy.data.images:
        if image.size[0] == 0:
            continue
        if max(image.size) > LARGEST_PICTURE:
            scale = LARGEST_PICTURE / max(image.size)
            image.scale(max(1, round(image.size[0] * scale)), max(1, round(image.size[1] * scale)))
        image.pack()


def write_glb(picture_format):
    bpy.ops.export_scene.gltf(
        filepath=str(GLB_FILE),
        export_format="GLB",
        export_image_format=picture_format,
        export_image_quality=85,
        use_selection=True,
        export_apply=True,
    )


# Blender leaves a picture out when WebP can't hold it (a see-through mask
# with one channel), and Godot refuses a file with a picture missing.
def every_picture_written():
    data = GLB_FILE.read_bytes()
    length = struct.unpack("<I", data[12:16])[0]
    textures = json.loads(data[20 : 20 + length]).get("textures", [])
    return all("source" in texture or "source" in texture.get("extensions", {}).get("EXT_texture_webp", {})
               for texture in textures)


def export_glb(model):
    shrink_pictures()
    GLB_FILE.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    model.select_set(True)
    bpy.context.view_layer.objects.active = model
    write_glb("WEBP")
    if not every_picture_written():
        write_glb("AUTO")


def main():
    clear_scene()
    import_gltf()
    models = mesh_objects()
    if not models:
        raise SystemExit(f"{GLTF_FILE.name} has no mesh in it.")
    for model in models:
        bake_world_transform(model)
    remove_everything_but(models)
    joined = join_into_one(models)
    move_origin_to_center(joined)
    export_glb(joined)
    width, depth, height = size_in_meters(joined)
    print(f"MODEL_SIZE_METERS {width:.4f} {depth:.4f} {height:.4f}")


main()
