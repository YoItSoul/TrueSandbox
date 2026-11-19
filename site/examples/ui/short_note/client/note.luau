--!strict

local SHOW_SECONDS = 3

local note = UI.panel({
    anchor = "bottom_center",
    offset = { x = 0, y = -96 },
    box = "card",
    clickThrough = true,
    visible = false,
})
local words = UI.label({ parent = note, text = "" })

local function tell(text: string)
    words.text = text
    note:showFor(SHOW_SECONDS)
end

tell("Saved your build")
