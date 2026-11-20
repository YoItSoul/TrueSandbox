--!strict

local row = UI.panel({ anchor = "center", layout = "row", gap = 12 })
UI.label({ parent = row, text = "Shadows", verticalAlign = "center", width = 180 })
local quality = UI.dropdown({ parent = row, options = { "Off", "Low", "Medium", "High" }, selected = 3, width = 220 })
quality.changed:connect(function(picked)
    Log.info(`shadows {quality.options[picked]}`)
end)
