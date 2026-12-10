--!strict

-- ============================================================
-- Admin: what admins can do to a player
-- ============================================================
-- Each action starts with the same gate: does the one asking have
-- the power, and do they outrank the person? (actor is nil when
-- the server window asked: it can do anything.) Only then does
-- anything happen, and every action ends in the admin log.
--
-- Each returns what to tell the one who asked: what happened, or
-- why it didn't.
-- ============================================================

local ActionLimits = require("./action_limits")
local LimitLists = require("./limit_lists")
local AdminLog = require("./admin_log")
local DutyState = require("./duty_state")
local Ranks = require("./ranks")
local Shared = require("../../shared/admin")
local Telling = require("./telling")
local Told = require("../../shared/told")

export type MuteKind = "chat" | "voice" | "both"

local MUTES_KEY = "mutes"

-- Powers that change the world wait for duty, and for the end of a
-- round the actor is playing in (admin.toml's [accountability]).
-- Undoing, like turning noclip off, never waits.
local function dutyProblem(actor: ServerPlayer?, power: string): Telling.Said?
    if not actor or not table.find(Shared.DUTY_POWERS, power) then
        return nil
    end
    local rules = Ranks.accountability()
    if rules.dutyRequired and not DutyState.isOnDuty(actor) then
        return Told.make("You're off duty. Type duty to go on duty first (everyone is told).")
    elseif not rules.powersWhilePlaying and DutyState.isPlaying(actor) then
        return Told.make(
            "You're playing in this round, so that waits until you're out of it. Kick, ban, and mute still work."
        )
    end
    return nil
end

local function gate(actor: ServerPlayer?, power: string, target: ServerPlayer?, isUndoing: boolean?): Telling.Said?
    if not Ranks.has(actor, power) then
        return Told.make("Your rank doesn't have the {power} power.", { power = power })
    end
    local problem = if isUndoing then nil else dutyProblem(actor, power)
    if problem then
        return problem
    end
    if target and actor and target ~= actor and not Ranks.outranks(actor, target) then
        return Told.make(
            "{name}'s rank is the same as yours or higher, so you can't do that to them.",
            { name = target.name }
        )
    end
    return nil
end

local function byName(actor: ServerPlayer?): string
    return if actor then actor.name else "The server"
end

-- Who did it, for a Told: their name, or "The server" in each
-- player's language.
local function byWho(actor: ServerPlayer?): Told.Value
    return if actor then actor.name else Told.make("The server")
end

local function lengthText(seconds: number?): string
    if not seconds then
        return "for good"
    elseif seconds % 86400 == 0 then
        return `for {seconds // 86400} day{if seconds == 86400 then "" else "s"}`
    elseif seconds % 3600 == 0 then
        return `for {seconds // 3600} hour{if seconds == 3600 then "" else "s"}`
    elseif seconds < 60 then
        return `for {seconds} second{if seconds == 1 then "" else "s"}`
    end
    return `for {math.ceil(seconds / 60)} minutes`
end

-- ============================================================
-- 1. Kick and ban
-- ============================================================

local function kick(actor: ServerPlayer?, target: ServerPlayer, reason: string): Telling.Said
    local problem = gate(actor, "kick", target)
        or (if target == actor then Told.make("You can't kick yourself.") else nil)
        or ActionLimits.problem(actor, "kick")
    if problem then
        return problem
    end
    ActionLimits.note(actor, "kick")
    local because = if reason ~= "" then `: {reason}` else ""
    AdminLog.record(`{AdminLog.who(actor)} kicked {AdminLog.who(target)}{because}`)
    AdminLog.publish(actor, `kicked {target.name}{because}`)
    Telling.announce(if reason ~= ""
        then Told.make("{by} kicked {name}: {reason}.", { by = byWho(actor), name = target.name, reason = reason })
        else Told.make("{by} kicked {name}.", { by = byWho(actor), name = target.name }))
    target:kick(reason)
    return Told.answer("Kicked {name}.", { name = target.name })
end

-- Whether a ban this long is within what the actor may give: the
-- admin:longest_ban_hours limit, which their rank's longest_ban_hours
-- answers, and a role can raise.
local function lengthProblem(actor: ServerPlayer?, seconds: number?): Telling.Said?
    local hours = if actor then actor:limit(`{Mod.id}:longest_ban_hours`) else LimitLists.MOST
    if hours >= LimitLists.MOST then
        return nil
    elseif not seconds or seconds > hours * 3600 then
        return Told.make("You can ban for {hours} hours at most.", { hours = math.floor(hours) })
    end
    return nil
end

local function ban(
    actor: ServerPlayer?,
    target: ServerPlayer,
    seconds: number?,
    reason: string,
    note: string
): Telling.Said
    local problem = gate(actor, "ban", target)
        or (if target == actor then Told.make("You can't ban yourself.") else nil)
        or lengthProblem(actor, seconds)
        or ActionLimits.problem(actor, "ban")
    if problem then
        return problem
    end
    ActionLimits.note(actor, "ban")
    AdminLog.record(`{AdminLog.who(actor)} banned {AdminLog.who(target)} {lengthText(seconds)}: {reason}. Note: {note}`)
    AdminLog.publish(actor, `banned {target.name} {lengthText(seconds)}: {reason}`)
    Telling.announce(Told.make("{by} banned {name} {length}: {reason}.", {
        by = byWho(actor),
        name = target.name,
        length = Told.length(seconds),
        reason = reason,
    }))
    target:ban(reason, { duration = seconds, by = byName(actor), note = note })
    return Told.answer("Banned {name} {length}.", { name = target.name, length = Told.length(seconds) })
end

-- A ban for someone who already left: by their account only.
local function banAccount(
    actor: ServerPlayer?,
    accountId: string,
    name: string,
    seconds: number?,
    reason: string,
    note: string
): Telling.Said
    local problem = gate(actor, "ban", nil) or lengthProblem(actor, seconds) or ActionLimits.problem(actor, "ban")
    if problem then
        return problem
    end
    ActionLimits.note(actor, "ban")
    AdminLog.record(`{AdminLog.who(actor)} banned {name} ({accountId}) {lengthText(seconds)}: {reason}. Note: {note}`)
    AdminLog.publish(actor, `banned {name} {lengthText(seconds)}: {reason}`)
    Telling.announce(Told.make("{by} banned {name} {length}: {reason}.", {
        by = byWho(actor),
        name = name,
        length = Told.length(seconds),
        reason = reason,
    }))
    Bans.add({
        accountId = accountId,
        name = name,
        reason = reason,
        duration = seconds,
        by = byName(actor),
        note = note,
    })
    return Told.answer("Banned {name} {length}.", { name = name, length = Told.length(seconds) })
end

local function unban(actor: ServerPlayer?, entry: Ban): Telling.Said
    local problem = gate(actor, "unban", nil)
    if problem then
        return problem
    end
    local key = entry.accountId or entry.address or ""
    local name = Telling.bannedName(entry)
    if not Bans.remove(key) then
        return Told.make("{name} isn't banned any more.", { name = name })
    end
    AdminLog.record(`{AdminLog.who(actor)} lifted the ban on {name} ({key}), banned for {entry.reason}`)
    AdminLog.publish(actor, `lifted {name}'s ban for {entry.reason}`)
    Telling.tellStaff(Told.make("{by} lifted {name}'s ban.", { by = byWho(actor), name = name }))
    return Told.make("Lifted {name}'s ban.", { name = name })
end

-- ============================================================
-- 2. Mute
-- ============================================================
-- Chat mutes go through Base's chat mod (the "chat:muted" player
-- value); voice mutes through the engine (player.voiceMuted), so a
-- game mode's own voice rules can't undo them. Mutes are kept by
-- account with when they end, so leaving and joining again doesn't
-- get anyone out of one.

