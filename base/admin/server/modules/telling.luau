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

local EVERYONE: ValueOptions = { visibleTo = "everyone" }

local function tell(player: ServerPlayer?, text: string)
    if player then
        Messages.post("chat:tell", { matchId = player.matchId, text = text })
        Net.sendTo(Shared.Result, player, { text = text })
    else
        Log.info(text)
    end
end

local function isStaff(player: ServerPlayer): boolean
    return Ranks.rankOf(player) ~= nil
end

local function announce(said: string)
    local isSilent = Silence.isOn()
    local text = if isSilent then `{said} (silent)` else said
    Log.info(text)
    if Ranks.announcesActions() and not isSilent then
        Messages.post("chat:say", { text = text })
        return
    end
    for _, player in Players.all() do
        if isStaff(player) then
            Messages.post("chat:tell", { matchId = player.matchId, text = text })
        end
    end
end

-- Admins only, for things players don't need to hear about, like
-- an admin teleporting to someone.
local function tellStaff(said: string)
    local text = if Silence.isOn() then `{said} (silent)` else said
    Log.info(text)
    for _, player in Players.all() do
        if isStaff(player) then
            Messages.post("chat:tell", { matchId = player.matchId, text = text })
        end
    end
end

-- The same, leaving some admins out: the one who did it, and
-- someone being watched who happens to be a moderator.
local function tellOtherStaff(said: string, leftOut: { ServerPlayer? })
    local text = if Silence.isOn() then `{said} (silent)` else said
    Log.info(text)
    local skipped: { [string]: boolean } = {}
    for _, player in leftOut do
        if player then
            skipped[player.matchId] = true
        end
    end
    for _, player in Players.all() do
        if isStaff(player) and not skipped[player.matchId] then
            Messages.post("chat:tell", { matchId = player.matchId, text = text })
        end
    end
end

-- "2026-11-18T06:37:02" (how bans keep times) as "2026-11-18 06:37 UTC".
local function readableTime(utcTime: string): string
    local day, time = string.match(utcTime, "^(%d+%-%d+%-%d+)T(%d+:%d+)")
    return if day and time then `{day} {time} UTC` else utcTime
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
    announce = announce,
    tellStaff = tellStaff,
    tellOtherStaff = tellOtherStaff,
    showRank = showRank,
    isStaff = isStaff,
    readableTime = readableTime,
    bannedName = bannedName,
})
