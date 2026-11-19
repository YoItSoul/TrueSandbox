--!strict

-- ============================================================
-- Pip's name and health bar, always facing the camera
-- ============================================================
-- Both hang on Pip's entity, so they move with Pip without a line of
-- code per frame.
--   * The name is a world label: text drawn by the world itself,
--     cheap enough to put over every player in a game.
--   * The health bar is a screen (any widgets, here one bar) that's a
--     billboard: it turns to face the camera, whichever way the view
--     is turned. constantSize keeps both the same size on screen at
--     any zoom, and onTop draws them over walls, so they're always
--     readable, even when Pip stands behind the house.
-- What Pip says floats over them for a few seconds.
-- ============================================================

local Iso = require("../shared/iso")

local NAME_ABOVE = vector.create(0, 1.55, 0)
local BAR_ABOVE = vector.create(0, 1.25, 0)
local SPEECH_ABOVE = vector.create(0, 1.95, 0)
local SPEECH_SECONDS = 4
local BAR_WIDTH = 120
local BAR_HEIGHT = 14

local pip: Entity? = nil
local speech: UIWorldLabel? = nil

Net.listen(Iso.PipIs, function(data)
    pip = data.pip
    UI.worldLabel({ entity = data.pip, position = NAME_ABOVE, text = "Pip  ·  click to talk", textSize = 20, onTop = true })
    local board = UI.screen({
        entity = data.pip,
        position = BAR_ABOVE,
        width = BAR_WIDTH,
        height = BAR_HEIGHT,
        billboard = true,
        constantSize = true,
        onTop = true,
        box = "none",
    })
    UI.bar({ parent = board, value = data.health, max = data.maxHealth, width = BAR_WIDTH, height = BAR_HEIGHT })
end)

Net.listen(Iso.Said, function(said)
    if not pip or not (pip :: Entity):isValid() then
        return
    end
    if speech then
        speech:destroy()
    end
    local line = UI.worldLabel({
        entity = pip :: Entity,
        position = SPEECH_ABOVE,
        text = said.line,
        textSize = 22,
        color = Color.fromHex("#ffe9a8"),
        onTop = true,
    })
    speech = line
    Timers.after(SPEECH_SECONDS, function()
        if line:isValid() then
            line:destroy()
        end
    end)
end)
