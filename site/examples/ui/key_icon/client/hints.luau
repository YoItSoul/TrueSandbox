--!strict

-- Each hint is the action's key as the player sees it, and what it
-- does. The icons change by themselves when the player picks up a
-- controller or moves a key in the settings.
local HINTS = {
    { action = "use", does = "Use" },
    { action = "jump", does = "Jump" },
    { action = "fire", does = "Fire" },
    { action = "aim", does = "Aim" },
}

local sizes = UI.getTheme().sizes
local bar = UI.panel({
    anchor = "bottom_center",
    offset = { x = 0, y = -40 },
    layout = "row",
    gap = sizes.gapLarge,
    box = "window",
})

for _, hint in HINTS do
    local row = UI.panel({ parent = bar, layout = "row", gap = sizes.gapSmall })
    UI.keyIcon({ parent = row, action = hint.action })
    UI.label({ parent = row, text = hint.does, verticalAlign = "center" })
end
