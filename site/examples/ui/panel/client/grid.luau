--!strict

local window = UI.panel({ anchor = "center", gap = 12 })
UI.label({ parent = window, text = "Materials", role = "heading" })
local tiles = UI.panel({ parent = window, layout = "grid", columns = 3, gap = 8 })
for _, name in { "Wood", "Metal", "Glass", "Rubber", "Concrete", "Ice" } do
    local tile = UI.panel({ parent = tiles, box = "card", width = 140 })
    UI.label({ parent = tile, text = name, align = "center" })
end
local row = UI.panel({ parent = window, layout = "row", gap = 8 })
UI.button({ parent = row, text = "Cancel" })
UI.button({ parent = row, text = "Apply", style = "primary" })
