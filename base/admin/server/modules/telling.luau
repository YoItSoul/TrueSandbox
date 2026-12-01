--!strict

-- ============================================================
-- Admin: telling people
-- ============================================================
-- Three kinds of telling:
--
--   tell      one person: a chat line only they see, or a line in
--             the server window when the server window asked.
--   announce  what an admin did, for everyone ("Sam kicked Bea:
--             griefing."). With announce_actions = false in
--             admin.toml, only admins see these.
--   showRank  a player's rank, to their game (so the menu knows
--             what to offer) and as player values other mods read:
--               admin:rank    the rank's name, or nil for none; server only
--               admin:powers  the list of powers, server only
--               admin:title   the title, for everyone: the scoreboard
--                             shows it after the name, so players
--                             can always see who the admins are.
--             It also tells the game their permissions may have
--             changed (Permissions.refresh, while this mod decides
--             them), so every mod's menus on their game catch up,
--             and their level (Permissions.setLevel), which is what
--             player:outranks compares. And it gives them the roles
--             admin.toml lists for them (held_roles.luau).
--
-- Chat lines go through Base's chat mod ("chat:tell", "chat:say").
-- What players hear can be a Told instead of text (shared/told.luau):
-- a key and its values, which each player's game translates into
-- their own language and puts in their chat. announce takes only
-- Tolds; tell takes either.
--
-- Each Told line is also posted once on the server as "admin:said",
-- for other server mods (a log, a relay) and tests:
--   to      the one player's matchId, or nil for a line to many
--   staff   true when only staff hear it (a silent action, or
--           announce_actions = false)
--   text    the line in the server's language
--   told    the Told itself, to translate another way
--   silent  true for a silent action's line
--
-- A silent action (modules/silence.luau) is never announced to
-- players: other staff are told instead, with "(silent)" on the end.
-- ============================================================

local Shared = require("../../shared/admin")
local DutyState = require("./duty_state")
local HeldRoles = require("./held_roles")
local PermissionAnswers = require("./permission_answers")
local Ranks = require("./ranks")
local Silence = require("./silence")
local Told = require("../../shared/told")

export type Said = Told.Said

local EVERYONE: ValueOptions = { visibleTo = "everyone" }

-- A Told for one player's game, which translates it.
local function payloadOf(said: Told.Told, silent: boolean, isResult: boolean): Told.SaidPayload
    return { told = Json.encode(said :: any), silent = silent, isResult = isResult }
end

local function publish(said: Told.Told, to: string?, silent: boolean, staff: boolean)
    Messages.post("admin:said", {
        to = to,
        staff = staff,
        text = Told.text(said),
        told = said :: any,
        silent = silent,
    })
end

-- Text as it is; a Told in the host's language, for the server
-- window and the log.
local function textOf(said: Said): string
    return if type(said) == "string" then said else Told.text(said)
end

local function tell(player: ServerPlayer?, said: Said)
    if not player then
        Log.info(textOf(said))
    elseif type(said) == "string" then
        Messages.post("chat:tell", { matchId = player.matchId, text = said })
        Net.sendTo(Shared.Result, player, { text = said })
    else
        Net.sendTo(Told.Said, player, payloadOf(said, false, true))
        publish(said, player.matchId, false, false)
    end
end

-- A line in one player's chat, and not as the menu's answer.
local function tellLine(player: ServerPlayer, said: Told.Told)
    Net.sendTo(Told.Said, player, payloadOf(said, false, false))
    publish(said, player.matchId, false, false)
end

local function isStaff(player: ServerPlayer): boolean
    return Ranks.rankOf(player) ~= nil
end

-- A line for everyone's chat, like a vote starting.
local function say(said: Told.Told)
    Log.info(Told.text(said))
    publish(said, nil, false, false)
    Net.broadcast(Told.Said, payloadOf(said, false, false))
end

-- A line for some staff: every staff member here but those left out.
-- A silent action's line says so.
local function toStaff(said: Said, leftOut: { ServerPlayer? })
    local isSilent = Silence.isOn()
    local text = textOf(said)
    Log.info(if isSilent then `{text} (silent)` else text)
    local skipped: { [string]: boolean } = {}
    for _, player in leftOut do
        if player then
            skipped[player.matchId] = true
        end
    end
    if type(said) ~= "string" then
        publish(said, nil, isSilent, true)
    end
    local line = if isSilent then `{text} (silent)` else text
    for _, player in Players.all() do
        if not isStaff(player) or skipped[player.matchId] then
            continue
        elseif type(said) == "string" then
            Messages.post("chat:tell", { matchId = player.matchId, text = line })
        else
            Net.sendTo(Told.Said, player, payloadOf(said, isSilent, false))
        end
    end
end

local function announce(said: Told.Told)
    local isSilent = Silence.isOn()
    Log.info(if isSilent then `{Told.text(said)} (silent)` else Told.text(said))
    local payload = payloadOf(said, isSilent, false)
    local toEveryone = Ranks.announcesActions() and not isSilent
    publish(said, nil, isSilent, not toEveryone)
    if toEveryone then
        Net.broadcast(Told.Said, payload)
        return
    end
    for _, player in Players.all() do
        if isStaff(player) then
            Net.sendTo(Told.Said, player, payload)
        end
    end
end

-- Admins only, for things players don't need to hear about, like
-- an admin teleporting to someone.
local function tellStaff(said: Said)
    toStaff(said, {})
end

-- The same, leaving some admins out: the one who did it, and
-- someone being watched who happens to be a moderator.
local function tellOtherStaff(said: Said, leftOut: { ServerPlayer? })
    toStaff(said, leftOut)
end

-- A time from os.time() (how bans keep times) as "2026-11-18 06:37 UTC".
local function readableTime(time: number): string
    return `{os.date("!%Y-%m-%d %H:%M", time)} UTC`
end

-- Who a ban is on: the name it was made with, or for a ban made by
-- account or address alone, that.
local function bannedName(entry: Ban): string
    return entry.name or entry.accountId or entry.address or "someone"
end

-- Asked through Permissions, so the menu shows what the mod
-- that decides permissions allows, whichever mod that is.
local function powersOf(player: ServerPlayer): { string }
    local powers: { string } = {}
    for _, power in Shared.POWERS do
        if Ranks.has(player, power) then
            table.insert(powers, power)
        end
    end
    return powers
end

local function showRank(player: ServerPlayer)
    PermissionAnswers.refresh(player)
    HeldRoles.applyFile(player)
    local rank = Ranks.rankOf(player)
    local powers = powersOf(player)
    local name = if rank then rank.name else ""
    local title = if rank then rank.title else ""
    player:setValue("admin:rank", if rank then name else nil)
    local stored: { JsonValue } = {}
    for _, power in powers do
        table.insert(stored, power)
    end
    player:setValue("admin:powers", stored)
    player:setValue("admin:title", if title ~= "" then title else nil, EVERYONE)
    DutyState.show(player, rank ~= nil, Ranks.accountability().dutyRequired)
    Net.sendTo(Shared.YouAre, player, { rank = name, title = title, powers = powers })
end

return table.freeze({
    tell = tell,
    tellLine = tellLine,
    say = say,
    textOf = textOf,
    announce = announce,
    tellStaff = tellStaff,
    tellOtherStaff = tellOtherStaff,
    showRank = showRank,
    isStaff = isStaff,
    readableTime = readableTime,
    bannedName = bannedName,
})
