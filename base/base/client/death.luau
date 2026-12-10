--!strict

-- ============================================================
-- "You died"
-- ============================================================
-- While you're dead, the middle of the screen says so and counts
-- down to coming back (server/respawn.luau brings you back). A game
-- mode that turns automatic respawning off can post
-- Messages.post("base:respawn", { automatic = false }) here too,
-- and only "You died" shows. It can add a `note` to say when you're
-- back instead, like "You'll watch until the next round."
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
local cause = UI.label({ parent = card, text = "", align = "center", width = 288, visible = false })
local countdown = UI.label({
    parent = card,
    text = "",
    role = "small",
    align = "center",
    width = 288,
    visible = false,
})

-- "base:respawn" { automatic = false } leaves out the countdown, and
-- shows the mode's `note` in its place.
local respawning = { automatic = true, note = "" }
local diedAt: number? = nil

Messages.takeSettings("base:respawn", respawning)

-- The countdown goes by the game's clock, Timers.now(), the same one
-- server/respawn.luau waits on, so it reaches 0 as you come back.
-- The card and its countdown only need frames while you're dead
-- (section below), so dying starts them and coming back stops them.
local startCountdown: () -> ()

Events.LocalPlayerDied:connect(function()
    diedAt = Timers.now()
    startCountdown()
end)

-- What got you, in a few words. The server sends it as you die
-- (server/deaths.luau); a kind nobody named here says nothing more.
local NO_ONE: { [string]: string } = {
    fall = "You fell too far.",
    drown = "You ran out of air.",
    explosion = "An explosion got you.",
    fire = "You burned.",
    crush = "Something crushed you.",
    prop = "Something hit you hard.",
    poison = "You were poisoned.",
    void = "You fell out of the world.",
}

-- A weapon's title as it reads mid-sentence: "Quiet pistol" becomes
-- "quiet pistol", while a name like "Herrington 11-87", "MX68" or
-- "Service Pistol" stays as written.
local function midSentence(title: string): string
    if string.match(title, "^%u[%l ]*$") then
        return string.lower(string.sub(title, 1, 1)) .. string.sub(title, 2)
    end
    return title
end

local function causeText(death: { killer: string, weapon: string, kind: string, isSelf: boolean }): string
    local weapon = midSentence(death.weapon)
    if death.killer ~= "" then
        local name = Players.shownText(death.killer)
        return if weapon ~= "" then `{name} got you with the {weapon}.` else `{name} got you.`
    end
    if death.isSelf then
        return if weapon ~= "" then `Your own {weapon} got you.` else "You got yourself."
    end
    return NO_ONE[death.kind] or ""
end

Net.listen(Shared.Died, function(death)
    cause.text = causeText(death)
    cause.visible = cause.text ~= ""
end)

local frameListener: Connection? = nil

local function everyFrame()
    local isDead = LocalPlayer:isValid() and not LocalPlayer.isAlive and diedAt ~= nil
    card.visible = isDead
    countdown.visible = isDead and (respawning.automatic or respawning.note ~= "")
    if isDead and respawning.automatic and diedAt then
        local left = math.max(0, math.ceil(RESPAWN_SECONDS - (Timers.now() - diedAt)))
        countdown.text = if left > 1 then `You'll be back in {left} seconds` elseif left == 1 then "You'll be back in 1 second" else "Bringing you back..."
    elseif isDead then
        countdown.text = respawning.note
    end
    if LocalPlayer.isAlive then
        diedAt = nil
        cause.visible = false
    end
    if not isDead and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

startCountdown = function()
    if not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
end

Events.LocalPlayerSpawned:connect(everyFrame)
