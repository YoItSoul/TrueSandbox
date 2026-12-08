--!strict

-- ============================================================
-- Traitor bots: playing the crew
-- ============================================================
-- A crew bot works out who the traitors are from what it saw and
-- was told (bot_evidence.luau), and acts on it like a sensible
-- player, in this order each time it thinks:
--
--   1. Say what it just found out: "Bea killed Cy!"
--   2. Get out of a blast or fire.
--   3. Shoot anyone it's sure of, or who's shooting at it.
--   4. Just shot at by someone it can't see: take cover.
--   5. Inspector: dart a suspect, set down the med kit, heal.
--   6. Search a body it knows of.
--   7. Get a gun, or ammo.
--   8. Keep away from someone it suspects.
--   9. Go see where shots came from, if it's brave and armed.
--  10. Inspector: keep the person it darted within reach.
--  11. Stay with others it trusts, or wander.
-- ============================================================

local BotChat = require("./bot_chat")
local BotEvidence = require("./bot_evidence")
local BotFight = require("./bot_fight")
local BotGear = require("./bot_gear")
local BotInspector = require("./bot_inspector")
local BotMind = require("./bot_mind")
local BotMoves = require("./bot_moves")
local BotSkill = require("./bot_skill")
local BotAim = require("./bot_aim")

type Mind = BotMind.Mind
type Moment = BotFight.Moment

-- ============================================================
-- 1. Numbers you can change
-- ============================================================

local COVER_SECONDS = 3
local SEARCH_REACH = 2
local SEARCH_METERS = 45
local SEARCH_GIVE_UP_SECONDS = 20
local SEARCH_NEW_TRY_SECONDS = 2
local PICKUP_METERS = 40
local SUSPECT_METERS = 9
local COMPANY_METERS = 30
local COMPANY_CLOSE_METERS = 4
local COMPANY_MEMORY_SECONDS = 15
local TRUSTED_ENOUGH = 30
-- Someone it suspects this much who accuses it gets accused back.
local ACCUSER_SUSPECT = 60
-- Someone who shot at it this lately is accused back too.
local HURT_LATELY_SECONDS = 20
-- "X is shooting me!" is only worth saying this soon after.
local HURT_NEWS_SECONDS = 4
local NOISE_FRESH_SECONDS = 6
local INVESTIGATE_METERS = 40
local INVESTIGATE_SECONDS = 15
-- Shots this close together are one burst. Of a burst it hears, it
-- goes to look about this often, times its skill's nerve.
local BURST_SECONDS = 5
local NERVE_SHARE = 0.65
local HEALTHY_ENOUGH = 50
-- Between these many seconds, a bot decides again whether it feels
-- like company or wandering off alone.
local MOOD_SECONDS = 20

local BotCrew = {}

local function nameOf(matchId: string?): string
    local player = if matchId then Players.get(matchId) else nil
    return if player then player.name else "someone"
end

-- ============================================================
-- 2. Saying what it found out
-- ============================================================

-- What it says for each kind of news: who, then whom.
local LINES: { [string]: string } = {
    kill = "%s killed %s!",
    attack = "%s shot %s!",
    hurt = "%s is shooting me!",
    gear = "%s has traitor gear!",
    drag = "%s is hiding a body!",
    clean = "%s is cleaning up blood!",
    quiet = "%s is a traitor!",
    accused = "It wasn't me.",
}

local function lineFor(mind: Mind, news: BotMind.News): string?
    local subject, victim = nameOf(news.subject), nameOf(news.victim)
    -- Accused by someone it already believes is a traitor, or who just
    -- shot at it, it doesn't plead: it says it again.
    local hurtAt = if news.subject then mind.hurtBy[news.subject] else nil
    local hasHurtMe = hurtAt ~= nil and Timers.now() - hurtAt < HURT_LATELY_SECONDS
    local isAccuserSuspect = news.subject ~= nil and (hasHurtMe or BotEvidence.suspicionOf(mind, news.subject) >= ACCUSER_SUSPECT)
    if news.kind == "accused" and isAccuserSuspect then
        return `No, {subject} is the traitor!`
    end
    local line = LINES[news.kind]
    if line then
        return string.format(line, subject, victim)
    elseif news.kind == "proven" and news.subject then
        return if mind.proven[news.subject] == "traitor" then `{subject} is a traitor!` else `{subject} is clear.`
    elseif news.kind == "body" and news.subject and BotEvidence.suspicionOf(mind, news.subject) >= TRUSTED_ENOUGH then
        return `{subject} was by {victim}'s body.`
    end
    return nil
end

