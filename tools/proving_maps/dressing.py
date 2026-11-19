"""Picks where everyday clutter goes in a Proving Grounds map (specs/dressing.json).

Each room with a style gets models along its walls, and the buildings get some along their
outside walls. A piece always stands against a wall, never in a doorway, a door's swing, an
opening, in front of a window it would block, on cover, or on a spawn point, so the map plays
the way the blueprint drew it. The same map always gets the same pieces in the same places.

Sizes come from the caller (build_in_blender.py measures the models), as (width, depth, height)
in meters with the width along the wall. Blueprint meters: x east, y south, z up.
"""

import json
import random

import blueprint

GAP_FROM_WALL = 0.03
CLEAR_OF_DOORS = 0.35
CLEAR_OF_COVER = 0.3
CLEAR_OF_SPAWNS = 0.7
CLEAR_OF_CORNERS = 0.1
SHORTEST_STEP = 0.4
LONGEST_STEP = 2.5


def load():
    return json.loads((blueprint.SPECS / "dressing.json").read_text(encoding="utf-8"))


def style_of(room_name, rooms):
    """The style for a room: the first name in the list that the room's name contains."""
    return next((style for key, style in rooms.items() if key in room_name.upper()), None)


def overlaps(a, b):
    return a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]


def grown(rect, by):
    return (rect[0] - by, rect[1] - by, rect[2] + by, rect[3] + by)


def keep_out_areas(spec, parts):
    """Rectangles nothing may stand in, and windows (which only tall pieces must keep clear of)."""
    blocked = []
    for door in spec["doors"] + spec["openings"]:
        start, end = door["span"]
        reach = (end - start) + CLEAR_OF_DOORS
        blocked.append(along_wall(door["wall"], door["at"], start - CLEAR_OF_DOORS, end + CLEAR_OF_DOORS, reach))
    for cover in spec["props"]:
        blocked.append(grown(cover["rect"], CLEAR_OF_COVER))
    for found in parts.markers:
        if found["kind"] in ("info_player_start", "info_team_spawn"):
            x, y, _ = found["position"]
            blocked.append(grown((x, y, x, y), CLEAR_OF_SPAWNS))
    stairs = spec.get("stairs") or []
    for stair in stairs if isinstance(stairs, list) else [stairs]:
        blocked.append(grown(stair["rect"], CLEAR_OF_COVER))
    windows = [along_wall(window["wall"], window["at"], *window["span"], 0.6) for window in spec["windows"]]
    return blocked, windows


def along_wall(orientation, at, start, end, reach):
    """A rectangle around a stretch of wall, reaching out to both sides."""
    if orientation == "v":
        return (at - reach, start, at + reach, end)
    return (start, at - reach, end, at + reach)


def room_sides(rect, thickness):
    """Each wall of a room from the inside: where it runs and which way is into the room."""
    x0, y0, x1, y1 = rect
    half = thickness / 2
    return [("h", y0 + half, x0, x1, +1), ("h", y1 - half, x0, x1, -1),
            ("v", x0 + half, y0, y1, +1), ("v", x1 - half, y0, y1, -1)]


def building_sides(rect, thickness, extent):
    """Each outside wall of a building, facing outdoors, kept inside the map's edge."""
    x0, y0, x1, y1 = rect
    half = thickness / 2
    sides = [("h", y0 - half, x0, x1, -1), ("h", y1 + half, x0, x1, +1),
             ("v", x0 - half, y0, y1, -1), ("v", x1 + half, y0, y1, +1)]
    ex0, ey0, ex1, ey1 = extent
    return [side for side in sides if (ex0 + 2 < side[1] < ex1 - 2 if side[0] == "v" else ey0 + 2 < side[1] < ey1 - 2)]


def footprint(side, middle, size):
    """The floor rectangle of a piece standing against a wall, its back to the wall."""
    orientation, at, _, _, inward = side
    width, depth, _ = size
    near, far = at + inward * GAP_FROM_WALL, at + inward * (GAP_FROM_WALL + depth)
    if orientation == "v":
        return (min(near, far), middle - width / 2, max(near, far), middle + width / 2)
    return (middle - width / 2, min(near, far), middle + width / 2, max(near, far))


def facing_of(side):
    """Which way a piece against this wall faces, as a bearing (0 north, 90 east)."""
    orientation, _, _, _, inward = side
    if orientation == "v":
        return 90.0 if inward > 0 else 270.0
    return 180.0 if inward > 0 else 0.0


def spot_for(model, side, cursor, end, sizes, rules, blocked, windows):
    """The floor rectangle for a piece at this point on the wall, or None if it doesn't belong."""
    width, _, height = sizes[model]
    area = footprint(side, cursor + width / 2, sizes[model])
    if cursor + width > end - CLEAR_OF_CORNERS or any(overlaps(area, other) for other in blocked):
        return None
    is_below_windows = model not in rules["mounted"] and height < 0.8
    if not is_below_windows and any(overlaps(area, window) for window in windows):
        return None
    return area


def line_wall(side, blocked, windows, style, sizes, rules, rng, bottom, used):
    """Pieces along one wall: walk it, and now and then stand a piece, or a few side by side,
    some stacked, where they fit."""
    _, _, start, end, _ = side
    placed = []
    cursor = start + CLEAR_OF_CORNERS
    while cursor < end - CLEAR_OF_CORNERS:
        model = rng.choice([model for model in style["models"] if model not in used] or style["models"])
        width, _, height = sizes[model]
        if rng.random() < style["fill"] * 2:
            for _ in range(rng.randint(1, rules["groups"].get(model, 1))):
                area = spot_for(model, side, cursor, end, sizes, rules, blocked, windows)
                if area is None:
                    break
                for layer in range(rng.randint(1, rules["stacks"].get(model, 1))):
                    placed.append({"model": model, "area": area, "height": height, "bearing": facing_of(side),
                                   "bottom": bottom + rules["mounted"].get(model, 0.0) + layer * height})
                blocked.append(area)
                cursor += width + 0.04
            if model in rules["once_per_room"]:
                used.add(model)
        cursor += rng.uniform(SHORTEST_STEP, LONGEST_STEP) * (1.0 - style["fill"])
    return placed


def dress(spec, parts, sizes):
    """Every piece of clutter for a map: model, floor rectangle, bottom height, height, bearing."""
    settings = load()
    rooms = settings["rooms"].get(spec["id"], {})
    blocked, windows = keep_out_areas(spec, parts)
    walls = spec["walls"]
    rng = random.Random(spec["id"])
    placed = []
    for room in spec["rooms"]:
        name = style_of(room["name"], rooms)
        if name is None:
            continue
        x0, y0, x1, y1 = room["rect"]
        bottom = blueprint.floor_height(spec, (x0 + x1) / 2, (y0 + y1) / 2)
        used = set()
        for side in room_sides(room["rect"], walls["exterior_thickness_m"]):
            placed += line_wall(side, blocked, windows, settings["styles"][name], sizes, settings, rng, bottom, used)
    outdoors = settings["styles"]["outdoors"]
    blocked += [tuple(building) for building in spec["buildings"]]
    for building in spec["buildings"]:
        used = set()
        for side in building_sides(building, walls["exterior_thickness_m"], spec["extent"]):
            placed += line_wall(side, blocked, windows, outdoors, sizes, settings, rng, 0.0, used)
    return placed


def every_model():
    settings = load()
    return sorted({model for style in settings["styles"].values() for model in style["models"]})
