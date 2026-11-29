--!strict

-- ============================================================
-- Admin: answering the public admin log's page
-- ============================================================
-- Any player can ask for a page of the log (modules/public_log.luau
-- decides what they may read), and is answered at most twice a
-- second: the newest ask in between is answered when the wait is
-- over. Closing the page stops the lines that arrive as they happen.
--
-- Every page starts with what this server has turned off in
-- [accountability] (accountability_file.luau), in words for players.
-- ============================================================

local AccountabilityFile = require("./accountability_file")
local PublicLog = require("./public_log")
local Ranks = require("./ranks")
local Shared = require("../../shared/accountability")

local ANSWER_SECONDS = 0.5

local answering = Timers.cooldown(ANSWER_SECONDS)
local owed: { [string]: { from: number, staff: string } } = {}

-- The titles of the ranks that may act silently.
local function silentTitles(): { string }
    local titles: { string } = {}
    for _, rank in Ranks.sorted() do
        if rank.powers.silent then
            table.insert(titles, rank.title)
        end
    end
    return titles
end

local function rulesOff(): { string }
    return AccountabilityFile.rulesOff(Ranks.accountability(), silentTitles())
end

local function answer(asker: ServerPlayer, asked: { from: number, staff: string })
    if answering:take(asker) then
        PublicLog.sendPage(asker, asked.from, asked.staff, rulesOff())
        return
    end
    local matchId = asker.matchId
    local isWaiting = owed[matchId] ~= nil
    owed[matchId] = { from = asked.from, staff = asked.staff }
    if isWaiting then
        return
    end
    Timers.after(answering:secondsLeft(asker), function()
        local newest = owed[matchId]
        owed[matchId] = nil
        local player = Players.get(matchId)
        if player and newest then
            answer(player, newest)
        end
    end)
end

local function listen()
    Net.listen(Shared.Ask, answer)
    Net.listen(Shared.Closed, function(asker)
        PublicLog.stopSending(asker)
    end)
    Events.PlayerLeft:connect(PublicLog.stopSending)
end

return table.freeze({ listen = listen, rulesOff = rulesOff })
