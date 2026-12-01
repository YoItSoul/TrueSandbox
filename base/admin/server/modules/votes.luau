--!strict

-- ============================================================
-- Admin: votes
-- ============================================================
--   votekick <player> <reason>   kick them, if enough agree
--   votemap <map> [game mode]    play that next, if enough agree
--   vote yes / vote no           (or the vote card's keys)
--   vote cancel                  for admins with the kick power
--
-- One vote runs at a time, for vote_seconds. It passes the moment
-- enough say yes, and fails once it can't get there or time runs
-- out. Whoever starts it has voted yes. Who may start one, who may
-- vote, and how many it takes are in modules/vote_rules.luau.
--
-- A vote kick keeps them out by account for kick_ban_minutes, even
-- if they left during the vote. Everything goes in the admin log,
-- with who voted which way, so admins can check a vote was fair.
--
-- On a big server a vote is a lot of sending: every vote changes the
-- card on every screen. So the card is sent at most every
-- CARD_SECONDS while a vote runs (the totals catch up then), and
-- right away when it starts and ends. A player can change their
-- vote once VOTE_SECONDS have gone by since they last voted, so
-- flipping between yes and no can't make the server count again and
-- again.
-- ============================================================

local AdminLog = require("./admin_log")
local Ranks = require("./ranks")
local Shared = require("../../shared/votes")
local Telling = require("./telling")
local Told = require("../../shared/told")
local VoteOutcomes = require("./vote_outcomes")
local VoteRules = require("./vote_rules")

type Vote = VoteOutcomes.Vote

local SHOW_RESULT_SECONDS = 6
local CARD_SECONDS = 0.5
local VOTE_SECONDS = 1
local KICK_REASON_HELP = Told.make("Pick a reason: cheating, harassment, griefing, hate, or other.")

-- A vote's own time goes by the game's clock, Timers.now(), which the
-- timer that ends it keeps too, so the seconds left that everyone sees
-- match when it really ends. The waits between votes go by os.time
-- instead: they're about people's minutes, and outlast the match.
local running: Vote? = nil
local lastStarted: { [string]: number } = {}
local failedAgainst: { [string]: number } = {}

-- ============================================================
-- 1. Counting and telling everyone
-- ============================================================

-- Each player's wait before they can change their vote.
local voting = Timers.cooldown(VOTE_SECONDS)
local isCardWaiting = false

-- Players are known by matchId: two handles to one player are the
-- same player, but not the same table key.
local function matchIdsOf(list: { ServerPlayer }): { [string]: boolean }
    local set: { [string]: boolean } = {}
    for _, listed in list do
        set[listed.matchId] = true
    end
    return set
end

-- Whether this player may vote on it: here long enough, and not
-- the one it's about. The same as being among VoteRules.voters,
-- without going through everyone.
local function canVoteOn(vote: Vote, player: ServerPlayer): boolean
    return player.matchId ~= vote.targetMatchId and VoteRules.hasBeenHereLongEnough(player)
end

local function tally(vote: Vote): (number, number, { ServerPlayer })
    local voters = VoteRules.voters(vote.targetMatchId)
    local yes, no = 0, 0
    for _, player in voters do
        local choice = vote.choices[player.matchId]
        yes += if choice == "yes" then 1 else 0
        no += if choice == "no" then 1 else 0
    end
    return yes, no, voters
end

-- The card's question and result go as Tolds, which each player's
-- game translates. result is nil while the vote runs.
local function sendState(vote: Vote, result: Told.Told?)
    local yes, no, voters = tally(vote)
    local needed = VoteRules.needed(vote.kind, #voters)
    local canVote = matchIdsOf(voters)
    local question = Json.encode(vote.question :: any)
    local resultText = if result then Json.encode(result :: any) else ""
    for _, player in Players.all() do
        Net.sendTo(Shared.State, player, {
            question = question,
            yes = yes,
            no = no,
            needed = needed,
            voters = #voters,
            endsAt = if result then 0 else vote.endsAt,
            canVote = result == nil and canVote[player.matchId] == true,
            yourVote = vote.choices[player.matchId] or "",
            result = resultText,
        })
    end
end

local function clearCards()
    for _, player in Players.all() do
        Net.sendTo(Shared.State, player, {
            question = "",
            yes = 0,
            no = 0,
            needed = 0,
            voters = 0,
            endsAt = 0,
            canVote = false,
            yourVote = "",
            result = "",
        })
    end
end

-- Who voted which way, for the admin log only.
local function namesFor(vote: Vote, wanted: string): string
    local names = {}
    for matchId, choice in vote.choices do
        if choice == wanted then
            table.insert(names, vote.voterNames[matchId])
        end
    end
    table.sort(names)
    return if #names > 0 then table.concat(names, ", ") else "nobody"
end

local function finish(vote: Vote, hasPassed: boolean)
    if running ~= vote then
        return
    end
    running = nil
    local yes, no, voters = tally(vote)
    local tallyText = `{yes} yes, {no} no, of {#voters} who could vote`
    local tallyTold = Told.make("{yes} yes, {no} no, of {voters} who could vote", { yes = yes, no = no, voters = #voters })
    AdminLog.record(
        `Vote "{Told.text(vote.question)}" started by {vote.starter} {if hasPassed then "passed" else "failed"}: {tallyText}. Yes: {namesFor(vote, "yes")}. No: {namesFor(vote, "no")}`
    )
    local result = if hasPassed
        then VoteOutcomes.carryOut(vote, tallyText, tallyTold)
        else Told.make("The vote didn't pass ({tally}).", { tally = tallyTold })
    if not hasPassed and vote.targetKey ~= "" then
        failedAgainst[vote.targetKey] = os.time()
    end
    Telling.say(result)
    sendState(vote, result)
    Timers.after(SHOW_RESULT_SECONDS, function()
        if running == nil then
            clearCards()
        end
    end)
end

-- The card of a running vote, sent once CARD_SECONDS have gone by,
-- however many voted meanwhile.
local function sendStateSoon()
    if isCardWaiting then
        return
    end
    isCardWaiting = true
    Timers.after(CARD_SECONDS, function()
        isCardWaiting = false
        if running then
            sendState(running, nil)
        end
    end)
end

-- Passes as soon as there are enough yes votes; fails as soon as
-- there can't be. Gives back whether it's still running.
local function decideEarly(vote: Vote): boolean
    local yes, no, voters = tally(vote)
    local needed = VoteRules.needed(vote.kind, #voters)
    if yes >= needed then
        finish(vote, true)
    elseif #voters - no < needed then
        finish(vote, false)
    end
    return running == vote
end

-- ============================================================
-- 2. Starting one and voting
-- ============================================================

local function choose(vote: Vote, player: ServerPlayer, choice: string)
    vote.choices[player.matchId] = choice
    vote.voterNames[player.matchId] = `{player.name} ({VoteRules.keyOf(player)})`
end

local function begin(starter: ServerPlayer, vote: Vote): Told.Told
    local voters = VoteRules.voters(vote.targetMatchId)
    if #voters < VoteRules.needed(vote.kind, #voters) then
        return Told.make("Not enough players here can vote for it to pass.")
    end
    choose(vote, starter, "yes")
    vote.endsAt = Timers.now() + Ranks.voteRules().voteSeconds
    running = vote
    lastStarted[VoteRules.keyOf(starter)] = os.time()
    AdminLog.record(`{AdminLog.who(starter)} started a vote: {Told.text(vote.question)}`)
    Telling.say(Told.make("{name} started a vote: {question} F1 yes, F2 no.", { name = starter.name, question = vote.question }))
    Timers.after(Ranks.voteRules().voteSeconds, function()
        finish(vote, false)
    end)
    if decideEarly(vote) then
        sendState(vote, nil)
    end
    return Told.make("You started the vote and voted yes.")
end

local function newVote(kind: string, starter: ServerPlayer, question: Told.Told): Vote
    return {
        kind = kind,
        question = question,
        starter = starter.name,
        target = nil,
        targetMatchId = "",
        targetName = "",
        targetAccount = nil,
        targetKey = "",
        reason = "",
        gameMode = "",
        map = "",
        choices = {},
        voterNames = {},
        endsAt = 0,
    }
end

local function startKick(starter: ServerPlayer?, target: ServerPlayer, reason: string): Told.Told
    if not starter then
        return Told.make("Votes are for players. The server window can kick straight away.")
    end
    local problem = (if running then Told.make("A vote is already running.") else nil)
        or VoteRules.startProblem(starter, "kick", lastStarted[VoteRules.keyOf(starter)])
        or VoteRules.targetProblem(starter, target, failedAgainst[VoteRules.keyOf(target)])
        or (if table.find(Shared.KICK_REASONS, reason) then nil else KICK_REASON_HELP)
    if problem then
        return problem
    end
    local question = Told.make("Kick {name} for {reason}?", { name = target.name, reason = string.lower(reason) })
    local vote = newVote("kick", starter, question)
    vote.target = target
    vote.targetMatchId = target.matchId
    vote.targetName = target.name
    vote.targetAccount = target.accountId
    vote.targetKey = VoteRules.keyOf(target)
    vote.reason = reason
    return begin(starter, vote)
end

local function startMap(starter: ServerPlayer?, gameMode: string, map: string, mapName: string): Told.Told
    if not starter then
        return Told.make("Votes are for players. The server window can type map instead.")
    end
    local rules = Ranks.voteRules()
    local problem = (if running then Told.make("A vote is already running.") else nil)
        or VoteRules.startProblem(starter, "map", lastStarted[VoteRules.keyOf(starter)])
        or VoteRules.matchTooYoung(rules.mapAfterMinutes)
    if problem then
        return problem
    end
    local vote = newVote("map", starter, Told.make("Play {map} next?", { map = mapName }))
    vote.gameMode = gameMode
    vote.map = map
    return begin(starter, vote)
end

local function cast(player: ServerPlayer, choice: string): Told.Told
    local vote = running
    local voted = Told.make(if choice == "yes" then "You voted yes." else "You voted no.")
    if not vote then
        return Told.make("There's no vote running.")
    elseif choice ~= "yes" and choice ~= "no" then
        return Told.make("Type vote yes or vote no.")
    elseif not canVoteOn(vote, player) then
        return Told.make("You can't vote on this one.")
    elseif vote.choices[player.matchId] == choice then
        return voted
    end
    local isChange = vote.choices[player.matchId] ~= nil
    if not voting:take(player) and isChange then
        return Told.make("You just voted. Wait a moment to change it.")
    end
    choose(vote, player, choice)
    if decideEarly(vote) then
        sendStateSoon()
    end
    return voted
end

-- An admin can stop a vote (when only_without_admins is off and
-- they're on together).
local function cancel(actor: ServerPlayer?): Told.Told
    local vote = running
    if not vote then
        return Told.make("There's no vote running.")
    elseif not Ranks.has(actor, "kick") then
        return Told.make("Your rank can't cancel votes.")
    end
    running = nil
    local question = Told.text(vote.question)
    AdminLog.record(`{AdminLog.who(actor)} cancelled the vote "{question}"`)
    AdminLog.publish(actor, `cancelled the vote "{question}"`)
    local by: Told.Value = if actor then actor.name else Told.make("The server")
    local result = Told.make("{name} cancelled the vote.", { name = by })
    Telling.say(result)
    sendState(vote, result)
    Timers.after(SHOW_RESULT_SECONDS, clearCards)
    return Told.make("Cancelled.")
end

-- Someone joining mid-vote gets the card too, with the next one.
local function showRunning()
    if running then
        sendStateSoon()
    end
end


local function listen()
    Net.listen(Shared.Cast, function(player, sent)
        Telling.tell(player, cast(player, sent.choice))
    end)
    Net.listen(Shared.Start, function(player, sent)
        local target = Players.get(sent.matchId)
        if sent.kind ~= "kick" or not target then
            Telling.tell(player, Told.make("They've left."))
            return
        end
        Telling.tell(player, startKick(player, target, sent.reason))
    end)
end

return table.freeze({
    listen = listen,
    startKick = startKick,
    startMap = startMap,
    cast = cast,
    cancel = cancel,
    showRunning = showRunning,
})
