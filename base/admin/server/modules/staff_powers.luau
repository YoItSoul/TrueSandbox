--!strict

-- ============================================================
-- Admin: noclip, god, and slay
-- ============================================================
--   noclip [player]   fly through walls, or stop
--   god [player]      take no harm, or stop
--   slay <player>     kill them on the spot
--
-- Noclip and god are the engine's own staff powers (player.noclip,
-- player.god). Every player's game shows them: a noclipping body is
-- see-through with "staff noclip" over it, and "god" floats over a
-- god's head. That's the answer to the oldest admin trope there is,
-- the admin who noclips through a base unseen: here it's seen,
-- live, by everyone. Barriers a game mode puts up still stop a
-- noclipping admin, like everyone else.
--
-- A host can hide the marks with show_staff_powers = false in
-- admin.toml's [accountability] (player.staffPowersShown); the
-- admin log still has every turn on and off.
--
-- All three need duty when duty_required is on (the default), and
-- turning noclip or god off never does.
-- ============================================================

local Actions = require("./actions")
local AdminLog = require("./admin_log")
local Ranks = require("./ranks")
local Telling = require("./telling")

type Power = "noclip" | "god"

local function isOn(player: ServerPlayer, power: Power): boolean
    return if power == "noclip" then player.noclip else player.god
end

local function setOn(player: ServerPlayer, power: Power, on: boolean)
    player.staffPowersShown = Ranks.accountability().showStaffPowers
    if power == "noclip" then
        player.noclip = on
    else
        player.god = on
    end
end

local function whose(actor: ServerPlayer?, target: ServerPlayer): string
    return if target == actor then "" else ` for {target.name}`
end

-- Turns a power on or off; wanted nil flips it.
local function switch(actor: ServerPlayer?, target: ServerPlayer, power: Power, wanted: boolean?): string
    local on = if wanted == nil then not isOn(target, power) else wanted
    local problem = Actions.gate(actor, power, target, not on)
    if problem then
        return problem
    elseif isOn(target, power) == on then
        return `{power} is already {if on then "on" else "off"}{whose(actor, target)}.`
    end
    setOn(target, power, on)
    local state = if on then "on" else "off"
    AdminLog.record(`{AdminLog.who(actor)} turned {power} {state}{if target == actor then "" else " for " .. AdminLog.who(target)}`)
    AdminLog.publish(actor, `turned {power} {state}{whose(actor, target)}`)
    Telling.tellOtherStaff(`{Actions.byName(actor)} turned {power} {state}{whose(actor, target)}.`, { actor })
    return `{if power == "noclip" then "Noclip" else "God"} {state}{whose(actor, target)}.`
end

local function slay(actor: ServerPlayer?, target: ServerPlayer): string
    local problem = Actions.gate(actor, "slay", target)
        or (if not target.isAlive then `{target.name} isn't alive.` else nil)
    if problem then
        return problem
    end
    target:kill()
    AdminLog.record(`{AdminLog.who(actor)} slayed {AdminLog.who(target)}`)
    AdminLog.publish(actor, `slayed {target.name}`)
    Telling.announce(`{Actions.byName(actor)} slayed {target.name}.`)
    return `Slayed {target.name}.`
end

-- Going off duty ends both, in the log like any other turn off,
-- whatever their rank can do by now.
local function drop(player: ServerPlayer)
    for _, power: Power in { "noclip", "god" } :: { Power } do
        if isOn(player, power) then
            setOn(player, power, false)
            AdminLog.record(`{AdminLog.who(player)} turned {power} off`)
            AdminLog.publish(player, `turned {power} off`)
        end
    end
end

return table.freeze({
    switch = switch,
    slay = slay,
    drop = drop,
})
