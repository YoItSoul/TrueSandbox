"""Picks where leak stains run down the walls of a Proving Grounds map (specs/grime.json).

floor_grime.py does the floors. Every piece is four corners in blueprint meters, the picture
it shows, and how many times the picture repeats along it.

A stain hangs from the top of a wall, on its outside or inside face, and never crosses a door,
window, or opening (it would hang in the air there). The same map always gets the same stains.
Blueprint meters: x east, y south, z up.
"""

import json
import random

import blueprint

CLEAR_OF_HOLES = 0.15
BELOW_THE_TOP = 0.05


def load():
    return json.loads((blueprint.SPECS / "grime.json").read_text(encoding="utf-8"))


def face_offset(spec, orientation, at, start, end, outward):
    """How far the face of this wall is from its middle line."""
    walls = spec["walls"]
    on_outline = blueprint.building_edge_side(spec["buildings"], orientation, at, start, end) is not None
    thickness = walls["exterior_thickness_m"] if on_outline else walls["interior_thickness_m"]
    return outward * (thickness / 2 + 0.01)


def is_clear(spec, orientation, at, start, end):
    return not any(hole_start - CLEAR_OF_HOLES < end and start < hole_end + CLEAR_OF_HOLES
                   for hole_start, hole_end, _, _ in blueprint.holes_in(spec, orientation, at))


def hanging(orientation, face, start, end, top, height):
    """A stain's corners on a wall face: bottom start, bottom end, top end, top start."""
    bottom = top - height
    if orientation == "v":
        return [(face, start, bottom), (face, end, bottom), (face, end, top), (face, start, top)]
    return [(start, face, bottom), (end, face, bottom), (end, face, top), (start, face, top)]


def stains_on(spec, wall, settings, rng):
    """Stains along one face of one wall: (orientation, at, start, end, top, facing)."""
    orientation, at, start, end, top, facing = wall
    stains = []
    cursor = start + rng.uniform(0.0, 2.0)
    while cursor < end:
        width = rng.uniform(*settings["width_m"])
        if cursor + width <= end and rng.random() < settings["fill"] and is_clear(spec, orientation, at, cursor, cursor + width):
            height = min(rng.uniform(*settings["height_m"]), top - 0.2)
            face = at + face_offset(spec, orientation, at, cursor, cursor + width, facing)
            stains.append({"picture": ("leak", rng.choice(settings["decals"]), settings["strength"]),
                           "corners": hanging(orientation, face, cursor, cursor + width, top - BELOW_THE_TOP, height),
                           "repeat": 1.0})
            cursor += width
        cursor += rng.uniform(0.5, 4.0)
    return stains


def faces_of(spec, rooms_with_grime):
    """Every wall face that can carry stains: the outside of the buildings and the inside of
    the rooms that get grime."""
    faces = []
    for orientation, at, start, end, top, outdoor_side in blueprint.wall_runs(spec):
        if outdoor_side is not None:
            faces.append(("outside", (orientation, at, start, end, top, +1 if outdoor_side[0] == "+" else -1)))
    for room in spec["rooms"]:
        if not any(key in room["name"].upper() for key in rooms_with_grime):
            continue
        x0, y0, x1, y1 = room["rect"]
        top = room["ceiling_m"]
        faces += [("inside", face) for face in (("h", y0, x0, x1, top, +1), ("h", y1, x0, x1, top, -1),
                                                ("v", x0, y0, y1, top, +1), ("v", x1, y0, y1, top, -1))]
    return faces


def stain(spec):
    """Every leak stain for a map."""
    settings = load()
    rng = random.Random(f"{spec['id']} grime")
    stains = []
    for where, face in faces_of(spec, settings["rooms"].get(spec["id"], [])):
        stains += stains_on(spec, face, settings[where], rng)
    return stains


def every_decal():
    settings = load()
    return sorted(set(settings["outside"]["decals"]) | set(settings["inside"]["decals"]))
