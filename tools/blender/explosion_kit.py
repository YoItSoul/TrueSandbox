import math
import pathlib
import struct
import zlib

import bpy
import numpy

GPU_NAME_HINT = "RX"
EDGE_FADE_PIXELS = 4
TAIL_FADE_FRAMES = 4
FIRE_EXPOSURE = 1.0
VOLUME_STEP_RATE = 2.0
SMALLEST_ALPHA = 1.0 / 255.0
SOLID_ALPHA = 0.2
MAP_PEAK = 0.85
LUMINANCE = numpy.array([0.2126, 0.7152, 0.0722], dtype=numpy.float32)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("World")
    return scene


def use_gpu(scene):
    preferences = bpy.context.preferences.addons["cycles"].preferences
    preferences.compute_device_type = "HIP"
    preferences.get_devices()
    chosen = [device for device in preferences.devices if device.type == "HIP" and GPU_NAME_HINT in device.name]
    for device in preferences.devices:
        device.use = device in chosen
    if not chosen:
        preferences.compute_device_type = "NONE"
        scene.cycles.device = "CPU"
        return "CPU"
    scene.cycles.device = "GPU"
    return chosen[0].name


def setup_render(scene, pixels, samples):
    scene.render.engine = "CYCLES"
    device = use_gpu(scene)
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.use_denoising = True
    scene.cycles.denoiser = "OPENIMAGEDENOISE"
    scene.cycles.denoising_use_gpu = device != "CPU"
    scene.cycles.volume_bounces = 1
    scene.cycles.max_bounces = 4
    scene.cycles.volume_biased = True
    scene.cycles.volume_step_rate = VOLUME_STEP_RATE
    scene.render.film_transparent = True
    scene.render.resolution_x = pixels
    scene.render.resolution_y = pixels
    scene.render.resolution_percentage = 100
    scene.render.use_persistent_data = True
    settings = scene.render.image_settings
    settings.file_format = "OPEN_EXR"
    settings.color_mode = "RGBA"
    settings.color_depth = "16"
    settings.exr_codec = "ZIP"
    return device


def make_camera(scene, world_size, base_height):
    data = bpy.data.cameras.new("Camera")
    data.type = "ORTHO"
    data.ortho_scale = world_size
    data.clip_end = world_size * 10.0
    camera = bpy.data.objects.new("Camera", data)
    camera.location = (0.0, -world_size * 4.0, (0.5 - base_height) * world_size)
    camera.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    scene.collection.objects.link(camera)
    scene.camera = camera
    return camera


def make_sun(scene, name, strength, color, rotation_degrees):
    data = bpy.data.lights.new(name, "SUN")
    data.energy = strength
    data.angle = math.radians(3.0)
    data.color = color
    sun = bpy.data.objects.new(name, data)
    sun.rotation_euler = [math.radians(angle) for angle in rotation_degrees]
    scene.collection.objects.link(sun)
    return sun


def set_sky(scene, color, strength):
    background = scene.world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (*color, 1.0)
    background.inputs["Strength"].default_value = strength


def make_daylight(scene, sun_strength, sky_strength):
    make_sun(scene, "Sun", sun_strength, (1.0, 0.96, 0.9), (35.0, -25.0, 0.0))
    set_sky(scene, (0.55, 0.62, 0.75), sky_strength)


def make_direction_suns(scene, strength):
    set_sky(scene, (0.0, 0.0, 0.0), 0.0)
    red, green, blue = (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0)
    directions = {
        "right": (red, (0.0, 90.0, 0.0)), "top": (green, (0.0, 0.0, 0.0)), "back": (blue, (-90.0, 0.0, 0.0)),
        "left": (red, (0.0, -90.0, 0.0)), "bottom": (green, (180.0, 0.0, 0.0)), "front": (blue, (90.0, 0.0, 0.0)),
    }
    return {name: make_sun(scene, name, strength, color, rotation) for name, (color, rotation) in directions.items()}


def render_frames(scene, folder, name):
    folder.mkdir(parents=True, exist_ok=True)
    scene.render.filepath = str(folder / f"{name}_")
    bpy.ops.render.render(animation=True)
    frames = range(scene.frame_start, scene.frame_end + 1, scene.frame_step)
    return [folder / f"{name}_{frame:04d}.exr" for frame in frames]


