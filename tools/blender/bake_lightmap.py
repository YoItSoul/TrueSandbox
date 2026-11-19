"""Bake a map's lighting in Blender and export it for True Sandbox.

Run it on your map's .blend file:

    blender my_map.blend --background --python bake_lightmap.py -- --out assets/models --name my_map

It does five things:

1. Gives every mesh a second UV map, "Lightmap": flat areas as islands, all packed into one picture.
2. Bakes the light falling on every surface (direct and bounced, no surface color) with Cycles.
3. Saves that as <name>_lightmap.png. With --range above 1 the picture holds light brighter than
   white too (RGBM: the alpha says how much to multiply the color by, up to the range), so
   bright lamps don't clip; list the same range as lightmap_range in models.toml.
4. Marks every light it baked with the custom property `baked`, so the game doesn't light it a
   second time. A light with the custom property `live` set is left out of the bake and stays a
   real light in the game (use it for lights that flicker or that scripts switch off).
5. Exports <name>.glb with both UV maps, the lights, and their properties.

Then list the model in your mod's assets/models.toml with `lightmap = "models/<name>_lightmap.png"`.

It uses the graphics card for Cycles when there is one. Other scripts can import it and call
bake_lightmap() and export_glb() (build_in_blender.py for the Proving Grounds maps does).
"""

from __future__ import annotations

import argparse
import math
import pathlib
import sys

import bpy
import numpy

LIGHTMAP_UV = "Lightmap"
BAKE_IMAGE = "TrueSandboxLightmap"


def read_options() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Bake a map's lightmap for True Sandbox.")
    parser.add_argument("--out", type=pathlib.Path, required=True, help="Folder for the .glb and the lightmap.")
    parser.add_argument("--name", required=True, help="File name for the map, without an extension.")
    parser.add_argument("--size", type=int, default=2048, help="Lightmap size in pixels (square).")
    parser.add_argument("--samples", type=int, default=256, help="Cycles samples; more is smoother and slower.")
    parser.add_argument("--margin", type=int, default=4, help="Pixels around each island, so edges don't bleed.")
    parser.add_argument("--range", type=float, default=1.0, help="Brightest light the picture keeps, as a multiple of white.")
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return parser.parse_args(arguments)


def map_meshes() -> list[bpy.types.Object]:
    return [item for item in bpy.context.scene.objects if item.type == "MESH" and not item.hide_render]


def add_lightmap_uvs(meshes: list[bpy.types.Object], margin_pixels: int, size: int) -> None:
    for mesh in meshes:
        layers = mesh.data.uv_layers
        if not layers:
            layers.new(name="UVMap")
        if LIGHTMAP_UV not in layers:
            layers.new(name=LIGHTMAP_UV)
        layers.active = layers[LIGHTMAP_UV]
    bpy.ops.object.select_all(action="DESELECT")
    for mesh in meshes:
        mesh.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    # Flat areas become one island each (smart project), then every island of every mesh is
    # packed into one picture at the same detail. The margin is a share of the picture: enough
    # for the bake's pixel margin on both sides.
    share = min(0.2, max(0.001, 2.0 * margin_pixels / size))
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=share, area_weight=0.0,
                             correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.pack_islands(rotate=True, margin=share)
    bpy.ops.object.mode_set(mode="OBJECT")


def bake_target(meshes: list[bpy.types.Object], size: int, is_high_range: bool = False) -> bpy.types.Image:
    image = bpy.data.images.new(BAKE_IMAGE, width=size, height=size, alpha=False, float_buffer=is_high_range)
    for mesh in meshes:
        if not mesh.data.materials:
            mesh.data.materials.append(bpy.data.materials.new(f"{mesh.name}_surface"))
        for material in mesh.data.materials:
            material.use_nodes = True
            nodes = material.node_tree.nodes
            node = nodes.get(BAKE_IMAGE) or nodes.new("ShaderNodeTexImage")
            node.name = BAKE_IMAGE
            node.image = image
            nodes.active = node
    return image


def is_built_in(name: str) -> bool:
    """Graphics built into the processor, like "AMD Radeon(TM) Graphics" or "Intel(R) UHD
    Graphics 770", as opposed to a card with a model name."""
    plain_name = name.endswith("Graphics") and not any(character.isdigit() for character in name)
    return plain_name or "UHD Graphics" in name or "Iris" in name


def use_graphics_card() -> None:
    preferences = bpy.context.preferences.addons["cycles"].preferences
    for kind in ("OPTIX", "CUDA", "HIP", "ONEAPI", "METAL"):
        try:
            preferences.compute_device_type = kind
        except TypeError:
            continue
        preferences.get_devices()
        # The list holds every kind of card at once, so only the ones of this
        # kind count: an AMD card listed while trying OPTIX would leave Cycles
        # with no OPTIX card, and it quietly bakes on the processor instead.
        cards = [device for device in preferences.devices if device.type == kind]
        # A processor's built-in graphics only slows a real card down.
        cards = [card for card in cards if not is_built_in(card.name)] or cards
        if cards:
            for device in preferences.devices:
                device.use = device in cards
            bpy.context.scene.cycles.device = "GPU"
            print(f"Baking on {', '.join(device.name for device in cards)} ({kind})", flush=True)
            return
    print("No graphics card Cycles can use; baking on the processor", flush=True)


