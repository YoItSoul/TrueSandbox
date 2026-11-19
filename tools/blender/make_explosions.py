import json
import os
import pathlib
import shutil
import sys
import tempfile
import time

import bpy
import numpy

sys.path.append(str(pathlib.Path(__file__).parent))

import explosion_extras
import explosion_kit
import explosion_presets
import explosion_scene

ARGUMENTS = sys.argv[sys.argv.index("--") + 1:]
if not ARGUMENTS:
    raise SystemExit("Usage: blender -b --python make_explosions.py -- <output folder> [preset ...] "
                     "[--quick] [--reuse-cache] [--fire-only] [--save-blend]")
OUTPUT_FOLDER = pathlib.Path(ARGUMENTS[0]).resolve()
QUICK = "--quick" in ARGUMENTS
REUSE_CACHE = "--reuse-cache" in ARGUMENTS
FIRE_ONLY = "--fire-only" in ARGUMENTS
SAVE_BLEND = "--save-blend" in ARGUMENTS
CHOSEN = [name for name in ARGUMENTS[1:] if not name.startswith("--")]
WORK_FOLDER = pathlib.Path(os.environ.get("EXPLOSION_WORK_FOLDER", tempfile.gettempdir())) / "true_sandbox_explosions"

COLUMNS = 8
ROWS = 8
FULL_QUALITY = {"frame_pixels": 512, "oversample": 1, "samples": 64, "resolution_scale": 1.0}
QUICK_QUALITY = {"frame_pixels": 128, "oversample": 1, "samples": 32, "resolution_scale": 0.5}
QUALITY = QUICK_QUALITY if QUICK else FULL_QUALITY
JSON_NAME = "explosions.json"
SUN_STRENGTH = 3.0
LAYERS = ("fire",) if FIRE_ONLY else ("fire", "positive", "negative", "glow")


