--!strict

-- ============================================================
-- Admin: answering the admin menu
-- ============================================================
-- The menu (client/admin.luau) can only ask. Every request names
-- the player by matchId, and the server looks them up itself, then
-- the same actions as the typed commands check the asker's rank.
-- A request from someone without the power does nothing but get
-- them a "your rank can't" answer.
--
-- What the menu is shown depends on the asker's powers too: ids
-- and bans only reach admins, and the log only those with see_log.
-- ============================================================

local Actions = require("./actions")
local AdminLog = require("./admin_log")
local Moving = require("./moving")
local RankEditor = require("./rank_editor")
local Ranks = require("./ranks")
local Reports = require("./reports")
local ServerActions = require("./server_actions")
local Shared = require("../../shared/admin")
local Spectating = require("./spectating")
local Telling = require("./telling")
local Warnings = require("./warnings")

local LOG_LINES = 50
local LONGEST_TEXT = 400
local ADDRESS_KEY = "address:"

type Asked = { action: string, matchId: string, text: string, note: string, seconds: number }
type OnePlayer = (actor: ServerPlayer?, target: ServerPlayer) -> string

local function bringOne(actor: ServerPlayer?, target: ServerPlayer): string
    return Moving.bring(actor, { target })
end

-- Actions that need nothing but who.
local SIMPLE: { [string]: OnePlayer } = table.freeze({
    unmute = Actions.unmute,
    bring = bringOne,
    ["goto"] = Moving.goTo,
    ["return"] = Moving.sendBack,
    freeze = Moving.freeze,
    unfreeze = Moving.unfreeze,
    cleanup = Moving.cleanup,
    spectate = Spectating.watch,
} :: { [string]: OnePlayer })

-- Which ban a key from the menu means. Bans by address are named
-- by their place in the list instead, so no address ever reaches a
-- player's game.
local function keyOf(entry: Ban, index: number): string
    return entry.accountId or `{ADDRESS_KEY}{index}`
end

local function banWithKey(key: string): Ban?
    for index, entry in Bans.all() do
        if keyOf(entry, index) == key then
            return entry
        end
    end
    return nil
end

-- ============================================================
-- 1. What the menu is shown
-- ============================================================

local function stateOf(player: ServerPlayer): string
    local mutedChat, mutedVoice = Actions.isMuted(player)
    local parts = {}
    if mutedChat then
        table.insert(parts, "chat muted")
    end
    if mutedVoice then
        table.insert(parts, "voice muted")
    end
    if Moving.isFrozen(player) then
        table.insert(parts, "frozen")
    end
    return table.concat(parts, ", ")
end

local function sendPlayers(asker: ServerPlayer)
    local lists = {
        matchIds = {},
        names = {},
        titles = {},
        accountIds = {},
        states = {},
        canAct = {},
        warnings = {},
    }
    for _, player in Players.all() do
        local rank = Ranks.rankOf(player)
        table.insert(lists.matchIds, player.matchId)
        table.insert(lists.names, player.name)
        table.insert(lists.titles, if rank then rank.title else "")
        table.insert(lists.accountIds, player.accountId or "")
        table.insert(lists.states, stateOf(player))
        table.insert(lists.canAct, player == asker or Ranks.outranks(asker, player))
        local account = player.accountId
        table.insert(lists.warnings, if account then table.concat(Warnings.linesOf(account), "\n") else "")
    end
    Net.sendTo(Shared.PlayerList, asker, lists)
end

local function sendBans(asker: ServerPlayer)
    local lists = { keys = {}, names = {}, reasons = {}, ends = {}, bannedBy = {}, notes = {}, appeals = {} }
    for index, entry in Bans.all() do
        table.insert(lists.keys, keyOf(entry, index))
        table.insert(lists.names, Telling.bannedName(entry))
        table.insert(lists.reasons, entry.reason)
        table.insert(lists.ends, if entry.expires then Telling.readableTime(entry.expires) else "never")
        table.insert(lists.bannedBy, entry.by or "")
        table.insert(lists.notes, entry.note or "")
        local appealed = if entry.appealed then Telling.readableTime(entry.appealed) else ""
        table.insert(lists.appeals, if entry.appeal then `{appealed}: {entry.appeal}` else "")
    end
    Net.sendTo(Shared.BanList, asker, lists)
end

local function sendServer(asker: ServerPlayer)
    local facts = { gameModes = {}, gameModeNames = {}, mapsOf = {}, mapIds = {}, mapNames = {} }
    for _, gameMode in Session.gameModes() do
        table.insert(facts.gameModes, gameMode.id)
        table.insert(facts.gameModeNames, gameMode.name)
        table.insert(facts.mapsOf, table.concat(gameMode.maps, ","))
    end
    for _, map in Session.maps() do
        table.insert(facts.mapIds, map.id)
        table.insert(facts.mapNames, map.name)
    end
    local givable: { string } = {}
    for _, rank in Ranks.sorted() do
        if Ranks.has(asker, "ranks") and (asker.isHost or rank.level < Ranks.levelOf(asker)) then
            table.insert(givable, rank.name)
        end
    end
    local log: { string } = if Ranks.has(asker, "see_log") then AdminLog.recent(LOG_LINES) else {}
    local problems: { string } = if Ranks.has(asker, "ranks") then Ranks.problems() else {}
    Net.sendTo(Shared.ServerFacts, asker, {
        gameModes = facts.gameModes,
        gameModeNames = facts.gameModeNames,
        mapsOf = facts.mapsOf,
        mapIds = facts.mapIds,
        mapNames = facts.mapNames,
        ranks = givable,
        log = log,
        problems = problems,
    })
