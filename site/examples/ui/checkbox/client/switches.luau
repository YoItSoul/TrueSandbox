--!strict

local list = UI.panel({ anchor = "center", gap = 10, width = 420 })
local subtitles = UI.checkbox({ parent = list, text = "Subtitles", checked = true })
UI.checkbox({ parent = list, text = "Show damage numbers" })
subtitles.changed:connect(function(isOn)
    Log.info(`subtitles {isOn}`)
end)
