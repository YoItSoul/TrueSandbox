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
-- A host can hide the marks with staff_powers_shown = false in
-- admin.toml's [accountability] (player.staffPowersShown); the
-- admin log still has every turn on and off.
--
-- All three need duty when duty_required is on (the default), and
-- turning noclip or god off never does.
--
-- Noclip and god are also freedoms (decision 0097): on a server
-- that lets everyone fly, like Sandbox, anyone switches noclip on
-- for themselves, unlogged and with a lighter mark. So "noclip"
-- with nobody named uses the freedom when you may, the same as any
-- player's key; staff noclip is for a server that doesn't let
-- everyone, and for turning it on for someone else.
-- ============================================================

local ActionLimits = require("./action_limits")
local Actions = require("./actions")
local AdminLog = require("./admin_log")
local Ranks = require("./ranks")
local Telling = require("./telling")
local Told = require("../../shared/told")

type Power = "noclip" | "god"

local function isOn(player: ServerPlayer, power: Power): boolean
    return if power == "noclip" then player.noclip else player.god
end

local function setOn(player: ServerPlayer, power: Power, on: boolean)
    player.staffPowersShown = Ranks.accountability().staffPowersShown
    if power == "noclip" then
        player.noclip = on
    else
        player.god = on
    end
end

local function whose(actor: ServerPlayer?, target: ServerPlayer): string
    return if target == actor then "" else ` for {target.name}`
end

type Values = { [string]: Told.Value }

-- The values for a line about a power: on or off, and whose it is
-- when it's someone else's.
local function valuesOf(actor: ServerPlayer?, target: ServerPlayer, power: Power, on: boolean): Values
    local values: Values = { power = power, state = Told.make(if on then "on" else "off") }
    if target ~= actor then
        values.name = target.name
    end
    return values
end

-- "Noclip on." or "God off for Bea.", in each player's language.
local function turned(actor: ServerPlayer?, target: ServerPlayer, power: Power, on: boolean): Told.Told
    local values = valuesOf(actor, target, power, on)
    local forSomeone = target ~= actor
    if power == "noclip" then
        return Told.make(if forSomeone then "Noclip {state} for {name}." else "Noclip {state}.", values)
    end
    return Told.make(if forSomeone then "God {state} for {name}." else "God {state}.", values)
end

-- Turns a power on or off; wanted nil flips it.
local function switch(actor: ServerPlayer?, target: ServerPlayer, power: Power, wanted: boolean?): Telling.Said
    local on = if wanted == nil then not isOn(target, power) else wanted
    local problem = Actions.gate(actor, power, target, not on)
    local forSomeone = target ~= actor
    if problem then
        return problem
    elseif isOn(target, power) == on then
        local values = valuesOf(actor, target, power, on)
        if forSomeone then
            return Told.make("{power} is already {state} for {name}.", values)
        end
        return Told.make("{power} is already {state}.", values)
    end
    setOn(target, power, on)
    local state = if on then "on" else "off"
    AdminLog.record(`{AdminLog.who(actor)} turned {power} {state}{if target == actor then "" else " for " .. AdminLog.who(target)}`)
    AdminLog.publish(actor, `turned {power} {state}{whose(actor, target)}`)
    local values = valuesOf(actor, target, power, on)
    values.by = Actions.byWho(actor)
    local line = if forSomeone then "{by} turned {power} {state} for {name}." else "{by} turned {power} {state}."
    Telling.tellOtherStaff(Told.make(line, values), { actor })
    return turned(actor, target, power, on)
end

-- Your own noclip or god as a freedom, when you may use it, or
-- why not for someone without the staff power. nil leaves it to
-- the staff power: on a server that doesn't let everyone, or to
-- turn staff noclip off again.
local function asFreedom(player: ServerPlayer, power: Power): Telling.Said?
    if isOn(player, power) then
        return nil
    end
    if player:usesFreedom(power) then
        player:stopUsingFreedom(power)
        return turned(player, player, power, false)
    end
    local switched, reason = player:useFreedom(power)
    if switched then
        return turned(player, player, power, true)
    end
    return if Ranks.has(player, power) then nil else reason
end

local function slay(actor: ServerPlayer?, target: ServerPlayer): Telling.Said
    local problem = Actions.gate(actor, "slay", target)
        or (if not target.isAlive then Told.make("{name} isn't alive.", { name = target.name }) else nil)
        or ActionLimits.problem(actor, "slay")
    if problem then
        return problem
    end
    ActionLimits.note(actor, "slay")
    target:kill()
    AdminLog.record(`{AdminLog.who(actor)} slayed {AdminLog.who(target)}`)
    AdminLog.publish(actor, `slayed {target.name}`)
    Telling.announce(Told.make("{by} slayed {name}.", { by = Actions.byWho(actor), name = target.name }))
    return Told.answer("Slayed {name}.", { name = target.name })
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
    asFreedom = asFreedom,
    slay = slay,
    drop = drop,
})