type MuteRecord = { chat: boolean, voice: boolean, ends: number? }

local function savedMutes(): { [string]: MuteRecord }
    return Storage.get(MUTES_KEY, {})
end

local function applyMute(player: ServerPlayer, record: MuteRecord?)
    player:setValue("chat:muted", if record and record.chat then true else nil)
    player.voiceMuted = record ~= nil and record.voice
end

local function setMute(player: ServerPlayer, record: MuteRecord?)
    local account = player.accountId
    if account then
        local mutes: { [string]: any } = savedMutes() :: any
        mutes[account] = record
        Storage.set(MUTES_KEY, mutes)
    end
    applyMute(player, record)
end

-- Puts back a mute that was still running when the player left.
local function restoreMute(player: ServerPlayer)
    local record = if player.accountId then savedMutes()[player.accountId] else nil
    if record and record.ends and record.ends <= os.time() then
        setMute(player, nil)
        return
    end
    applyMute(player, record)
    if record and record.ends then
        Timers.after(math.max(1, record.ends - os.time()), function()
            if player:isValid() then
                setMute(player, nil)
            end
        end)
    end
end

local function mute(
    actor: ServerPlayer?,
    target: ServerPlayer,
    kind: MuteKind,
    seconds: number?
): Telling.Said
    local problem = gate(actor, "mute", target)
    if problem then
        return problem
    end
    local record: MuteRecord = {
        chat = kind ~= "voice",
        voice = kind ~= "chat",
        ends = if seconds then os.time() + seconds else nil,
    }
    setMute(target, record)
    local what = if kind == "both" then "chat and voice" else kind
    AdminLog.record(`{AdminLog.who(actor)} muted {AdminLog.who(target)} ({what}) {lengthText(seconds)}`)
    AdminLog.publish(actor, `muted {target.name} ({what}) {lengthText(seconds)}`)
    Telling.announce(Told.make("{by} muted {name} ({what}) {length}.", {
        by = byWho(actor),
        name = target.name,
        what = Told.make(what),
        length = Told.length(seconds),
    }))
    if seconds then
        Timers.after(seconds, function()
            if target:isValid() then
                setMute(target, nil)
            end
        end)
    end
    return Told.answer("Muted {name}.", { name = target.name })
end

local function unmute(actor: ServerPlayer?, target: ServerPlayer): Telling.Said
    local problem = gate(actor, "mute", target)
    if problem then
        return problem
    end
    setMute(target, nil)
    AdminLog.record(`{AdminLog.who(actor)} unmuted {AdminLog.who(target)}`)
    AdminLog.publish(actor, `unmuted {target.name}`)
    Telling.announce(Told.make("{by} unmuted {name}.", { by = byWho(actor), name = target.name }))
    return Told.answer("Unmuted {name}.", { name = target.name })
end

local function isMuted(player: ServerPlayer): (boolean, boolean)
    return player:getValue("chat:muted") == true, player.voiceMuted
end

return table.freeze({
    gate = gate,
    byName = byName,
    byWho = byWho,
    lengthText = lengthText,
    kick = kick,
    ban = ban,
    banAccount = banAccount,
    unban = unban,
    mute = mute,
    unmute = unmute,
    isMuted = isMuted,
    restoreMute = restoreMute,
})