-- A hit it saw, when it also saw the same person die of it: the
-- killing says it all.
local function isOvertaken(mind: Mind, news: BotMind.News): boolean
    for _, later in mind.news do
        if later.kind == "kill" and later.subject == news.subject and later.victim == news.victim then
            return news.kind == "attack"
        end
    end
    return false
end

-- News nobody needs any more: about someone whose body everyone has
-- seen searched, that the one who searched a body was by it, that
-- someone is shooting it once they're down or it's been a moment, who
-- was by a body or shot at someone once they're dead too, or what
-- someone else just said in chat.
local function isStale(mind: Mind, news: BotMind.News): boolean
    local body = if news.subject and news.kind ~= "accused" then mind.bodies[news.subject] else nil
    if body and body.isFound then
        return true
    end
    if news.kind == "hurt" and (body ~= nil or Timers.now() - news.at > HURT_NEWS_SECONDS) then
        return true
    end
    -- Pointing at someone it knows is dead says nothing.
    if body and (news.kind == "body" or news.kind == "attack") then
        return true
    end
    local searched = if news.kind == "body" and news.victim then mind.bodies[news.victim] else nil
    if searched and searched.foundBy ~= nil and searched.foundBy == news.subject then
        return true
    end
    local line = lineFor(mind, news)
    return line ~= nil and BotChat.wasJustSaid(mind, line)
end

-- Lines it couldn't say yet (it spoke a moment ago) wait their turn.
local function sayNews(mind: Mind)
    while mind.news[1] and (isOvertaken(mind, mind.news[1]) or isStale(mind, mind.news[1])) do
        table.remove(mind.news, 1)
    end
    local news = mind.news[1]
    if not news then
        return
    end
    local line = lineFor(mind, news)
    if not line or BotChat.say(mind, line) or BotChat.hasSaid(mind, line) then
        table.remove(mind.news, 1)
    end
end

-- ============================================================
-- 3. Danger
-- ============================================================

local function threatTo(mind: Mind, bot: ServerPlayer, moment: Moment): ServerPlayer?
    return BotFight.closestSeen(mind, bot, moment, function(other)
        return BotEvidence.isHostile(mind, other.matchId, moment.now)
    end)
end

local function escapeHazard(mind: Mind, bot: ServerPlayer): boolean
    local hazard = BotMoves.hazardAt(mind, bot.position)
    if hazard then
        BotMoves.flee(mind, bot, hazard, 10)
        return true
    end
    return false
end

