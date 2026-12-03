--!strict

-- The smallest screen the menu lays itself out for. A smaller window
-- (or a game with no window at all, which says 100 x 100) shows the
-- top left of that, instead of tiles with no room for their names.
local LEAST_WIDTH = 960
local LEAST_HEIGHT = 540

local function size(): (number, number)
    local width, height = UI.screenSize()
    return math.max(math.floor(width), LEAST_WIDTH), math.max(math.floor(height), LEAST_HEIGHT)
end

local function fitWidth(most: number, margin: number): number
    local width = size()
    return math.floor(math.min(most, width - 2 * margin))
end

local function fitHeight(most: number, margin: number): number
    local _, height = size()
    return math.floor(math.min(most, height - 2 * margin))
end

local function columns(room: number, least: number, gap: number, fewest: number, most: number): number
    return math.clamp(math.floor((room + gap) / (least + gap)), fewest, most)
end

local function onChanged(changed: () -> ())
    Events.ScreenResized:connect(function()
        changed()
    end)
end

return table.freeze({
    size = size,
    fitWidth = fitWidth,
    fitHeight = fitHeight,
    columns = columns,
    onChanged = onChanged,
})
