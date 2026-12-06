--!strict

-- ============================================================
-- The spawn menu: text kept in from the edges
-- ============================================================
-- No text sits closer than TEXT_EDGE to a column's edge. A row card
-- keeps that room inside itself; a heading or a column of settings
-- gets it from this: a row with an empty spacer first, and the text
-- (or a column for it) after.
-- ============================================================

local Layout = require("./layout")

-- A heading in `parent`, kept in from its left edge.
local function heading(parent: UIParent, text: string, width: number): UILabel
    local row = UI.panel({ parent = parent, layout = "row", gap = 0 })
    UI.panel({ parent = row, box = "none", width = Layout.TEXT_EDGE, height = 1 })
    return UI.label({ parent = row, text = text, role = "label", width = width - Layout.TEXT_EDGE })
end

-- A column in `parent`, kept in from its left edge, for things to go in.
local function column(parent: UIParent, gap: number): UIPanel
    local row = UI.panel({ parent = parent, layout = "row", gap = 0 })
    UI.panel({ parent = row, box = "none", width = Layout.TEXT_EDGE, height = 1 })
    return UI.panel({ parent = row, gap = gap })
end

return table.freeze({ heading = heading, column = column })
