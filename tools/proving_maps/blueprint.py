"""Turns a Proving Grounds map spec (specs/<map>.json) into plain building parts.

The spec is the map's blueprint in meters: rooms, walls, doors, windows, cover, lights, and
where every game mode spawns. This module works out the pieces from it, without any editor:

- boxes: axis-aligned blocks, each face with the surface it's made of
- markers: spawn points, doors, zones, and labels, for the map's script (Maps.points), and a
  reflection probe for each room
- fixtures: the lights, with color, reach, and how they're mounted

Blueprint meters: x points east, y points south, z up. In the game that is x east, y up, z
south, so a blueprint point (x, y) at height z is game position (x, z, y). build_in_blender.py
puts these into Blender.
"""

import json
import math
import pathlib

HERE = pathlib.Path(__file__).resolve().parent
SPECS = HERE / "specs"

COVER_SURFACES = {
    "crate": "cover_wood", "desk": "cover_wood", "shelf": "cover_metal", "rack": "cover_metal",
    "container": "cover_container", "vehicle": "cover_metal", "pump": "cover_metal",
    "pillar": "cover_concrete", "barrier": "cover_concrete",
}
KELVIN_COLORS = {
    2200: (255, 147, 44), 2700: (255, 169, 87), 3000: (255, 180, 107), 4000: (255, 209, 163),
    5000: (255, 228, 206), 6500: (255, 249, 253), 7500: (227, 233, 255),
    "red": (255, 40, 40), "green": (60, 255, 120), "cyan": (90, 220, 255), "pink": (255, 80, 160),
}
TEAM_NAMES = {1: "Blue", 2: "Red"}
SPAWN_HEIGHT = 1.1
DOOR_CENTER_HEIGHT = 1.05
FLOOR_SLAB = 0.1
CEILING_SLAB = 0.2
LAMP_BELOW = 1.2
NIGHTSTAND_SIDE = 0.5
NIGHTSTAND_HEIGHT = 0.62
LAMP_HEAD = 0.35
SIDES = ("-x", "+x", "-y", "+y", "-z", "+z")


def load(map_id):
    return json.loads((SPECS / f"{map_id}.json").read_text(encoding="utf-8"))


def mod_of(map_id):
    """The mod a map builds into: its blueprint's "mod", or the map's own id."""
    return load(map_id).get("mod", map_id)


def box(x0, y0, z0, x1, y1, z1, surface, **sides):
    """A block from two corners, every face one surface unless a side says otherwise."""
    (x0, x1), (y0, y1), (z0, z1) = sorted((x0, x1)), sorted((y0, y1)), sorted((z0, z1))
    if x1 - x0 < 0.005 or y1 - y0 < 0.005 or z1 - z0 < 0.005:
        return None
    faces = {side: surface for side in SIDES}
    faces.update({side.replace("minus_", "-").replace("plus_", "+"): name for side, name in sides.items()})
    return {"min": (x0, y0, z0), "max": (x1, y1, z1), "faces": faces}


class Parts:
    def __init__(self):
        self.boxes = []
        self.glass = []
        self.markers = []
        self.fixtures = []

    def add(self, part, into=None):
        if part:
            (self.boxes if into is None else into).append(part)


# ------------------------------------------------------------
# Walls
# ------------------------------------------------------------

def building_edge_side(buildings, orientation, at, start, end):
    """For a wall on a building's outline: which side of it faces outdoors. None inside."""
    for x0, y0, x1, y1 in buildings:
        if orientation == "v" and y0 <= start and end <= y1:
            if at == x0:
                return "-x"
            if at == x1:
                return "+x"
        if orientation == "h" and x0 <= start and end <= x1:
            if at == y0:
                return "-y"
            if at == y1:
                return "+y"
    return None


