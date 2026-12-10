--!strict

-- ============================================================
-- Traitor bots: talking and listening
-- ============================================================
-- Bots talk in the same chat as everyone, through Base's chat
-- ("chat:speak"), so their lines go through the same checks, rooms,
-- and team chat as a person's: the living never hear the dead, and a
-- traitor bot's team lines reach only the traitors. Lines are short
-- and plain ("Bea killed Cy!").
--
-- Bots read the chat the way a person skims it: every line that
-- reaches them ("chat:said" lists who it reached), from people and
-- bots alike, is turned into a claim, like "Bea killed Cy" or "Dee is
-- clear". What a claim is worth depends on who said it, and that's
-- for the rest of the bot to weigh (bot_evidence.luau).
-- ============================================================

local BotMind = require("./bot_mind")

type Mind = BotMind.Mind

-- kind is "killed", "traitor", "watch", "clear", "denial", "on", or
-- "help". subject is who it's about; victim, for "killed", who died.
export type Claim = {
    kind: string,
    subject: string?,
    victim: string?,
    isTeamLine: boolean,
}

-- The least time between two lines from one bot, and before it says
-- the same line again. A line takes as long to type as a person
-- would need: a moment to start, and a little for each letter. A bot
-- killed while it types never sends its line: a dead person's last
-- words would land in the dead's chat, out of place.
-- "traitor:bot_typing" { player, text } is posted when a bot starts
-- typing a line, for a mod that shows it's typing.
local GAP_SECONDS = 1.2
local REPEAT_SECONDS = 40
local TYPING_START_SECONDS = 0.8
local TYPING_SECONDS_PER_LETTER = 0.06
-- A claim read in chat this recently isn't said again.
local ALREADY_SAID_SECONDS = 15

-- Words that make a line one kind of claim, checked in this order.
local KINDS: { { kind: string, words: { string } } } = {
    { kind = "denial", words = { "wasn't me", "not me", "wasnt me", "i didn't", "i didnt" } },
    { kind = "clear", words = { "clear", "innocent", "with me", "trust", "is good", "not a traitor" } },
    { kind = "killed", words = { "killed", "shot", "murdered", "shooting", "attacked", "it was" } },
    { kind = "traitor", words = { "traitor", "traitors", "kos", "kill" } },
    { kind = "on", words = { "i'm on", "im on", "going for", "taking" } },
    { kind = "help", words = { "help" } },
    { kind = "watch", words = { "watch", "sus", "body", "careful", "lying" } },
}

local BotChat = {}

-- Counts the round's phases, so a line still being typed when the
-- round moves on is dropped: last round's "Bea is a traitor!" means
-- nothing in the next, where Bea may be the inspector.
local phaseCount = 0
Messages.listen("traitor:phase", function()
    phaseCount += 1
end)

-- Starts typing a line, unless the bot spoke a moment ago or said
-- this same line lately. Gives back whether it started. A line that
-- can stop being true while it's typed ("Bea was with me", and Bea
-- dies) passes isStillTrue, asked again before it's sent.
function BotChat.say(mind: Mind, text: string, toTeam: boolean?, isStillTrue: (() -> boolean)?): boolean
    local now = Timers.now()
    local last = mind.said[text]
    local bot = Players.get(mind.matchId)
    local isBusy = now - mind.saidAt < GAP_SECONDS or (last and now - last < REPEAT_SECONDS)
    if isBusy or not bot or not bot.isAlive then
        return false
    end
    local typing = TYPING_START_SECONDS + TYPING_SECONDS_PER_LETTER * #text
    mind.saidAt = now + typing
    mind.said[text] = now
    local line = { player = mind.matchId, text = text, toTeam = toTeam == true }
    Messages.post("traitor:bot_typing", { player = mind.matchId, text = text })
    local typedIn = phaseCount
    local startedAt = now
    Timers.after(typing, function()
        local speaker = Players.get(mind.matchId)
        local isAlive = speaker ~= nil and speaker.isAlive
        local isTrue = isAlive and (isStillTrue == nil or isStillTrue())
        if phaseCount == typedIn and isTrue and not BotChat.wasSaidSince(mind, text, startedAt) then
            Messages.post("chat:speak", line)
        end
    end)
    return true
end

