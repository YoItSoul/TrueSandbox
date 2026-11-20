--!strict

local KINDS = { "Prop", "Weapon", "Vehicle", "Tool" }

local rows: { { string | number } } = {}
for index = 1, 10000 do
    table.insert(rows, { `Thing {index}`, KINDS[index % #KINDS + 1], (index * 37) % 1000 })
end

local window = UI.window({ title = "Everything spawned", width = 760, height = 620, gap = 12 })
local things = UI.table({
    parent = window,
    grow = true,
    columns = {
        { title = "Name" },
        { title = "Kind", width = 180 },
        { title = "Mass", width = 140, align = "end" },
    },
    rows = rows,
    sortColumn = 3,
    sortDescending = true,
    selected = { 1027 },
})
local picked = UI.label({ parent = window, text = "", role = "small" })

local function describe(selected: { number })
    local row = rows[selected[1]]
    picked.text = if row then `{row[1]} weighs {row[3]} kg` else "Nothing picked"
end

things.selectionChanged:connect(describe)
things.rowPressed:connect(function(row)
    Log.info(`Spawn another {rows[row][1]}`)
end)
describe(things.selected)