def wall_runs(spec):
    """Every room edge merged into wall runs, each as tall as its tallest room plus a slab."""
    edges = {}
    for room in spec["rooms"]:
        x0, y0, x1, y1 = room["rect"]
        top = room["ceiling_m"] + CEILING_SLAB
        for orientation, at, start, end in (("v", x0, y0, y1), ("v", x1, y0, y1), ("h", y0, x0, x1), ("h", y1, x0, x1)):
            edges.setdefault((orientation, at), []).append((start, end, top))
    runs = []
    for (orientation, at), pieces in edges.items():
        cuts = sorted({point for start, end, _ in pieces for point in (start, end)})
        merged = []
        for start, end in zip(cuts, cuts[1:]):
            tops = [top for a, b, top in pieces if a <= start and end <= b]
            if not tops:
                continue
            piece = [start, end, max(tops), building_edge_side(spec["buildings"], orientation, at, start, end)]
            if merged and merged[-1][1] == start and merged[-1][2:] == piece[2:]:
                merged[-1][1] = end
            else:
                merged.append(piece)
        runs += [(orientation, at, *piece) for piece in merged]
    return runs


def holes_in(spec, orientation, at):
    walls = spec["walls"]
    holes = []
    for door in spec["doors"]:
        if door["wall"] == orientation and door["at"] == at:
            head = walls["roller_head_m"] if door["type"] == "roller" else walls["door_head_m"]
            holes.append((*door["span"], 0.0, head))
    for window in spec["windows"]:
        if window["wall"] == orientation and window["at"] == at:
            holes.append((*window["span"], walls["window_sill_m"], walls["window_head_m"]))
    for opening in spec["openings"]:
        if opening["wall"] == orientation and opening["at"] == at:
            holes.append((*opening["span"], 0.0, opening["height_m"] or 99.0))
    return sorted(holes)


def wall_box(orientation, at, half, a, b, z0, z1, outdoor_side):
    corners = (at - half, a, z0, at + half, b, z1) if orientation == "v" else (a, at - half, z0, b, at + half, z1)
    if outdoor_side is None:
        return box(*corners, "wall_inside")
    sides = {outdoor_side.replace("-", "minus_").replace("+", "plus_"): "wall_outside"}
    return box(*corners, "wall_inside", **sides)


def build_walls(parts, spec):
    walls = spec["walls"]
    for orientation, at, start, end, top, outdoor_side in wall_runs(spec):
        half = (walls["exterior_thickness_m"] if outdoor_side else walls["interior_thickness_m"]) / 2
        pieces, cursor = [], start - half
        for hole_start, hole_end, bottom, head in holes_in(spec, orientation, at):
            if hole_start >= end or hole_end <= start:
                continue
            pieces.append((cursor, hole_start, 0.0, top))
            if bottom > 0:
                pieces.append((hole_start, hole_end, 0.0, bottom))
            if head < top:
                pieces.append((hole_start, hole_end, head, top))
            cursor = hole_end
        pieces.append((cursor, end + half, 0.0, top))
        for a, b, z0, z1 in pieces:
            parts.add(wall_box(orientation, at, half, a, b, z0, z1, outdoor_side))


# ------------------------------------------------------------
# Ground, floors, ceilings, roofs, stairs, fence
# ------------------------------------------------------------

def build_ground_and_fence(parts, spec):
    x0, y0, x1, y1 = spec["extent"]
    parts.add(box(x0 - 2, y0 - 2, -0.4, x1 + 2, y1 + 2, 0.0, "ground"))
    for bx0, by0, bx1, by1 in spec["buildings"]:
        parts.add(box(bx0, by0, 0.0, bx1, by1, FLOOR_SLAB, "floor", minus_x="wall_outside",
                      plus_x="wall_outside", minus_y="wall_outside", plus_y="wall_outside"))
    fence = spec["perimeter_fence_m"]
    thickness = 0.05
    for sx0, sy0, sx1, sy1 in ((x0 - thickness, y0 - thickness, x1 + thickness, y0), (x0 - thickness, y1, x1 + thickness, y1 + thickness),
                               (x0 - thickness, y0, x0, y1), (x1, y0, x1 + thickness, y1)):
        parts.add(box(sx0, sy0, 0.0, sx1, sy1, fence, "fence"), parts.glass)


