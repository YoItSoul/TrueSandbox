"""Writes base/traitor_warehouse/assets/maps/warehouse.map, the sample TrenchBroom map.

The map is in TrenchBroom's Valve 220 format, the same as TrenchBroom saves, so you can open it
there and keep editing. 32 units are 1 meter.
"""

import pathlib

OUT = pathlib.Path(__file__).resolve().parents[2] / "base" / "traitor_warehouse" / "assets" / "maps" / "warehouse.map"

WIDTH, DEPTH, HEIGHT, THICK = 640, 448, 128, 16
DOOR_WIDTH, DOOR_HEIGHT = 32, 68


def face(p1, p2, p3, texture, u, v):
    points = " ".join(f"( {x} {y} {z} )" for x, y, z in (p1, p2, p3))
    return f"{points} {texture} [ {u[0]} {u[1]} {u[2]} 0 ] [ {v[0]} {v[1]} {v[2]} 0 ] 0 0.5 0.5"


def box(x0, y0, z0, x1, y1, z1, texture, top=None):
    top = top or texture
    return "\n".join([
        "{",
        face((x0, y0, z0), (x0, y0 + 1, z0), (x0, y0, z0 + 1), texture, (0, 1, 0), (0, 0, -1)),
        face((x1, y0, z0), (x1, y0, z0 + 1), (x1, y0 + 1, z0), texture, (0, 1, 0), (0, 0, -1)),
        face((x0, y0, z0), (x0, y0, z0 + 1), (x0 + 1, y0, z0), texture, (1, 0, 0), (0, 0, -1)),
        face((x0, y1, z0), (x0 + 1, y1, z0), (x0, y1, z0 + 1), texture, (1, 0, 0), (0, 0, -1)),
        face((x0, y0, z0), (x0 + 1, y0, z0), (x0, y0 + 1, z0), texture, (1, 0, 0), (0, -1, 0)),
        face((x0, y0, z1), (x0, y0 + 1, z1), (x0 + 1, y0, z1), top, (1, 0, 0), (0, -1, 0)),
        "}",
    ])


def entity(classname, **properties):
    lines = ["{", f'"classname" "{classname}"']
    lines += [f'"{key}" "{value}"' for key, value in properties.items()]
    lines.append("}")
    return "\n".join(lines)


def world():
    brushes = [
        box(0, 0, -16, WIDTH, DEPTH, 0, "concrete"),
        box(0, 0, HEIGHT, WIDTH, DEPTH, HEIGHT + 16, "grid"),
        box(-THICK, -THICK, 0, WIDTH + THICK, 0, HEIGHT, "grid"),
        box(-THICK, DEPTH, 0, WIDTH + THICK, DEPTH + THICK, HEIGHT, "grid"),
        box(-THICK, 0, 0, 0, DEPTH, HEIGHT, "grid"),
        box(WIDTH, 0, 0, WIDTH + THICK, DEPTH, HEIGHT, "grid"),
    ]
    middle = WIDTH // 2
    gap_start = DEPTH // 2 - DOOR_WIDTH // 2
    brushes += [
        box(middle - 8, 0, 0, middle + 8, gap_start, HEIGHT, "grid"),
        box(middle - 8, gap_start + DOOR_WIDTH, 0, middle + 8, DEPTH, HEIGHT, "grid"),
        box(middle - 8, gap_start, DOOR_HEIGHT, middle + 8, gap_start + DOOR_WIDTH, HEIGHT, "grid"),
        box(160, 96, 0, 224, 160, 48, "grid", "concrete"),
        box(416, 288, 0, 480, 352, 48, "grid", "concrete"),
    ]
    return "\n".join(['{', '"classname" "worldspawn"', '"mapversion" "220"', *brushes, '}'])


def points():
    middle, door_y = WIDTH // 2, DEPTH // 2
    found = [entity("door", origin=f"{middle} {door_y} 34", angle="0")]
    for y in (96, 224, 352):
        found.append(entity("info_team_spawn", origin=f"64 {y} 40", angle="0", team="Blue"))
        found.append(entity("info_team_spawn", origin=f"{WIDTH - 64} {y} 40", angle="180", team="Red"))
    for x, y in ((192, 320), (448, 128), (368, 64), (272, 384)):
        found.append(entity("info_player_start", origin=f"{x} {y} 40", angle="90"))
    for x, y in ((140, 300), (156, 300), (500, 140), (500, 156)):
        found.append(entity("prop", origin=f"{x} {y} 16", model="crates:crate_small"))
    for x, y in ((160, 112), (160, 336), (480, 112), (480, 336)):
        found.append(entity("light", origin=f"{x} {y} 112", light="320", _color="255 236 210"))
    found.append(entity("light_spot", origin=f"{middle} {door_y} 120", light="260", angles="-90 0 0", _cone="35"))
    found.append("\n".join([
        "{", '"classname" "zone"', '"name" "middle"',
        box(middle - 64, door_y - 64, 0, middle + 64, door_y + 64, 96, "trigger"),
        "}",
    ]))
    for x, y, z, weapon in (
        (96, 176, 1, "primary"), (224, 400, 1, "secondary"), (256, 48, 1, "any"),
        (400, 400, 1, "primary"), (544, 176, 1, "secondary"), (416, 48, 1, "any"),
        (192, 128, 49, "primary"), (448, 320, 49, "primary"), (64, 416, 1, "any"),
        (576, 32, 1, "any"), (272, 304, 1, "secondary"), (368, 144, 1, "secondary"),
    ):
        found.append(entity("weapon_spot", origin=f"{x} {y} {z}", weapon=weapon, chance="100"))
    for x, y in (
        (128, 48), (64, 288), (240, 224), (400, 224), (576, 288), (512, 400),
        (40, 40), (600, 408), (160, 416), (480, 32), (280, 120), (360, 336),
    ):
        found.append(entity("ammo_spot", origin=f"{x} {y} 1", chance="100"))
    return found


OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text("// Game: TrueSandbox\n// Format: Valve\n" + "\n".join([world(), *points()]) + "\n", encoding="utf-8", newline="\n")
print(f"Wrote {OUT}")
