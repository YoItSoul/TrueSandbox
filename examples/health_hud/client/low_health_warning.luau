--!strict

local Constants = require("../shared/constants")
local HudLayout = require("./modules/hud_layout")

local WARNING_TEXT = "LOW HEALTH"

local function isLowHealth(health: number): boolean
    return health <= LocalPlayer.maxHealth * Constants.LOW_HEALTH_FRACTION
end

local warning = UI.label({
    anchor = HudLayout.ANCHOR,
    offset = HudLayout.WARNING_OFFSET,
    text = WARNING_TEXT,
    color = HudLayout.WARNING_COLOR,
    visible = isLowHealth(LocalPlayer.health),
})

LocalPlayer.healthChanged:connect(function(newHealth)
    warning.visible = isLowHealth(newHealth)
end)
