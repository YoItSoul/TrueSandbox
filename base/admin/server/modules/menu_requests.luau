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
--
-- Every answer looks through the players, the bans, and the ranks,
-- so it costs more the bigger the server. A player's game could ask
-- 30 times a second, so each admin is answered at most once every
-- ANSWER_SECONDS: asks in between are folded into one answer, sent
-- when the wait is over, so the menu still ends up showing what's
-- true now. Lists come a page at a time (menu_lists.luau).
-- ============================================================

local Actions = require("./actions")
local AdminLog = require("./admin_log")
local MenuLists = require("./menu_lists")
local Moving = require("./moving")
local RankEditor = require("./rank_editor")
local Ranks = require("./ranks")
local Reports = require("./reports")
local RoleActions = require("./role_actions")
local ServerActions = require("./server_actions")
local FreedomChoices = require("./freedom_choices")
local Shared = require("../../shared/admin")
local Duty = require("./duty")
local Spectating = require("./spectating")
local StaffPowers = require("./staff_powers")
local Telling = require("./telling")
local Warnings = require("./warnings")

local LOG_LINES = 50
local LONGEST_TEXT = 400
local ANSWER_SECONDS = 0.5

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
    slay = StaffPowers.slay,
    noclip = function(actor: ServerPlayer?, target: ServerPlayer): string
        return StaffPowers.switch(actor, target, "noclip")
    end,
    god = function(actor: ServerPlayer?, target: ServerPlayer): string
        return StaffPowers.switch(actor, target, "god")
    end,
} :: { [string]: OnePlayer })

-- ============================================================
-- 1. What the menu is shown
-- ============================================================

local views: { [string]: MenuLists.Views } = {}

local function viewsOf(asker: ServerPlayer): MenuLists.Views
    local kept = views[asker.matchId] or MenuLists.newViews()
    views[asker.matchId] = kept
    return kept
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
    local freedoms = FreedomChoices.facts()
    Net.sendTo(Shared.ServerFacts, asker, {
        gameModes = facts.gameModes,
        gameModeNames = facts.gameModeNames,
        mapsOf = facts.mapsOf,
        mapIds = facts.mapIds,
        mapNames = facts.mapNames,
        ranks = givable,
        log = log,
        problems = problems,
        freedomNames = freedoms.names,
        freedomTitles = freedoms.titles,
        freedomWho = freedoms.who,
        freedomLocked = freedoms.locked,
    })
end

local function sendEverything(asker: ServerPlayer)
    if not Telling.isStaff(asker) then
        return
    end
    local seen = viewsOf(asker)
    MenuLists.sendPlayers(asker, seen.players)
    MenuLists.sendPicked(asker, seen.picked)
    MenuLists.sendRanks(asker, seen.ranks)
    RankEditor.send(asker)
    RoleActions.send(asker, seen.picked)
    Reports.sendList(asker)
    if Ranks.has(asker, "ban") or Ranks.has(asker, "unban") then
        MenuLists.sendBans(asker, seen.bans)
    end
    sendServer(asker)
end

-- Answers now, or once this admin's wait is over.
local answering = Timers.cooldown(ANSWER_SECONDS)
local owed: { [string]: boolean } = {}

local function answer(asker: ServerPlayer)
    if not Telling.isStaff(asker) then
        return
    elseif answering:take(asker) then
        sendEverything(asker)
        return
    elseif owed[asker.matchId] then
        return
    end
    local matchId = asker.matchId
    owed[matchId] = true
    Timers.after(answering:secondsLeft(asker), function()
        owed[matchId] = nil
        local player = Players.get(matchId)
        if player then
            answer(player)
        end
    end)
end

-- Remembers what the menu is looking at: the page's search and
-- first row, and who's picked.
local function noteView(asker: ServerPlayer, asked: { page: string, search: string, from: number, picked: string })
    local seen = viewsOf(asker)
    seen.picked = string.sub(asked.picked, 1, LONGEST_TEXT)
    local view = if asked.page == "Players" then seen.players
        elseif asked.page == "Bans" then seen.bans
        elseif asked.page == "Ranks" then seen.ranks
        else nil
    if view then
        MenuLists.look(view, asked.search, asked.from)
    end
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
    elseif action == "give_role" then
        return RoleActions.give(asker, target, text, lengthFrom(asked.seconds))
    elseif action == "take_role" then
        return RoleActions.take(asker, target, text)
    end
    local run = SIMPLE[action]
    return if run then run(asker, target) else `The admin menu doesn't know "{action}".`
end

local function listen()
    Net.listen(Shared.Ask, function(asker, asked)
        if Telling.isStaff(asker) then
            noteView(asker, asked)
            answer(asker)
        end
    end)
    Net.listen(Shared.Act, function(asker, asked)
        local target = Players.get(asked.matchId)
        if not target then
            Telling.tell(asker, "They've left.")
        elseif Telling.isStaff(asker) then
            Telling.tell(asker, actOn(asker, target, asked))
        end
        answer(asker)
    end)
    Net.listen(Shared.SetRank, function(asker, asked)
        if Telling.isStaff(asker) then
            local rank = string.sub(asked.rank, 1, LONGEST_TEXT)
            Telling.tell(asker, ServerActions.setRankOf(asker, asked.accountId, rank, asked.confirmed))
            answer(asker)
        end
    end)
    Net.listen(Shared.EditRank, function(asker, asked)
        if Telling.isStaff(asker) then
            Telling.tell(asker, RankEditor.fromMenu(asker, asked))
            answer(asker)
        end
    end)
    -- Looking for the ban takes a look through all of them, so only
    -- someone who may lift bans gets that far.
    Net.listen(Shared.Unban, function(asker, asked)
        if not Ranks.has(asker, "unban") then
            Telling.tell(asker, "Your rank doesn't have the unban power.")
            return
        end
        local entry = MenuLists.banWithKey(asked.key)
        Telling.tell(asker, if entry then Actions.unban(asker, entry) else "That ban is gone already.")
        answer(asker)
    end)
    Net.listen(Shared.ServerAct, function(asker, asked)
        if asked.action == "map" then
            Telling.tell(asker, ServerActions.changeMap(asker, asked.gameMode, asked.map))
        elseif asked.action == "restart" then
            Telling.tell(asker, ServerActions.restart(asker))
        elseif asked.action == "say" then
            Telling.tell(asker, ServerActions.say(asker, asked.text))
        elseif asked.action == "duty" then
            Telling.tell(asker, Duty.setDuty(asker, nil))
        end
    end)
    Net.listen(Shared.SetFreedom, function(asker, asked)
        Telling.tell(asker, FreedomChoices.choose(asker, asked.name, asked.who))
        answer(asker)
    end)
    Events.PlayerLeft:connect(function(player)
        views[player.matchId] = nil
    end)
end

return table.freeze({ listen = listen })
