--!strict

-- ============================================================
-- Health bars over the targets
-- ============================================================
-- Each target gets one billboard screen hanging on its entity: its
-- name over a health bar, on a card so it reads against any floor.
-- A billboard always faces the camera, and
-- constantSize keeps it the same size on screen at any zoom, so it's
-- always readable from above. The server says when a target's health
-- changes; that is the only time anything here runs. When a target
-- is gone, its screen goes with its entity.
-- ============================================================

local Targets = require("../shared/targets")

-- Above the head and a little up the screen (-Z, since this camera
-- never turns), so a plate seen from above sits beside its target
-- instead of over it.
local ABOVE_HEAD = vector.create(0, 1.5, -1.2)
local WIDTH = 112
local HEIGHT = 62
local INSIDE_WIDTH = 80
local NAME_SIZE = 14
local BAR_HEIGHT = 8
local HEALTHY = Color.fromHex("#5cd37a")
local HURT = Color.fromHex("#ff6b5b")
local HURT_BELOW = 0.35

local bars: { [number]: UIBar } = {}

local function barFor(state: Targets.TargetState): UIBar
    local known = bars[state.target.id]
    if known and known:isValid() then
        return known
    end
    local board = UI.screen({
        entity = state.target,
        position = ABOVE_HEAD,
        width = WIDTH,
        height = HEIGHT,
        billboard = true,
        constantSize = true,
        box = "card",
        gap = 4,
    })
    UI.label({ parent = board, text = state.name, textSize = NAME_SIZE, align = "center", width = INSIDE_WIDTH })
    local bar = UI.bar({ parent = board, value = state.health, max = state.maxHealth, width = INSIDE_WIDTH, height = BAR_HEIGHT })
    bars[state.target.id] = bar
    return bar
end

Net.listen(Targets.TargetChanged, function(state)
    local bar = barFor(state)
    bar.max = state.maxHealth
    bar.value = state.health
    bar.color = if state.health / state.maxHealth > HURT_BELOW then HEALTHY else HURT
end)
