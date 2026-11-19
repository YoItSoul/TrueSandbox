--!strict

local ROW_HEIGHT = 48
local HEIGHT = 480
local ROWS = math.ceil(HEIGHT / ROW_HEIGHT) + 1

local names: { string } = {}
for index = 1, 10000 do
    table.insert(names, `Thing {index}`)
end

local list = UI.scroll({ anchor = "center", width = 520, height = HEIGHT, gap = 0, box = "window" })
local above = UI.panel({ parent = list, height = 0 })
local rows: { UILabel } = {}
for _ = 1, ROWS do
    local row =
        UI.label({ parent = list, text = "", height = ROW_HEIGHT, verticalAlign = "center" })
    table.insert(rows, row)
end
local below = UI.panel({ parent = list, height = 0 })

-- Fills the rows for a list scrolled `top` pixels down.
local function showFrom(top: number)
    local first = math.clamp(top // ROW_HEIGHT, 0, math.max(#names - ROWS, 0))
    above.height = first * ROW_HEIGHT
    for index, row in rows do
        row.text = names[first + index] or ""
    end
    below.height = math.max(#names - first - ROWS, 0) * ROW_HEIGHT
end

list.scrolled:connect(showFrom)
list.scrollTop = 4321 * ROW_HEIGHT
showFrom(list.scrollTop)
