--!strict

-- ============================================================
-- Admin: on duty and off duty
-- ============================================================
--   duty [on or off]   go on duty, or off; on its own, switches
--
-- Staff join off duty, and off duty they play like anyone else.
-- Going on duty is what unlocks the powers that change the world:
-- noclip, god, slay, teleports, freezing, clean-up, watching, and
-- map changes (shared/admin.luau's DUTY_POWERS). Kick, ban, mute,
-- and warn work either way.
--
-- Going on or off duty is said in chat, written in both logs, and
-- shown on the scoreboard ("off duty" after the rank). Going off
-- duty also ends noclip, god, and watching.
--
-- duty_required = false in admin.toml's [accountability] lets staff
-- use every power without it, and says so to players.
-- ============================================================

local AdminLog = require("./admin_log")
local DutyState = require("./duty_state")
local Ranks = require("./ranks")
local Spectating = require("./spectating")
local StaffPowers = require("./staff_powers")
local Telling = require("./telling")
local Told = require("../../shared/told")

-- wanted nil switches.
local function setDuty(actor: ServerPlayer?, wanted: boolean?): Telling.Said
    if not actor then
        return Told.make("The server window is always on duty.")
    elseif not Telling.isStaff(actor) then
        return Told.make("Only staff go on duty.")
    elseif not Ranks.accountability().dutyRequired then
        return Told.make("Staff here don't go on duty: their powers always work.")
    end
    local isOn = if wanted == nil then not DutyState.isOnDuty(actor) else wanted
    if isOn == DutyState.isOnDuty(actor) then
        return Told.make(if isOn then "You're on duty already." else "You're off duty already.")
    end
    if not isOn then
        StaffPowers.drop(actor)
        if actor.isSpectating then
            Spectating.stop(actor)
        end
    end
    DutyState.set(actor, isOn)
    local state = if isOn then "on" else "off"
    AdminLog.record(`{AdminLog.who(actor)} went {state} duty`)
    AdminLog.publish(actor, `went {state} duty`)
    Telling.announce(Told.make(if isOn then "{name} is on duty." else "{name} is off duty.", { name = actor.name }))
    Telling.showRank(actor)
    return Told.make(if isOn
        then "You're on duty: noclip, god, teleports, and the rest work now. Type duty again to go off."
        else "You're off duty, playing like anyone else.")
end

local function typed(caller: ServerPlayer?, words: { string }): Telling.Said
    local word = string.lower(words[1] or "")
    local wanted: boolean? = if word == "on" then true elseif word == "off" then false else nil
    return setDuty(caller, wanted)
end

local function forget(player: ServerPlayer)
    DutyState.forget(player)
end

return table.freeze({ setDuty = setDuty, typed = typed, forget = forget })
