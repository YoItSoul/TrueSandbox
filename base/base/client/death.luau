--!strict

-- ============================================================
-- "You died"
-- ============================================================
-- While you're dead, the middle of the screen says so and counts
-- down to coming back (server/respawn.luau brings you back). A game
-- mode that turns automatic respawning off can post
-- Messages.post("base:respawn", { automatic = false }) here too,
-- and only "You died" shows.
-- ============================================================

local Shared = require("../shared/base")

local RESPAWN_SECONDS = Shared.RESPAWN_SECONDS

-- One card in the middle: the title, and the countdown under it. It
-- never catches the pointer (clickThrough), so menus still work.
local card = UI.panel({
    anchor = "center",
    offset = { x = 0, y = -80 },
    box = "card",
    width = 320,
    gap = 4,
    clickThrough = true,
    visible = false,
})
UI.label({ parent = card, text = "You died", role = "title", align = "center" })
local countdown = UI.label({ parent = card, text = "", role = "small", align = "center", visible = false })

-- "base:respawn" { automatic = false } leaves out the countdown.
local respawning = { automatic = true }
local diedAt: number? = nil

Messages.takeSettings("base:respawn", respawning)

-- The countdown goes by the game's clock, Timers.now(), the same one
-- server/respawn.luau waits on, so it reaches 0 as you come back.
Events.LocalPlayerDied:connect(function()
    diedAt = Timers.now()
end)

Events.Update:connect(function()
    local isDead = LocalPlayer:isValid() and not LocalPlayer.isAlive and diedAt ~= nil
    card.visible = isDead
    countdown.visible = isDead and respawning.automatic
    if isDead and respawning.automatic and diedAt then
        local left = math.max(0, math.ceil(RESPAWN_SECONDS - (Timers.now() - diedAt)))
        countdown.text = if left > 0 then `You'll be back in {left}` else "Bringing you back..."
    end
    if LocalPlayer.isAlive then
        diedAt = nil
    end
end)