local function fightOrHide(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local threat = threatTo(mind, bot, moment)
    if threat then
        if not BotFight.fight(mind, bot, threat, moment) then
            BotMoves.takeCover(mind, bot, threat.position)
        end
        local line = `{threat.name} is a traitor!`
        local isNew = #mind.news == 0 and not BotChat.wasJustSaid(mind, line)
        if BotEvidence.suspicionOf(mind, threat.matchId) >= BotEvidence.SURE and isNew then
            BotChat.say(mind, line)
        end
        return true
    end
    BotFight.calmDown(mind, bot)
    local threatSpot = mind.threatSpot
    if threatSpot and moment.now - mind.hurtAt < COVER_SECONDS then
        BotMoves.takeCover(mind, bot, threatSpot)
        BotAim.turn(bot, threatSpot - bot.eyePosition, moment.seconds)
        return true
    end
    return false
end

-- ============================================================
-- 4. Bodies, gear, and keeping away
-- ============================================================

local function nearestBody(mind: Mind, bot: ServerPlayer): BotMind.KnownBody?
    local nearest: BotMind.KnownBody? = nil
    local nearestMeters = SEARCH_METERS
    for _, body in mind.bodies do
        local meters = vector.magnitude(body.position - bot.position)
        if not body.isFound and meters < nearestMeters then
            nearest, nearestMeters = body, meters
        end
    end
    return nearest
end

local function searchingSince(mind: Mind, body: BotMind.KnownBody, now: number): number
    local current = mind.searching
    if current and current.matchId == body.matchId and now - current.lastAt <= SEARCH_NEW_TRY_SECONDS then
        current.lastAt = now
        return current.since
    end
    mind.searching = { matchId = body.matchId, since = now, lastAt = now }
    return now
end

-- Walks up to the body, looks at it, and searches it, the way a
-- player presses use ("traitor:search").
local function searchBody(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local body = nearestBody(mind, bot)
    if not body then
        return false
    end
    if moment.now - searchingSince(mind, body, moment.now) > SEARCH_GIVE_UP_SECONDS then
        body.isFound = true
        mind.searching = nil
        BotMoves.stop(mind, bot)
        return false
    end
    if BotMoves.near(mind, bot, body.position, SEARCH_REACH, "search") then
        BotMoves.doing(mind, "search")
        BotAim.turn(bot, body.position - bot.eyePosition, moment.seconds)
        Messages.post("traitor:search", { player = bot.matchId })
    end
    return true
end

local function getGear(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local pickup = BotGear.wantedPickup(mind, bot, PICKUP_METERS)
    if pickup then
        BotGear.take(mind, bot, pickup, moment.seconds)
        return true
    end
    return false
end

-- Backs off from someone it suspects who's close, keeping an eye on
-- them.
local function keepAway(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local suspect = BotFight.closestSeen(mind, bot, moment, function(other)
        local isClose = vector.magnitude(other.position - bot.position) < SUSPECT_METERS
        return isClose and BotEvidence.suspicionOf(mind, other.matchId) >= BotEvidence.LEANING
    end)
    if not suspect then
        return false
    end
    BotMoves.flee(mind, bot, suspect.position, SUSPECT_METERS + 4)
    BotAim.turn(bot, suspect.eyePosition - bot.eyePosition, moment.seconds)
    return true
end

-- Goes to see where shots were just heard, if it's armed, healthy,
-- and brave enough this time. It decides once for each burst.
local function investigate(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local goal = mind.goal
    if mind.goalKind == "investigate" and goal and moment.now - mind.goalSince < INVESTIGATE_SECONDS and bot.isMoving then
        return BotMoves.go(mind, bot, goal, "investigate")
    end
    local noise = mind.noises[#mind.noises]
    local isNew = noise ~= nil and noise.kind == "gunshot" and noise.at > mind.weighedNoiseAt + BURST_SECONDS
    if not noise or not isNew or moment.now - noise.at > NOISE_FRESH_SECONDS then
        return false
    end
    mind.weighedNoiseAt = noise.at
    local meters = vector.magnitude(noise.position - bot.position)
    local isWorthIt = meters < INVESTIGATE_METERS and bot.health > HEALTHY_ENOUGH and BotGear.hasGun(bot)
    if isWorthIt and math.random() < BotSkill.current().boldness * NERVE_SHARE then
        return BotMoves.go(mind, bot, noise.position, "investigate")
    end
    return false
end

-- ============================================================
-- 5. Company
-- ============================================================

-- The closest person it saw lately and trusts enough, as far as it
-- knows still alive.
local function company(mind: Mind, bot: ServerPlayer, now: number): vector?
    local closest: vector? = nil
    local closestMeters = COMPANY_METERS
    for matchId, sighting in mind.sightings do
        local isStale = now - sighting.at > COMPANY_MEMORY_SECONDS or mind.bodies[matchId] ~= nil
        local meters = vector.magnitude(sighting.position - bot.position)
        if not isStale and meters < closestMeters and BotEvidence.suspicionOf(mind, matchId) < TRUSTED_ENOUGH then
            closest, closestMeters = sighting.position, meters
        end
    end
    return closest
end

local function stayTogether(mind: Mind, bot: ServerPlayer, moment: Moment)
    if moment.now >= mind.moodUntil then
        mind.wantsCompany = math.random() < 0.65
        mind.moodUntil = moment.now + MOOD_SECONDS * (0.5 + math.random())
    end
    local friend = if mind.wantsCompany then company(mind, bot, moment.now) else nil
    local isThere = friend ~= nil and BotMoves.near(mind, bot, friend, COMPANY_CLOSE_METERS, "company")
    -- No way to them (a window, a drop): wander instead of standing.
    if not friend or (not isThere and not bot.isMoving) then
        BotMoves.roam(mind, bot)
    end
end

-- ============================================================
-- 6. One think
-- ============================================================

function BotCrew.think(mind: Mind, bot: ServerPlayer, moment: Moment)
    sayNews(mind)
    if escapeHazard(mind, bot) or fightOrHide(mind, bot, moment) then
        return
    end
    BotGear.reloadWhenCalm(bot)
    BotMoves.lookAround(mind, bot, moment.now, moment.seconds)
    if BotInspector.act(mind, bot, moment) then
        return
    end
    BotGear.putAway(bot)
    local busy = searchBody(mind, bot, moment)
        or getGear(mind, bot, moment)
        or keepAway(mind, bot, moment)
        or investigate(mind, bot, moment)
        or BotInspector.follow(mind, bot, moment)
        or BotInspector.lookForMissing(mind, bot, moment)
    if not busy then
        stayTogether(mind, bot, moment)
    end
end

-- The calm part, for getting ready before roles are dealt.
function BotCrew.getReady(mind: Mind, bot: ServerPlayer, moment: Moment)
    BotFight.calmDown(mind, bot)
    BotMoves.lookAround(mind, bot, moment.now, moment.seconds)
    if not getGear(mind, bot, moment) then
        stayTogether(mind, bot, moment)
    end
end

return BotCrew
