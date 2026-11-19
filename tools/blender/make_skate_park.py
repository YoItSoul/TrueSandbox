"""Builds the Skate Park map: a 40 by 40 meter concrete lot with a half-pipe,
a raised bowl with a ramp up to its deck, a fun box with ramps, and a rail.

Run with Blender in the background:

    blender --background --python tools/blender/make_skate_park.py

It writes base/skate_park/assets/models/skate_park.glb. The whole park is one
model with exact collision, so curves are as smooth to roll on as they look.
"""

import math
import pathlib
import sys

import bmesh
import bpy

sys.path.append(str(pathlib.Path(__file__).parent))
import model_kit  # noqa: E402

OUTPUT_FOLDER = pathlib.Path(__file__).resolve().parents[2] / "base" / "skate_park" / "assets"
LOT_SIZE = 40.0
TEXTURE_PIXELS = 256
METERS_PER_TILE = 2.0
CURVE_STEPS = 12


def concrete_color(column, row):
    edge = column < 2 or row < 2
    speck = ((column * 7919 + row * 104729) % 97) / 97.0
    shade = 0.42 + speck * 0.08 - (0.06 if edge else 0.0)
    return (shade * 1.02, shade, shade * 0.95)


def project_uvs(mesh):
    uv_layer = mesh.loops.layers.uv.verify()
    for face in mesh.faces:
        normal = [abs(component) for component in face.normal]
        dominant = normal.index(max(normal))
        across = [axis for axis in range(3) if axis != dominant]
        for loop in face.loops:
            point = loop.vert.co
            loop[uv_layer].uv = (point[across[0]] / METERS_PER_TILE, point[across[1]] / METERS_PER_TILE)


def finish(name, mesh, material, location=(0.0, 0.0, 0.0)):
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
    project_uvs(mesh)
    model = model_kit.make_object(name, mesh, material)
    model.location = location
    return model


def arc(center_x, center_z, radius, start_degrees, end_degrees):
    points = []
    for step in range(CURVE_STEPS + 1):
        angle = math.radians(start_degrees + (end_degrees - start_degrees) * step / CURVE_STEPS)
        points.append((center_x + radius * math.cos(angle), center_z + radius * math.sin(angle)))
    return points


def prism(profile, length):
    """Extrudes a closed side profile (x, z points) along y into a solid."""
    mesh = bmesh.new()
    near = [mesh.verts.new((x, -length / 2, z)) for x, z in profile]
    far = [mesh.verts.new((x, length / 2, z)) for x, z in profile]
    for index in range(len(profile)):
        following = (index + 1) % len(profile)
        mesh.faces.new([near[index], near[following], far[following], far[index]])
    caps = [mesh.faces.new(near), mesh.faces.new(list(reversed(far)))]
    bmesh.ops.triangulate(mesh, faces=caps)
    return mesh


def half_pipe_profile():
    radius, height, flat = 3.0, 3.0, 4.0
    left = arc(-flat / 2, radius, radius, 180, 270)
    right = arc(flat / 2, radius, radius, 270, 360)
    deck = 1.0
    outer = flat / 2 + radius + deck
    return [(-outer, 0.0), (-outer, height), (-flat / 2 - radius, height)] + left[1:] + right[:-1] + [
        (flat / 2 + radius, height), (outer, height), (outer, 0.0)]


def bowl_mesh():
    """Spins a side profile around the middle: wall, deck, curve down, floor."""
    outer, deck_inner, floor_radius, height = 5.5, 4.5, 2.0, 2.5
    curve = arc(floor_radius, height, deck_inner - floor_radius, 180, 270)
    profile = [(0.0, 0.02), (floor_radius, 0.02)] + [(x, z) for x, z in reversed(curve)][1:] + [
        (deck_inner, height), (outer, height), (outer, 0.0)]
    mesh = bmesh.new()
    edges = []
    verts = [mesh.verts.new((x, 0.0, z)) for x, z in profile]
    for index in range(len(verts) - 1):
        edges.append(mesh.edges.new((verts[index], verts[index + 1])))
    bmesh.ops.spin(mesh, geom=verts + edges, cent=(0, 0, 0), axis=(0, 0, 1), angle=math.tau, steps=48, use_merge=True)
    bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=0.001)
    return mesh


def wedge(length, width, height):
    return prism([(0.0, 0.0), (length, 0.0), (length, height)], width)


def box(size, center):
    mesh = model_kit.make_box_mesh(size)
    bmesh.ops.translate(mesh, verts=mesh.verts, vec=center)
    return mesh


def build(material):
    finish("lot", box((LOT_SIZE, LOT_SIZE, 0.2), (0, 0, -0.1)), material)
    finish("half_pipe", prism(half_pipe_profile(), 10.0), material, (-12.0, 4.0, 0.0))
    finish("bowl", bowl_mesh(), material, (11.0, 11.0, 0.0))
    ramp_up = finish("bowl_ramp", wedge(6.0, 2.0, 2.5), material, (0.0, 11.0, 0.0))
    ramp_up.location.x = 11.0 - 5.5 - 6.0
    finish("fun_box", box((6.0, 4.0, 1.0), (0, 0, 0.5)), material, (10.0, -10.0, 0.0))
    finish("fun_box_ramp_in", wedge(3.0, 4.0, 1.0), material, (4.0, -10.0, 0.0))
    ramp_out = finish("fun_box_ramp_out", wedge(3.0, 4.0, 1.0), material, (16.0, -10.0, 0.0))
    ramp_out.rotation_euler.z = math.pi
    finish("rail", box((0.08, 8.0, 0.08), (0, 0, 0.6)), material, (-4.0, -12.0, 0.0))
    for y in (-15.5, -8.5):
        finish("rail_post", box((0.08, 0.08, 0.6), (0, 0, 0.3)), material, (-4.0, y + 3.5, 0.0))


def main():
    model_kit.clear_scene()
    image = model_kit.make_image("concrete", TEXTURE_PIXELS, lambda column, row: concrete_color(column % 128, row % 128), OUTPUT_FOLDER.parent / "source")
    material = model_kit.make_material("concrete", image, 0.9)
    build(material)
    (OUTPUT_FOLDER / "models").mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT_FOLDER / "models" / "skate_park.glb"), export_format="GLB")


main()
