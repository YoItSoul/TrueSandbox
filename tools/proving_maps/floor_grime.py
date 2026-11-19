"""Picks where dirt and oil stain the floors of a Proving Grounds map (specs/grime.json).

Dirt gathers in a strip along the foot of every wall inside the buildings. Oil stains lie on
the floors of the rooms listed under "oil", and beside every parked car. Each piece is a flat
quad a centimeter above the floor: four corners in blueprint meters (x east, y south, z up),
the picture it shows, and how many times the picture repeats along it.
"""

import math
import random

import blueprint
import grime

ABOVE_THE_FLOOR = 0.01


def edge_strip(spec, room, side, width):
    """The dirt strip along one wall of a room, its picture's row 0 against the wall."""
    x0, y0, x1, y1 = room["rect"]
    floor = blueprint.floor_height(spec, (x0 + x1) / 2, (y0 + y1) / 2) + ABOVE_THE_FLOOR
    orientation, at, start, end, inward = side
    face = at + grime.face_offset(spec, orientation, at, start, end, inward)
    far = face + inward * width
    if orientation == "v":
        return [(face, start, floor), (face, end, floor), (far, end, floor), (far, start, floor)]
    return [(start, face, floor), (end, face, floor), (end, far, floor), (start, far, floor)]


def edges(spec, settings):
    pieces = []
    for room in spec["rooms"]:
        x0, y0, x1, y1 = room["rect"]
        for side in (("h", y0, x0, x1, +1), ("h", y1, x0, x1, -1), ("v", x0, y0, y1, +1), ("v", x1, y0, y1, -1)):
            pieces.append({"picture": ("edge", settings["strength"]),
                           "corners": edge_strip(spec, room, side, settings["width_m"]),
                           "repeat": (side[3] - side[2]) / settings["repeat_m"]})
    return pieces


def oil_stain(x, y, z, size, turn, variant, strength):
    """A square stain centered on a point, turned by some degrees."""
    half = size / 2
    cos, sin = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    corners = [(x + cos * a - sin * b, y + sin * a + cos * b, z) for a, b in ((-half, -half), (half, -half), (half, half), (-half, half))]
    return {"picture": ("oil", variant, strength), "corners": corners, "repeat": 1.0}


def oil(spec, settings, rng):
    pieces = []
    rooms = settings["rooms"].get(spec["id"], [])
    for room in spec["rooms"]:
        if not any(key in room["name"].upper() for key in rooms):
            continue
        x0, y0, x1, y1 = room["rect"]
        z = blueprint.floor_height(spec, (x0 + x1) / 2, (y0 + y1) / 2) + ABOVE_THE_FLOOR
        for _ in range(round((x1 - x0) * (y1 - y0) / 100 * settings["per_100_m2"])):
            pieces.append(oil_stain(rng.uniform(x0 + 1, x1 - 1), rng.uniform(y0 + 1, y1 - 1), z, rng.uniform(*settings["size_m"]),
                                    rng.uniform(0, 360), rng.randrange(settings["variants"]), settings["strength"]))
    for cover in spec["props"]:
        if cover["kind"] == "vehicle":
            x0, y0, x1, y1 = cover["rect"]
            z = blueprint.floor_height(spec, (x0 + x1) / 2, (y0 + y1) / 2) + ABOVE_THE_FLOOR
            pieces.append(oil_stain(rng.uniform(x0, x1), rng.uniform(y0, y1), z, rng.uniform(*settings["size_m"]) * 1.3,
                                    rng.uniform(0, 360), rng.randrange(settings["variants"]), settings["strength"]))
    return pieces


def stain(spec):
    """Every floor grime piece for a map."""
    settings = grime.load()["floor"]
    rng = random.Random(f"{spec['id']} floor grime")
    return edges(spec, settings["edges"]) + oil(spec, settings["oil"], rng)
