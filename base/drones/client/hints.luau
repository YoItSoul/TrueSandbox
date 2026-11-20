--!strict

-- ============================================================
-- Drones: how to bring one down
-- ============================================================
-- The first time a drone comes near you in a game, a light card at
-- the bottom of the screen says how to bring it down, for a few
-- seconds: go for the fans, since the body's armor stops most of a
-- hit while both fans spin. Like every hint, it's left out with hints
-- off in the game's settings. Timers count the game's own time, so
-- the card stays up just as long at any frame rate.
--
-- Every drone body carries the "drone_body" tag (server/modules/
-- drone.luau), and tags reach players' games, so this file finds
-- them with Entities.withTag and needs nothing from the server.
-- ============================================================

local NEAR = 40 -- meters
local SHOWN_SECONDS = 8
local CHECK_SECONDS = 0.5
-- Above the hand's and the tool gun's card, so both can show.
local FROM_BOTTOM = -150

local card = UI.panel({
    anchor = "bottom_center",
    offset = { x = 0, y = FROM_BOTTOM },
    box = "card",
    gap = 2,
    clickThrough = true,
    visible = false,
})
UI.label({ parent = card, text = "A drone" })
UI.label({
    parent = card,
    text = "Shoot its fans first: while both spin, its armor stops most of a hit.\n"
        .. "One fan off and it limps; both, and it falls.",
    role = "small",
})

local function isDroneNear(): boolean
    for _, body in Entities.withTag("drone_body") do
        if vector.magnitude(body.position - LocalPlayer.position) < NEAR then
            return true
        end
    end
    return false
end

local checking: Connection? = nil
checking = Timers.every(CHECK_SECONDS, function()
    if not LocalPlayer:isValid() or not Accessibility.current().hints or not isDroneNear() then
        return
    end
    if checking then
        checking:disconnect()
    end
    card.visible = true
    Timers.after(SHOWN_SECONDS, function()
        card.visible = false
    end)
end)