def read_exr(path):
    if not path.exists():
        raise FileNotFoundError(f"Rendered frame is missing: {path}")
    image = bpy.data.images.load(str(path))
    width, height = image.size
    pixels = numpy.empty(width * height * 4, dtype=numpy.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return pixels.reshape(height, width, 4)[::-1]


def shrink(pixels, factor):
    height, width, channels = pixels.shape
    blocks = pixels.reshape(height // factor, factor, width // factor, factor, channels)
    return blocks.mean(axis=(1, 3))


def to_srgb(linear):
    linear = numpy.clip(linear, 0.0, 1.0)
    return numpy.where(linear <= 0.0031308, linear * 12.92, 1.055 * numpy.power(linear, 1.0 / 2.4) - 0.055)


def fire_pixels(linear):
    light = 1.0 - numpy.exp(-linear[..., :3] * FIRE_EXPOSURE)
    color = to_srgb(light)
    alpha = color.max(axis=2, keepdims=True)
    return numpy.concatenate([color, alpha], axis=2)


def smoke_pixels(linear):
    alpha = numpy.clip(linear[..., 3:4], 0.0, 1.0)
    straight = linear[..., :3] / numpy.maximum(alpha, SMALLEST_ALPHA)
    color = to_srgb(1.0 - numpy.exp(-straight * 1.6))
    return numpy.concatenate([bleed(color, alpha), alpha], axis=2)


def straight_parts(frame):
    alpha = numpy.clip(frame[..., 3:4], 0.0, 1.0)
    return frame[..., :3] / numpy.maximum(alpha, SMALLEST_ALPHA), alpha


def bright_level(values, alphas, share):
    picked = [value[alpha[..., 0] > SOLID_ALPHA] for value, alpha in zip(values, alphas)]
    picked = numpy.concatenate([value.reshape(-1) for value in picked])
    return float(numpy.percentile(picked, share)) if picked.size else 0.0


def bleed(color, alpha):
    weight = alpha[..., 0].sum()
    if weight <= 0.0:
        return color
    average = (color * alpha).sum(axis=(0, 1)) / weight
    return numpy.where(alpha < SMALLEST_ALPHA, average, color)


def lighting_maps(positive, negative, glow):
    positive_parts = [straight_parts(frame) for frame in positive]
    negative_parts = [straight_parts(frame) for frame in negative]
    glow_parts = [straight_parts(frame) for frame in glow]
    colors = [part[0] for part in positive_parts + negative_parts]
    alphas = [part[1] for part in positive_parts + negative_parts]
    light_level = bright_level(colors, alphas, 99.5)
    if light_level <= 0.0:
        raise RuntimeError("Smoke lighting renders are empty")
    glow_values = [(color * LUMINANCE).sum(axis=2, keepdims=True) for color, _ in glow_parts]
    glow_level = max(bright_level(glow_values, [part[1] for part in glow_parts], 99.9), SMALLEST_ALPHA)
    positive_maps, negative_maps = [], []
    for (color, alpha), (other, _), value in zip(positive_parts, negative_parts, glow_values):
        lit = numpy.clip(color * MAP_PEAK / light_level, 0.0, 1.0)
        other_lit = numpy.clip(other * MAP_PEAK / light_level, 0.0, 1.0)
        positive_maps.append(numpy.concatenate([bleed(lit, alpha), alpha], axis=2))
        glow_mask = numpy.clip(value / glow_level, 0.0, 1.0)
        negative_maps.append(numpy.concatenate([bleed(other_lit, alpha), glow_mask], axis=2))
    return positive_maps, negative_maps


def edge_mask(pixels_per_side):
    steps = numpy.arange(pixels_per_side, dtype=numpy.float32)
    distance = numpy.minimum(steps, pixels_per_side - 1 - steps)
    ramp = numpy.clip(distance / EDGE_FADE_PIXELS, 0.0, 1.0)
    return numpy.outer(ramp, ramp)[..., None]


def finish_frames(frames, is_fire):
    mask = edge_mask(frames[0].shape[0])
    finished = []
    for index, frame in enumerate(frames):
        tail = min(1.0, (len(frames) - 1 - index) / TAIL_FADE_FRAMES)
        fade = mask * tail
        frame = frame.copy()
        if is_fire:
            frame *= fade
        else:
            frame[..., 3:4] *= fade
        finished.append(frame)
    return finished


def pack_atlas(frames, columns, rows):
    if len(frames) != columns * rows:
        raise ValueError(f"Need {columns * rows} frames for the atlas but got {len(frames)}")
    side = frames[0].shape[0]
    atlas = numpy.zeros((rows * side, columns * side, 4), dtype=numpy.float32)
    for index, frame in enumerate(frames):
        row, column = divmod(index, columns)
        atlas[row * side:(row + 1) * side, column * side:(column + 1) * side] = frame
    return atlas


def png_chunk(kind, data):
    body = kind + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)


def write_png(path, pixels):
    height, width, _ = pixels.shape
    values = numpy.round(numpy.clip(pixels, 0.0, 1.0) * 255.0).astype(numpy.int16).reshape(height, width * 4)
    differences = (numpy.diff(values, axis=0, prepend=0) % 256).astype(numpy.uint8)
    filtered = numpy.hstack([numpy.full((height, 1), 2, dtype=numpy.uint8), differences])
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    content = png_chunk(b"IHDR", header) + png_chunk(b"IDAT", zlib.compress(filtered.tobytes(), 9))
    pathlib.Path(path).write_bytes(b"\x89PNG\r\n\x1a\n" + content + png_chunk(b"IEND", b""))
    return pathlib.Path(path).stat().st_size
