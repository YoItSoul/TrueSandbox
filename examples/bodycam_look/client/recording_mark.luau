--!strict

local RECORDING_TEXT = "REC ●"
local RECORDING_ANCHOR: UIAnchor = "top_left"
local RECORDING_OFFSET = table.freeze({ x = 40, y = 32 })
local RECORDING_COLOR = table.freeze({ r = 1, g = 0.15, b = 0.1, a = 1 })
local RECORDING_SIZE = 28
local UNDER_THE_LENS: UILayer = "under_look"

UI.label({
    anchor = RECORDING_ANCHOR,
    offset = RECORDING_OFFSET,
    text = RECORDING_TEXT,
    color = RECORDING_COLOR,
    textSize = RECORDING_SIZE,
    layer = UNDER_THE_LENS,
})
