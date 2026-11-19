--!strict

-- TOYS
-- Every rubber ball spawns in its own bright color.

local BALL = "toys:rubber_ball"

-- COLORS
-- A random hue at full strength, turned from hue, saturation, and value
-- into red, green, and blue.
local function brightColor(): Color
    local hue = math.random() * 6
    local saturation = 0.75
    local value = 0.95
    local strongest = value
    local weakest = value * (1 - saturation)
    local rising = weakest + (strongest - weakest) * (hue % 1)
    local falling = strongest - (strongest - weakest) * (hue % 1)
    local section = math.floor(hue)
    if section == 0 then
        return Color.new(strongest, rising, weakest)
    elseif section == 1 then
        return Color.new(falling, strongest, weakest)
    elseif section == 2 then
        return Color.new(weakest, strongest, rising)
    elseif section == 3 then
        return Color.new(weakest, falling, strongest)
    elseif section == 4 then
        return Color.new(rising, weakest, strongest)
    end
    return Color.new(strongest, weakest, falling)
end

-- SPAWNING
-- However a ball arrives (the spawn menu, a tool, another mod), it gets a
-- color, unless whoever spawned it already gave it one. Another mod
-- may have destroyed it the moment it spawned.
Events.EntitySpawned:connect(function(entity)
    if entity:isValid() and entity.model == BALL and entity.color == nil then
        entity.color = brightColor()
    end
end)