-- Whether the bot already said this line in the last little while.
function BotChat.hasSaid(mind: Mind, text: string): boolean
    local last = mind.said[text]
    return last ~= nil and Timers.now() - last < REPEAT_SECONDS
end

-- ============================================================
-- Reading lines
-- ============================================================

type Named = { matchId: string, at: number }

local function isLetter(text: string, index: number): boolean
    local character = string.sub(text, index, index)
    return character ~= "" and string.match(character, "[%w]") ~= nil
end

-- Where a word or a name stands alone in a line: "bot 1" isn't in
-- "bot 12", and "shot" isn't in "shotgun".
local function findWord(text: string, name: string): number?
    local from = 1
    while true do
        local first, last = string.find(text, name, from, true)
        if not first or not last then
            return nil
        end
        if not isLetter(text, first - 1) and not isLetter(text, last + 1) then
            return first
        end
        from = first + 1
    end
end

-- Everyone named in a line, in the order they're named.
local function namedIn(text: string): { Named }
    local named: { Named } = {}
    for _, player in Players.all() do
        local at = findWord(text, string.lower(player.name))
        if at then
            table.insert(named, { matchId = player.matchId, at = at })
        end
    end
    table.sort(named, function(first: Named, second: Named): boolean
        return first.at < second.at
    end)
    return named
end

local function kindOf(text: string): string?
    for _, entry in KINDS do
        for _, word in entry.words do
            if findWord(text, word) then
                return entry.kind
            end
        end
    end
    return nil
end

-- What a line claims, or nil when it claims nothing a bot can use.
local function claimIn(text: string, speaker: string, isTeamLine: boolean): Claim?
    local lowered = string.lower(text)
    local kind = kindOf(lowered)
    if not kind then
        return nil
    end
    local named: { Named } = {}
    for _, entry in namedIn(lowered) do
        if entry.matchId ~= speaker or kind == "denial" then
            table.insert(named, entry)
        end
    end
    local subject = if named[1] then named[1].matchId else nil
    local victim = if named[2] then named[2].matchId else nil
    if subject == nil and kind ~= "denial" and kind ~= "help" then
        return nil
    end
    return { kind = kind, subject = if kind == "denial" then speaker else subject, victim = victim, isTeamLine = isTeamLine }
end

local hearers: { (mind: Mind, speaker: string, claim: Claim) -> () } = {}

-- Calls hearer for each claim a bot reads.
function BotChat.onClaim(hearer: (mind: Mind, speaker: string, claim: Claim) -> ())
    table.insert(hearers, hearer)
end

local function keyOf(claim: Claim): string
    return `{claim.kind}:{claim.subject or ""}`
end

local function tell(heardBy: { string }, speaker: string, claim: Claim)
    for _, matchId in heardBy do
        local mind = if matchId ~= speaker then BotMind.get(matchId) else nil
        if not mind then
            continue
        end
        mind.heardClaims[keyOf(claim)] = Timers.now()
        for _, hearer in hearers do
            hearer(mind, speaker, claim)
        end
    end
end

-- Whether someone else said what this line would while the bot was
-- still typing it: then it doesn't send it.
function BotChat.wasSaidSince(mind: Mind, text: string, since: number): boolean
    local claim = claimIn(text, mind.matchId, false)
    if not claim or claim.kind == "denial" then
        return false
    end
    local heardAt = mind.heardClaims[keyOf(claim)]
    return heardAt ~= nil and heardAt >= since
end

-- Whether someone else just said what this line would: a person
-- doesn't repeat a callout everyone has read. Denials always count,
-- since only the accused can say theirs.
function BotChat.wasJustSaid(mind: Mind, text: string): boolean
    local claim = claimIn(text, mind.matchId, false)
    if not claim or claim.kind == "denial" then
        return false
    end
    local heardAt = mind.heardClaims[keyOf(claim)]
    return heardAt ~= nil and Timers.now() - heardAt < ALREADY_SAID_SECONDS
end

Messages.listen("chat:said", function(data: any)
    if type(data) ~= "table" or type(data.text) ~= "string" or type(data.heardBy) ~= "table" then
        return
    end
    local claim = claimIn(data.text, data.player, data.team ~= nil and data.team ~= "")
    if claim then
        tell(data.heardBy, data.player, claim)
    end
end)

return BotChat
