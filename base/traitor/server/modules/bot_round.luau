--!strict

-- ============================================================
-- Traitor bots: what the round lets a bot know
-- ============================================================
-- The phase and its clock, which everyone sees. A bot's own role,
-- which only it sees, and, for a traitor, who the other traitors are.
-- Who the inspector is, which everyone sees over their head. And the
-- role of each body once it's been searched, which everyone is told.
-- This is the only place the bots ask the server who is what, so
-- these few things are all they can ever learn from it.
-- ============================================================

local Shared = require("../../shared/traitor")
local Roles = require("./roles")

local BotRound = {}

BotRound.phase = Shared.WAITING
BotRound.startedAt = 0
BotRound.endsAt = 0

-- The roles of the bodies that have been searched, by matchId.
local foundRoles: { [string]: string } = {}

Messages.listen("traitor:phase", function(data: any)
    BotRound.phase = data.phase
    BotRound.startedAt = Timers.now()
    BotRound.endsAt = if data.seconds > 0 then BotRound.startedAt + data.seconds else 0
    if data.phase ~= Shared.PLAYING then
        foundRoles = {}
    end
end)

-- Haste moves the round's end as people die.
Messages.listen("traitor:round_ends", function(data: any)
    if type(data) == "table" and type(data.endsAt) == "number" then
        BotRound.endsAt = data.endsAt
    end
end)

Messages.listen("traitor:body_found", function(data: any)
    local role = Roles.of(data.matchId)
    if role then
        foundRoles[data.matchId] = role
    end
end)

function BotRound.isPlaying(): boolean
    return BotRound.phase == Shared.PLAYING
end

function BotRound.isWarmingUp(): boolean
    return BotRound.phase == Shared.WARM_UP
end

-- The bot's own role: only it knows.
function BotRound.ownRole(matchId: string): string?
    return Roles.of(matchId)
end

function BotRound.isTraitor(matchId: string): boolean
    return Roles.of(matchId) == Roles.TRAITOR
end

-- Whether other is a traitor the bot knows of: only a traitor knows
-- the other traitors.
function BotRound.isPartner(matchId: string, other: string): boolean
    return matchId ~= other and Roles.of(matchId) == Roles.TRAITOR and Roles.of(other) == Roles.TRAITOR
end

-- Everyone sees "Inspector" over the inspector's head.
function BotRound.isInspector(other: string): boolean
    local player = Players.get(other)
    return player ~= nil and player:getValue("traitor:inspector") == true
end

-- The role of a body that's been searched, which everyone was told.
function BotRound.foundRoleOf(matchId: string): string?
    return foundRoles[matchId]
end

-- How much of the round has gone by, from 0 to 1.
function BotRound.progress(now: number): number
    local length = BotRound.endsAt - BotRound.startedAt
    if length <= 0 then
        return 0
    end
    return math.clamp((now - BotRound.startedAt) / length, 0, 1)
end

function BotRound.secondsIn(now: number): number
    return now - BotRound.startedAt
end

function BotRound.length(): number
    return math.max(0, BotRound.endsAt - BotRound.startedAt)
end

return BotRound
