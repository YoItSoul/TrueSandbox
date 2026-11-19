--!strict

local HudLayout = require("./modules/hud_layout")

UI.bar({
    anchor = HudLayout.ANCHOR,
    offset = HudLayout.HEALTH_BAR_OFFSET,
    value = LocalPlayer.bind.health,
    max = LocalPlayer.bind.maxHealth,
})