def build_ceilings(parts, spec):
    skylight = spec.get("skylight")
    for room in spec["rooms"]:
        x0, y0, x1, y1 = room["rect"]
        z = room["ceiling_m"]
        pieces = [(x0, y0, x1, y1)]
        if skylight and x0 <= skylight[0] and skylight[2] <= x1 and y0 <= skylight[1] and skylight[3] <= y1:
            sx0, sy0, sx1, sy1 = skylight
            pieces = [(x0, y0, x1, sy0), (x0, sy1, x1, y1), (x0, sy0, sx0, sy1), (sx1, sy0, x1, sy1)]
            parts.add(box(sx0, sy0, z + 0.05, sx1, sy1, z + 0.1, "glass"), parts.glass)
        for px0, py0, px1, py1 in pieces:
            parts.add(box(px0, py0, z, px1, py1, z + CEILING_SLAB, "ceiling", plus_z="roof"))
    for roof in spec["roofs"]:
        x0, y0, x1, y1 = roof["rect"]
        z = roof["height_m"]
        parts.add(box(x0, y0, z, x1, y1, z + CEILING_SLAB, "ceiling", plus_z="roof"))
        along_x = (x1 - x0) >= (y1 - y0)
        count = max(1, round(max(x1 - x0, y1 - y0) / 5.0))
        for index in range(count + 1):
            share = index / count
            px, py = (x0 + share * (x1 - x0), y1) if along_x else (x1, y0 + share * (y1 - y0))
            px, py = min(max(px, x0 + 0.1), x1 - 0.1), min(max(py, y0 + 0.1), y1 - 0.1)
            parts.add(box(px - 0.1, py - 0.1, 0.0, px + 0.1, py + 0.1, z, "cover_metal"))


def build_stairs(parts, spec):
    stairs = spec.get("stairs")
    if not stairs:
        return
    fx0, fy0, fx1, fy1 = stairs["up_flight"]
    steps, rise = stairs["steps"], stairs["rise_m"]
    run = (fy1 - fy0) / steps
    for index in range(steps):
        start = fy1 - (index + 1) * run
        parts.add(box(fx0, start, 0.0, fx1, start + run, (index + 1) * rise, "stairs"))
    x0, y0, x1, y1 = stairs["landing"]
    parts.add(box(x0, y0, 0.0, x1, y1, steps * rise, "stairs"))


# ------------------------------------------------------------
# Doors, windows, cover
# ------------------------------------------------------------

def door_yaw(orientation, hinge):
    """The game yaw that puts the door model's hinge edge (its left) at the hinge end."""
    if orientation == "v":
        return -90 if hinge == "a" else 90
    return 0 if hinge == "a" else 180


def marker(parts, kind, x, y, z, yaw=0.0, size=None, **properties):
    parts.markers.append({"kind": kind, "position": (x, y, z), "yaw": yaw, "size": size,
                          "properties": {key: str(value) for key, value in properties.items()}})


def build_doors(parts, spec):
    walls = spec["walls"]
    for door in spec["doors"]:
        orientation, at = door["wall"], door["at"]
        start, end = door["span"]
        if door["type"] == "roller":
            # A roll-up door from the doors mod, which rolls up when used.
            x, y = (at, (start + end) / 2) if orientation == "v" else ((start + end) / 2, at)
            marker(parts, "rollup_door", x, y, FLOOR_SLAB + walls["roller_head_m"] / 2,
                   90.0 if orientation == "v" else 0.0, tag=door["tag"])
            continue
        middle = (start + end) / 2
        leaves = [(start, end, door["hinge"])] if door["type"] == "single" else [(start, middle, "a"), (middle, end, "b")]
        for leaf_start, leaf_end, hinge in leaves:
            center = (leaf_start + leaf_end) / 2
            x, y = (at, center) if orientation == "v" else (center, at)
            marker(parts, "door", x, y, DOOR_CENTER_HEIGHT, door_yaw(orientation, hinge), tag=door["tag"])


PANE_WIDTHS_CM = [100, 140, 150, 200, 250, 300, 400, 500, 800]


