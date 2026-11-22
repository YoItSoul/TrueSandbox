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

export type Vote = {
    kind: string,
    question: string,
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
        target:kick(`Players voted you out for {string.lower(vote.reason)}.{back}`)
    end
end

local function carryOut(vote: Vote, tallyText: string): string
    if vote.kind == "kick" then
        kickOut(vote, tallyText)
        return `The vote passed ({tallyText}), so {vote.targetName} is kicked.`
    end
    local isChanging, failure = pcall(Session.next, { gameMode = vote.gameMode, map = vote.map })
    if not isChanging then
        return `The vote passed, but the map can't change: {failure}`
    end
    return `The vote passed ({tallyText}), so the map is changing.`
end

return table.freeze({ carryOut = carryOut })
