--!strict

-- ============================================================
-- Traitor bots: who could see a traitor strike
-- ============================================================
-- Before a traitor bot strikes, it asks what a careful person would:
-- is anyone looking? It counts the people it sees who could notice
-- (anyone close, and anyone farther off facing its way), the people it
-- saw close by a moment ago, who may still be round the corner, and
-- footsteps it hears close by. It counts only what it knows. Someone
-- it never saw can still catch it, as they could catch a person.
-- ============================================================

local BotMind = require("./bot_mind")
local BotRound = require("./bot_round")
local BotSkill = require("./bot_skill")

type Mind = BotMind.Mind

-- Anyone it sees this close could see it strike, and so could anyone
-- farther off (up to WITNESS_METERS) looking its way; anyone it saw a
-- moment ago may still be within NEARBY_METERS.
local CLOSE_WITNESS_METERS = 14
local WITNESS_METERS = 45
local LOOKING_COSINE = math.cos(math.rad(50))
local NEARBY_METERS = 12
-- Someone last seen right by the prey is taken to be there still for
-- a while, even when the prey's own body hides them now.
local WITH_PREY_SECONDS = 15
local WITH_PREY_METERS = 4
local STEPS_WITNESS_METERS = 9
-- Nobody may have been seen this recently for it to take gear out.
local QUIET_SECONDS = 8

local BotWitnesses = {}

BotWitnesses.WITNESS_METERS = WITNESS_METERS

function BotWitnesses.isPartner(mind: Mind, matchId: string): boolean
    return BotRound.isPartner(mind.matchId, matchId)
end

-- Footsteps close by that aren't the prey's.
local function hearsSomeoneElse(mind: Mind, bot: ServerPlayer, prey: string?, now: number): boolean
    local preySighting = if prey then mind.sightings[prey] else nil
    for _, noise in mind.noises do
        local isFreshStep = noise.kind == "steps" and now - noise.at < 1.5
        local isClose = vector.magnitude(noise.position - bot.position) < STEPS_WITNESS_METERS
        local isPrey = preySighting ~= nil and vector.magnitude(preySighting.position - noise.position) < 4
        if isFreshStep and isClose and not isPrey then
            return true
        end
    end
    return false
end

-- Whether someone it sees could notice: close by, or farther off but
-- looking its way, as anyone can tell which way a person faces.
local function couldNotice(bot: ServerPlayer, matchId: string, meters: number): boolean
    if meters < CLOSE_WITNESS_METERS then
        return true
    end
    local other = Players.get(matchId)
    if not other or meters > WITNESS_METERS then
        return false
    end
    local toward = vector.normalize(bot.position - other.position)
    return vector.dot(vector.normalize(other.lookDirection), toward) > LOOKING_COSINE
end

-- How many people other than the prey and its partners could see it
-- strike.
function BotWitnesses.count(mind: Mind, bot: ServerPlayer, prey: string?, now: number): number
    local memory = 5 - 2 * BotSkill.current().boldness
    local preySighting = if prey then mind.sightings[prey] else nil
    local count = 0
    for matchId, sighting in mind.sightings do
        local isOther = matchId ~= prey and not BotWitnesses.isPartner(mind, matchId) and mind.bodies[matchId] == nil
        local meters = vector.magnitude(sighting.position - bot.position)
        local isSeen = mind.inView[matchId] and couldNotice(bot, matchId, meters)
        local isLikelyNear = not mind.inView[matchId] and now - sighting.at < memory and meters < NEARBY_METERS
        local wasWithPrey = preySighting ~= nil
            and not mind.inView[matchId]
            and now - sighting.at < WITH_PREY_SECONDS
            and vector.magnitude(sighting.position - preySighting.position) < WITH_PREY_METERS
        if isOther and (isSeen or isLikelyNear or wasWithPrey) then
            count += 1
        end
    end
    return count + (if hearsSomeoneElse(mind, bot, prey, now) then 1 else 0)
end

-- Late in the round it takes on one witness too, and kills both.
function BotWitnesses.allowed(now: number): number
    return if BotRound.progress(now) > 1 - 0.35 * BotSkill.current().boldness then 1 else 0
end

-- The last moments of the round: no more hiding.
function BotWitnesses.isDesperate(now: number): boolean
    return BotRound.progress(now) > 1 - 0.12 * BotSkill.current().boldness
end

-- Nobody seen for a while and nobody who could see: safe to take out
-- gear that would give it away.
function BotWitnesses.isNobodyAround(mind: Mind, bot: ServerPlayer, now: number): boolean
    for matchId, sighting in mind.sightings do
        local isOther = not BotWitnesses.isPartner(mind, matchId) and mind.bodies[matchId] == nil
        if isOther and now - sighting.at < QUIET_SECONDS then
            return false
        end
    end
    return BotWitnesses.count(mind, bot, nil, now) == 0
end

return BotWitnesses
