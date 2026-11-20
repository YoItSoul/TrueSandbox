--!strict

local window = UI.window({ title = "Paint color", width = 440, gap = 12 })
local picker = UI.colorPicker({ parent = window, color = Color.fromHex("#e8a33a") })

-- Recent colors are the player's own, kept from one game to the next. Start them off only once.
if #picker.recent == 0 then
    picker.recent = {
        Color.fromHex("#3a7bd5"),
        Color.fromHex("#4caf50"),
        Color.fromHex("#e53935cc"),
        Color.fromHex("#fdd835"),
    }
end

picker.picked:connect(function(color)
    Log.info(`The next prop is painted {color.r}, {color.g}, {color.b}`)
end)
