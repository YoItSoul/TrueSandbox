--!strict

-- Paints each row of the pile of crates its own color, on this player's screen only.
-- The wine bottles on top are above the fourth row, so they keep their own colors.
local PILE = vector.create(0, 1, -6)
local CRATE_HEIGHT = 0.51
local ROW_COLORS = {
    Color.new(0.85, 0.25, 0.2),
    Color.new(0.95, 0.7, 0.2),
    Color.new(0.3, 0.7, 0.35),
    Color.new(0.25, 0.5, 0.9),
}

for _, thing in Entities.inRadius(PILE, 1.5) do
    local color = ROW_COLORS[math.floor(thing.position.y / CRATE_HEIGHT) + 1]
    if color then
        Materials.usePreset(thing, "paint")
        Materials.setParameter(thing, "color", color)
    end
end