def timing_for(preset):
    frame_count = COLUMNS * ROWS
    last_frame = 1 + (frame_count - 1) * preset["frame_step"]
    fire_end = max(2, round(preset["fire_seconds"] * preset["fps"]))
    return {
        "last_frame": last_frame,
        "fade_start": round(last_frame * preset["fade_from"]),
        "fire_hold": max(1, fire_end // 3),
        "fire_end": fire_end,
    }


def bake(scene, domain, domain_settings, cache_folder):
    if (REUSE_CACHE or SAVE_BLEND) and (cache_folder / "data").exists():
        return
    if cache_folder.exists():
        shutil.rmtree(cache_folder)
    cache_folder.mkdir(parents=True)
    with bpy.context.temp_override(scene=scene, object=domain, active_object=domain, selected_objects=[domain]):
        bpy.ops.ptcache.bake_all(bake=True)
        result = bpy.ops.fluid.bake_all()
    if "FINISHED" not in result or not domain_settings.has_cache_baked_data:
        raise RuntimeError(f"Fluid bake failed: {result}")


def build_scene(name, preset, timing):
    scene = explosion_kit.clear_scene()
    scene.render.fps = preset["fps"]
    scene.frame_start = 1
    scene.frame_end = timing["last_frame"]
    scene.frame_step = preset["frame_step"]
    explosion_kit.make_camera(scene, preset["world_size"], preset["base_height"])
    suns = explosion_kit.make_direction_suns(scene, SUN_STRENGTH)
    domain, domain_settings = explosion_scene.make_domain(scene, preset)
    explosion_scene.configure_domain(domain_settings, preset, WORK_FOLDER / name / "cache", timing["last_frame"])
    emitter = explosion_scene.make_emitter(scene, preset)
    explosion_scene.configure_flow(emitter, preset)
    debris, system = explosion_scene.make_debris(scene, preset)
    explosion_scene.configure_debris_flow(debris, system, preset)
    explosion_scene.make_turbulence(scene, preset)
    explosion_scene.make_updraft(scene, preset, timing)
    material_parts = explosion_scene.make_domain_material(domain, preset, timing)
    return scene, domain, domain_settings, (material_parts, suns)


def render_layer(scene, lighting, preset, name, layer):
    explosion_scene.set_layer(*lighting, preset, layer)
    paths = explosion_kit.render_frames(scene, WORK_FOLDER / name / layer, layer)
    return [explosion_kit.shrink(explosion_kit.read_exr(path), QUALITY["oversample"]) for path in paths]


def save_atlas(frames, texture):
    size = explosion_kit.write_png(OUTPUT_FOLDER / texture, explosion_kit.pack_atlas(frames, COLUMNS, ROWS))
    print(f"Wrote {texture} ({size / 1048576:.2f} MB)")
    return texture


def save_layers(name, rendered):
    fire = explosion_kit.finish_frames([explosion_kit.fire_pixels(frame) for frame in rendered["fire"]], True)
    textures = {
        "fire": save_atlas(fire, f"{name}_fire.png"),
        "positive": f"{name}_smoke_positive.png",
        "negative": f"{name}_smoke_negative.png",
    }
    if FIRE_ONLY:
        return textures
    positive, negative = explosion_kit.lighting_maps(rendered["positive"], rendered["negative"], rendered["glow"])
    save_atlas(explosion_kit.finish_frames(positive, False), textures["positive"])
    save_atlas(explosion_kit.finish_frames(negative, False), textures["negative"])
    return textures


def layout(preset):
    return {
        "columns": COLUMNS, "rows": ROWS, "framesPerSecond": preset["fps"] / preset["frame_step"],
        "worldSize": preset["world_size"], "baseHeight": preset["base_height"],
    }


def describe(textures, preset):
    smoke_color = [round(float(value), 3) for value in explosion_kit.to_srgb(numpy.array(preset["smoke_color"]))]
    return {
        "fire": {"texture": textures["fire"], **layout(preset)},
        "smoke": {"positive": textures["positive"], "negative": textures["negative"], **layout(preset),
                  "smokeColor": smoke_color},
        "duration": round(COLUMNS * ROWS * preset["frame_step"] / preset["fps"], 3),
    }


def make_explosion(name, preset):
    started = time.time()
    preset = dict(preset, resolution=round(preset["resolution"] * QUALITY["resolution_scale"]))
    timing = timing_for(preset)
    scene, domain, domain_settings, lighting = build_scene(name, preset, timing)
    device = explosion_kit.setup_render(scene, QUALITY["frame_pixels"] * QUALITY["oversample"], QUALITY["samples"])
    bake(scene, domain, domain_settings, WORK_FOLDER / name / "cache")
    if SAVE_BLEND:
        blend = WORK_FOLDER / name / f"{name}.blend"
        bpy.ops.wm.save_as_mainfile(filepath=str(blend))
        print(f"Saved {blend}")
        return None
    baked = time.time()
    rendered = {layer: render_layer(scene, lighting, preset, name, layer) for layer in LAYERS}
    textures = save_layers(name, rendered)
    print(f"{name}: bake {baked - started:.0f} s, render {time.time() - baked:.0f} s on {device}")
    return describe(textures, preset)


def write_description(entries, variations):
    path = OUTPUT_FOLDER / JSON_NAME
    description = json.loads(path.read_text()) if path.exists() else {}
    description.update(entries)
    for base_name, entry in variations.items():
        description.setdefault("variations", {})[base_name] = [entry]
    path.write_text(json.dumps(description, indent=2) + "\n")


def make_one(name, entries, variations):
    if name == "extras":
        entries.update(explosion_extras.make_extras(OUTPUT_FOLDER, WORK_FOLDER / "extras"))
    elif SAVE_BLEND:
        base_name, seed = explosion_presets.VARIATIONS.get(name, (name, None))
        preset = explosion_presets.PRESETS[base_name]
        make_explosion(name, preset if seed is None else dict(preset, seed=seed))
    elif name in explosion_presets.PRESETS:
        entries[name] = make_explosion(name, explosion_presets.PRESETS[name])
    else:
        base_name, seed = explosion_presets.VARIATIONS[name]
        variations[base_name] = make_explosion(name, dict(explosion_presets.PRESETS[base_name], seed=seed))


def main():
    choices = [*explosion_presets.PRESETS, "extras", *explosion_presets.VARIATIONS]
    names = CHOSEN or choices
    unknown = [name for name in names if name not in choices]
    if unknown:
        raise SystemExit(f"Unknown presets: {unknown}. Choose from {choices}")
    OUTPUT_FOLDER.mkdir(parents=True, exist_ok=True)
    entries, variations = {}, {}
    for name in names:
        make_one(name, entries, variations)
        if not SAVE_BLEND:
            write_description(entries, variations)
    print(f"Made {names} in {OUTPUT_FOLDER}")


main()