def build_windows(parts, spec):
    """Each window gets a breakable pane (the breakable_glass mod) of the nearest width."""
    walls = spec["walls"]
    middle = (walls["window_sill_m"] + walls["window_head_m"]) / 2
    for window in spec["windows"]:
        orientation, at = window["wall"], window["at"]
        start, end = window["span"]
        centimeters = min(PANE_WIDTHS_CM, key=lambda width: abs(width - (end - start) * 100))
        x, y = (at, (start + end) / 2) if orientation == "v" else ((start + end) / 2, at)
        marker(parts, "window", x, y, middle, 90.0 if orientation == "v" else 0.0,
               model=f"breakable_glass:pane_{centimeters}")


def floor_height(spec, x, y):
    return FLOOR_SLAB if any(x0 <= x <= x1 and y0 <= y <= y1 for x0, y0, x1, y1 in spec["buildings"]) else 0.0


def build_cover(parts, spec):
    for cover in spec["props"]:
        x0, y0, x1, y1 = cover["rect"]
        bottom = floor_height(spec, (x0 + x1) / 2, (y0 + y1) / 2)
        part = box(x0, y0, bottom, x1, y1, bottom + cover["height_m"], COVER_SURFACES[cover["kind"]])
        if part:
            part["kind"] = cover["kind"]
            parts.add(part)


# ------------------------------------------------------------
# Spawn points and zones for every game mode
# ------------------------------------------------------------

def bearing_toward(from_x, from_y, to_x, to_y):
    return math.degrees(math.atan2(to_x - from_x, -(to_y - from_y))) % 360


def spawn(parts, spec, spawn_set, x, y, team=None, bearing=None):
    if bearing is None:
        ex0, ey0, ex1, ey1 = spec["extent"]
        bearing = bearing_toward(x, y, (ex0 + ex1) / 2, (ey0 + ey1) / 2)
    kind = "info_team_spawn" if team else "info_player_start"
    properties = {"set": spawn_set}
    if team:
        properties["team"] = TEAM_NAMES[team]
    marker(parts, kind, x, y, floor_height(spec, x, y) + SPAWN_HEIGHT, -bearing, **properties)


def zone(parts, name, rect, top, **properties):
    x0, y0, x1, y1 = rect
    size = (x1 - x0, y1 - y0, top - FLOOR_SLAB)
    marker(parts, "zone", (x0 + x1) / 2, (y0 + y1) / 2, (FLOOR_SLAB + top) / 2, 0.0, size, name=name, **properties)


def build_pairs_barricade(parts, spec):
    """The line two-on-two closes off: the side of its play area that isn't the map's edge."""
    ex0, ey0, ex1, ey1 = spec["extent"]
    bx0, by0, bx1, by1 = spec["modes"]["pairs"]["bounds"]
    if bx0 > ex0 or bx1 < ex1:
        at = bx0 if bx0 > ex0 else bx1
        size = (0.6, by1 - by0, 2.4)
        marker(parts, "barricade", at, (by0 + by1) / 2, 1.2, 0.0, size, set="pairs")
    else:
        at = by0 if by0 > ey0 else by1
        size = (bx1 - bx0, 0.6, 2.4)
        marker(parts, "barricade", (bx0 + bx1) / 2, at, 1.2, 0.0, size, set="pairs")


def build_modes(parts, spec):
    modes = spec["modes"]
    for key, team in (("team1", 1), ("team2", 2), ("team1_alt", 1), ("team2_alt", 2)):
        for x, y in modes["teams"][key]:
            spawn(parts, spec, "teams", x, y, team=team)
    for point in modes["free_for_all"]["spawns"]:
        spawn(parts, spec, "free_for_all", *point["at"], bearing=point["facing_bearing"])
    hold = modes["hold"]
    for held in hold["zones"]:
        zone(parts, f"hold_{held['order']}", held["rect"], 3.0, label=held["label"].title(),
             order=held["order"], seconds=hold["seconds_per_zone"])
    for spawn_set, mode, keys in (("hold", hold, ("team1", "team2")),
                                  ("pairs", modes["pairs"], ("team1_attackers", "team2_defenders")),
                                  ("elimination", modes["elimination"], ("team1", "team2")),
                                  ("plant", modes["plant"], ("team1_attackers", "team2_defenders"))):
        for team, key in ((1, keys[0]), (2, keys[1])):
            for x, y in mode[key]:
                spawn(parts, spec, spawn_set, x, y, team=team)
    build_pairs_barricade(parts, spec)
    for site in modes["plant"]["plant_zones"]:
        zone(parts, f"site_{site['site'].lower()}", site["rect"], 2.5, label=f"Site {site['site']}")
    for choke in spec["chokes"]:
        marker(parts, "marker", *choke["at"], 1.6, name=choke["tag"], label=choke["label"])


