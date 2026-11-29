--!strict

local DESIGN_WIDTH = 1920
local DESIGN_HEIGHT = 1080

local function size(): (number, number)
    local textScale = Accessibility.current().textScale
    return math.floor(DESIGN_WIDTH / textScale), math.floor(DESIGN_HEIGHT / textScale)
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
    Events.SettingsClosed:connect(changed)
end

return table.freeze({
    size = size,
    fitWidth = fitWidth,
    fitHeight = fitHeight,
    columns = columns,
    onChanged = onChanged,
})
