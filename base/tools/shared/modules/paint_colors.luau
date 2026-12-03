--!strict

-- The colors Paint can use, picked in the tool menu. Both sides
-- need the list: your game shows the names, the server paints.
-- Light, Lamp, and Trails use them too.

export type PaintColor = { name: string, color: vector }

local PAINT_COLORS: { PaintColor } = {
    { name = "Red", color = vector.create(0.9, 0.2, 0.15) },
    { name = "Orange", color = vector.create(0.95, 0.5, 0.1) },
    { name = "Yellow", color = vector.create(0.95, 0.8, 0.2) },
    { name = "Green", color = vector.create(0.25, 0.8, 0.3) },
    { name = "Blue", color = vector.create(0.2, 0.55, 0.95) },
    { name = "Purple", color = vector.create(0.6, 0.3, 0.85) },
    { name = "White", color = vector.create(1, 1, 1) },
    { name = "Black", color = vector.create(0.08, 0.08, 0.08) },
}

return table.freeze(PAINT_COLORS)