end

-- Everyone with a rank, here or not, for the Ranks page.
local function sendRanks(asker: ServerPlayer)
    local namesHere: { [string]: string } = {}
    for _, player in Players.all() do
        if player.accountId then
            namesHere[player.accountId] = player.name
        end
    end
    local lists = { accountIds = {}, names = {}, titles = {}, sources = {}, canChange = {}, isHere = {} }
    local mayChange = Ranks.has(asker, "ranks")
    for _, ranked in Ranks.everyoneRanked(namesHere) do
        local isBelow = asker.isHost or ranked.rank.level < Ranks.levelOf(asker)
        table.insert(lists.accountIds, ranked.accountId)
        table.insert(lists.names, ranked.name)
        table.insert(lists.titles, ranked.rank.title)
        table.insert(lists.sources, if ranked.isInFile then "admin.toml" else `given by {ranked.by}`)
        table.insert(lists.canChange, mayChange and not ranked.isInFile and isBelow)
        table.insert(lists.isHere, namesHere[ranked.accountId] ~= nil)
    end
    Net.sendTo(Shared.RankList, asker, lists)
end

local function sendEverything(asker: ServerPlayer)
    if not Telling.isStaff(asker) then
        return
    end
    sendPlayers(asker)
    sendRanks(asker)
    RankEditor.send(asker)
    Reports.sendList(asker)
    if Ranks.has(asker, "ban") or Ranks.has(asker, "unban") then
        sendBans(asker)
    end
    sendServer(asker)
end

-- ============================================================
-- 2. Doing what the menu asked
-- ============================================================

local function lengthFrom(seconds: number): number?
    return if seconds > 0 then seconds else nil
end

local function actOn(asker: ServerPlayer, target: ServerPlayer, asked: Asked): string
    local action = asked.action
    local text = string.sub(asked.text, 1, LONGEST_TEXT)
    if action == "kick" then
        return Actions.kick(asker, target, text)
    elseif action == "ban" then
        if not table.find(Shared.BAN_REASONS, text) then
            return "Pick a reason from the list."
        end
        local note = string.sub(asked.note, 1, LONGEST_TEXT)
        return Actions.ban(asker, target, lengthFrom(asked.seconds), text, note)
    elseif action == "mute_chat" or action == "mute_voice" then
        local kind: Actions.MuteKind = if action == "mute_chat" then "chat" else "voice"
        return Actions.mute(asker, target, kind, lengthFrom(asked.seconds))
    elseif action == "rank" then
        return ServerActions.setRank(asker, target, text, false)
    elseif action == "warn" then
        return Warnings.warn(asker, target, text)
    end
    local run = SIMPLE[action]
    return if run then run(asker, target) else `The admin menu doesn't know "{action}".`
end

local function listen()
    Net.listen(Shared.Ask, function(asker)
        sendEverything(asker)
    end)
    Net.listen(Shared.Act, function(asker, asked)
        local target = Players.get(asked.matchId)
        if not target then
            Telling.tell(asker, "They've left.")
        elseif Telling.isStaff(asker) then
            Telling.tell(asker, actOn(asker, target, asked))
        end
        sendEverything(asker)
    end)
    Net.listen(Shared.SetRank, function(asker, asked)
        if Telling.isStaff(asker) then
            local rank = string.sub(asked.rank, 1, LONGEST_TEXT)
            Telling.tell(asker, ServerActions.setRankOf(asker, asked.accountId, rank, asked.confirmed))
            sendEverything(asker)
        end
    end)
    Net.listen(Shared.EditRank, function(asker, asked)
        if Telling.isStaff(asker) then
            Telling.tell(asker, RankEditor.fromMenu(asker, asked))
            sendEverything(asker)
        end
    end)
    Net.listen(Shared.Unban, function(asker, asked)
        local entry = banWithKey(asked.key)
        local answer = if entry then Actions.unban(asker, entry) else "That ban is gone already."
        Telling.tell(asker, answer)
        sendEverything(asker)
    end)
    Net.listen(Shared.ServerAct, function(asker, asked)
        if asked.action == "map" then
            Telling.tell(asker, ServerActions.changeMap(asker, asked.gameMode, asked.map))
        elseif asked.action == "restart" then
            Telling.tell(asker, ServerActions.restart(asker))
        elseif asked.action == "say" then
            Telling.tell(asker, ServerActions.say(asker, asked.text))
        end
    end)
end

return table.freeze({ listen = listen })
