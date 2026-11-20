--!strict

local row = UI.panel({ anchor = "center", gap = 10, width = 480 })
local shown = UI.label({ parent = row, text = "Music: 80%" })
local volume = UI.slider({ parent = row, min = 0, max = 1, step = 0.05, value = 0.8 })
volume.changed:connect(function(value)
    shown.text = `Music: {math.round(value * 100)}%`
end)
