--!strict

-- ============================================================
-- Admin: what a vote does when it passes
-- ============================================================
-- A vote kick removes them and keeps them out by account for
-- kick_ban_minutes (by account only: an address can be a whole
-- house or school). A map vote plays the map next, like the map
-- command.
-- ============================================================

local Ranks = require("./ranks")
local Told = require("../../shared/told")

export type Vote = {
    kind: string,
    question: Told.Told,
    starter: string,
    target: ServerPlayer?,
    targetMatchId: string,
    targetName: string,
    targetAccount: string?,
    targetKey: string,
    reason: string,
    gameMode: string,
    map: string,
    choices: { [string]: string },
    voterNames: { [string]: string },
    endsAt: number,
}

local function kickOut(vote: Vote, tallyText: string)
    local minutes = Ranks.voteRules().kickBanMinutes
    local account = vote.targetAccount
    local isKeptOut = account ~= nil and minutes > 0
    if account and isKeptOut then
        Bans.add({
            accountId = account,
            name = vote.targetName,
            reason = vote.reason,
            duration = minutes * 60,
            by = "Vote kick",
            note = `Started by {vote.starter}. {tallyText}`,
        })
    end
    local target = vote.target
    if target and target:isValid() then
        local back = if isKeptOut then ` You can come back in {minutes} minutes.` else ""
        target:kick(`players voted you out for {string.lower(vote.reason)}.{back}`)
    end
end

-- tallyText goes in the ban's note; tally is the same for players.
local function carryOut(vote: Vote, tallyText: string, tally: Told.Told): Told.Told
    if vote.kind == "kick" then
        kickOut(vote, tallyText)
        return Told.make("The vote passed ({tally}), so {name} is kicked.", { tally = tally, name = vote.targetName })
    end
    local isChanging, failure = pcall(Session.next, { gameMode = vote.gameMode, map = vote.map })
    if not isChanging then
        return Told.make("The vote passed, but the map can't change: {problem}", { problem = tostring(failure) })
    end
    return Told.make("The vote passed ({tally}), so the map is changing.", { tally = tally })
end

return table.freeze({ carryOut = carryOut })