def bake(samples: int, margin: int) -> None:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    use_graphics_card()
    scene.cycles.samples = samples
    scene.render.bake.use_pass_color = False
    scene.render.bake.use_pass_direct = True
    scene.render.bake.use_pass_indirect = True
    scene.render.bake.margin = margin
    bpy.ops.object.bake(type="DIFFUSE", uv_layer=LIGHTMAP_UV)


def mark_lights() -> None:
    for light in [item for item in bpy.context.scene.objects if item.type == "LIGHT"]:
        if light.get("live"):
            continue
        light["baked"] = True


def keep_live_lights_out_of_the_bake() -> list[bpy.types.Object]:
    hidden = []
    for light in [item for item in bpy.context.scene.objects if item.type == "LIGHT"]:
        if light.get("live") and not light.hide_render:
            light.hide_render = True
            hidden.append(light)
    return hidden


def remove_bake_nodes(meshes: list[bpy.types.Object]) -> None:
    for mesh in meshes:
        for material in mesh.data.materials:
            node = material.node_tree.nodes.get(BAKE_IMAGE)
            if node:
                material.node_tree.nodes.remove(node)
        mesh.data.uv_layers.active = mesh.data.uv_layers[0]


def save_high_range(image: bpy.types.Image, path: pathlib.Path, light_range: float) -> None:
    """Writes the float bake as an 8-bit RGBM picture: color times alpha times range is the light."""
    import numpy

    size = image.size[0] * image.size[1]
    pixels = numpy.empty(size * 4, dtype=numpy.float32)
    image.pixels.foreach_get(pixels)
    light = pixels.reshape(size, 4)[:, :3] / light_range
    scale = numpy.clip(numpy.ceil(light.max(axis=1) * 255.0) / 255.0, 1.0 / 255.0, 1.0)
    color = numpy.clip(light / scale[:, None], 0.0, 1.0)
    encoded = numpy.where(color <= 0.0031308, color * 12.92, 1.055 * numpy.power(color, 1.0 / 2.4) - 0.055)
    out = bpy.data.images.new(f"{BAKE_IMAGE}_rgbm", width=image.size[0], height=image.size[1], alpha=True)
    out.colorspace_settings.name = "Non-Color"
    out.alpha_mode = "STRAIGHT"
    out.pixels.foreach_set(numpy.concatenate([encoded, scale[:, None]], axis=1).ravel())
    out.filepath_raw = str(path)
    out.file_format = "PNG"
    out.save()


def bake_lightmap(meshes: list[bpy.types.Object], path: pathlib.Path, size: int, samples: int, margin: int,
                  light_range: float = 1.0) -> None:
    """Lightmap UVs, the bake, and the saved picture, for these meshes."""
    add_lightmap_uvs(meshes, margin, size)
    image = bake_target(meshes, size, light_range > 1.0)
    hidden = keep_live_lights_out_of_the_bake()
    bake(samples, margin)
    for light in hidden:
        light.hide_render = False
    if light_range > 1.0:
        save_high_range(image, path, light_range)
    else:
        image.filepath_raw = str(path)
        image.file_format = "PNG"
        image.save()
    remove_bake_nodes(meshes)
    mark_lights()


def widen_gray_pictures() -> None:
    """Gray pictures become color ones, which every image format can write (WebP can't do gray)."""
    for image in list(bpy.data.images):
        width, height = image.size
        if image.channels != 1 or width * height == 0:
            continue
        values = numpy.empty(len(image.pixels), dtype=numpy.float32)
        image.pixels.foreach_get(values)
        if values.size == width * height:
            values = numpy.stack([values, values, values, numpy.ones_like(values)], axis=1)
        wide = bpy.data.images.new(f"{image.name}_color", width, height, alpha=False)
        wide.colorspace_settings.name = image.colorspace_settings.name
        wide.pixels.foreach_set(values.ravel())
        image.user_remap(wide)


def export_glb(path: pathlib.Path, image_format: str = "AUTO") -> None:
    if image_format == "WEBP":
        widen_gray_pictures()
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        export_lights=True,
        export_extras=True,
        export_image_format=image_format,
        use_selection=False,
    )


def main() -> None:
    options = read_options()
    options.out.mkdir(parents=True, exist_ok=True)
    meshes = map_meshes()
    if not meshes:
        sys.exit("There are no meshes to bake in this file.")
    lightmap = options.out / f"{options.name}_lightmap.png"
    bake_lightmap(meshes, lightmap, options.size, options.samples, options.margin, options.range)
    export_glb(options.out / f"{options.name}.glb")
    print(f"Baked {lightmap.name} and exported {options.name}.glb to {options.out}")


if __name__ == "__main__":
    main()