# ------------------------------------------------------------
# Lights
# ------------------------------------------------------------

def bedside_lamp(parts, spec, fixture, found):
    """A bulb at table height is a lamp on a nightstand: the nightstand is cover like any
    other (specs/props.json), and the light sits in the lamp's head."""
    x, y = fixture["at"]
    floor = floor_height(spec, x, y)
    half = NIGHTSTAND_SIDE / 2
    stand = box(x - half, y - half, floor, x + half, y + half, floor + NIGHTSTAND_HEIGHT, "cover_wood")
    stand["kind"] = "nightstand"
    parts.add(stand)
    found.update(type="lamp", base=floor + NIGHTSTAND_HEIGHT,
                 position=(x, y, floor + NIGHTSTAND_HEIGHT + LAMP_HEAD), reach=fixture["range_m"])


def build_fixtures(parts, spec):
    for fixture in spec["lighting"]["lights"]:
        found = {"tag": fixture["tag"], "type": fixture["type"], "live": fixture["state"] == "flicker",
                 "lit": fixture["state"] != "off",
                 "color": tuple(channel / 255 for channel in KELVIN_COLORS[fixture["colour"]])}
        if fixture["type"] == "bulb" and fixture["height_m"] < LAMP_BELOW:
            bedside_lamp(parts, spec, fixture, found)
            parts.fixtures.append(found)
            continue
        if not found["lit"]:
            continue
        if fixture["type"] == "skylight":
            x0, y0, x1, y1 = fixture["rect"]
            found.update(position=((x0 + x1) / 2, (y0 + y1) / 2, fixture["height_m"] - 0.3),
                         size=(x1 - x0, y1 - y0), reach=max(x1 - x0, y1 - y0))
        else:
            found.update(position=(*fixture["at"], fixture["height_m"]), reach=fixture["range_m"])
        if "beam_bearing" in fixture:
            found.update(bearing=fixture["beam_bearing"], cone=fixture["cone_deg"])
        parts.fixtures.append(found)


def build_reflection_probes(parts, spec):
    """A reflection probe filling each room, so floors and metal shine with the room around
    them instead of the sky."""
    for room in spec["rooms"]:
        x0, y0, x1, y1 = room["rect"]
        bottom = floor_height(spec, (x0 + x1) / 2, (y0 + y1) / 2)
        size = (x1 - x0, y1 - y0, room["ceiling_m"] - bottom)
        marker(parts, "reflection_probe", (x0 + x1) / 2, (y0 + y1) / 2, (bottom + room["ceiling_m"]) / 2, 0.0, size)


def sky_of(spec):
    environment = spec["lighting"]["environment"]
    color = environment["colour_hex"].lstrip("#")
    return {"source": environment["source"], "time": environment["time"],
            "travel_bearing": environment["travel_bearing"], "elevation": environment["elevation_deg"],
            "color": tuple(int(color[index:index + 2], 16) / 255 for index in (0, 2, 4))}


def parts_of(spec):
    parts = Parts()
    build_ground_and_fence(parts, spec)
    build_walls(parts, spec)
    build_ceilings(parts, spec)
    build_stairs(parts, spec)
    build_doors(parts, spec)
    build_windows(parts, spec)
    build_cover(parts, spec)
    build_modes(parts, spec)
    build_fixtures(parts, spec)
    build_reflection_probes(parts, spec)
    return parts
