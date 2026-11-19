--!strict

local SCREEN_MARGIN = 32
local BASE_HEALTH_CARD_HEIGHT = 72
local SPACE_ABOVE_BASE_HEALTH_CARD = 16
local ROW_SPACING = 40
local BAR_BOTTOM = SCREEN_MARGIN + BASE_HEALTH_CARD_HEIGHT + SPACE_ABOVE_BASE_HEALTH_CARD

local HudLayout = {
    ANCHOR = "bottom_left" :: UIAnchor,
    HEALTH_BAR_OFFSET = table.freeze({ x = SCREEN_MARGIN, y = -BAR_BOTTOM }),
    WARNING_OFFSET = table.freeze({ x = SCREEN_MARGIN, y = -(BAR_BOTTOM + ROW_SPACING) }),
    WARNING_COLOR = table.freeze({ r = 1, g = 0.2, b = 0.2, a = 1 }),
}

return table.freeze(HudLayout)
