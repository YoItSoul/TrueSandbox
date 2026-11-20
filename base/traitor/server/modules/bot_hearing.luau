--!strict

-- ============================================================
-- Traitor bots: hearing, and feeling a hit
-- ============================================================
-- A bot hears gunshots (a quiet pistol only up close), explosions, a
-- charge's beeping, and footsteps nearby (running carries farther
-- than walking; crouching is silent). It knows roughly where a sound
-- came from, never who made it, unless it also sees them.
--
-- When it's hit, it knows which way the shot came from, as a person
-- sees the hit marker, and it knows who only if it can see them. When
-- it sees someone hurt or kill another, it remembers that
-- (bot_evidence.luau). Fire and blasts make it keep away from where
-- they hurt it.
-- ============================================================

local BotEvidence = require("./bot_evidence")
local BotMind = require("./bot_mind")
local BotSenses = require("./bot_senses")
local BotSkill = require("./bot_skill")
local Noises = require("./noises")

type Mind = BotMind.Mind

-- ============================================================
-- 1. Numbers you can change
-- ============================================================

-- Footsteps carry this far, running and walking.
local RUN_SPEED = 4.5
local WALK_SPEED = 1.2
local RUNNING_STEPS_METERS = 11
local WALKING_STEPS_METERS = 6
local GUNSHOT_METERS = 70
local QUIET_SHOT_METERS = 7
local QUIET_GUNS = { quiet_pistol = true, tracker_dart = true }
-- How long a bot remembers a sound, and how many it keeps.
local NOISE_SECONDS = 10
local MOST_NOISES = 12
-- Where it was hurt by fire or a blast, and round a beeping charge or
-- a blast it heard: keep away for a while.
local HARM_HAZARD_METERS = 3
local HARM_HAZARD_SECONDS = 6
local BEEP_HAZARD_METERS = 8
local BEEP_HAZARD_SECONDS = 1.6
local BLAST_HAZARD_METERS = 6
local BLAST_HAZARD_SECONDS = 4
-- Someone aiming further off than this wasn't aiming at that person:
-- a stray shot, which anyone watching can tell.
local AIMED_COSINE = math.cos(math.rad(12))

local BotHearing = {}

-- ============================================================
-- 2. Sounds
-- ============================================================

local function blurred(point: vector, meters: number): vector
    local angle = math.random() * math.pi * 2
    local off = math.random() * meters
    return point + vector.create(math.cos(angle) * off, 0, math.sin(angle) * off)
end

local function hear(mind: Mind, kind: string, position: vector, now: number)
    local noises = mind.noises
    while #noises > 0 and (#noises >= MOST_NOISES or now - noises[1].at > NOISE_SECONDS) do
        table.remove(noises, 1)
    end
    table.insert(noises, { kind = kind, position = position, at = now })
end

function BotHearing.addHazard(mind: Mind, position: vector, radius: number, seconds: number)
    table.insert(mind.hazards, { position = position, radius = radius, untilAt = Timers.now() + seconds })
end

local function flatSpeed(velocity: vector): number
    return vector.magnitude(vector.create(velocity.x, 0, velocity.z))
end

-- Footsteps of anyone near it that it can't see.
function BotHearing.listen(mind: Mind, bot: ServerPlayer, now: number)
    local hearing = BotSkill.current().hearing
    for _, other in Players.inRadius(bot.position, RUNNING_STEPS_METERS * hearing) do
        local isQuiet = other == bot or not other.isAlive or other.isCrouching or other.isSpectating
        if isQuiet or mind.inView[other.matchId] then
            continue
        end
        local speed = flatSpeed(other.velocity)
        local meters = vector.magnitude(other.position - bot.position)
        local isRunningNear = speed > RUN_SPEED
        local isWalkingNear = speed > WALK_SPEED and meters <= WALKING_STEPS_METERS * hearing
        if isRunningNear or isWalkingNear then
            hear(mind, "steps", blurred(other.position, 1.5), now)
        end
    end
end

-- Every living bot within `meters` (times its hearing) of a sound.
local function eachListener(at: vector, meters: number, visit: (mind: Mind, bot: ServerPlayer, distance: number) -> ())
    local hearing = BotSkill.current().hearing
    for matchId, mind in BotMind.all() do
        local bot = Players.get(matchId)
        local distance = if bot and bot.isAlive then vector.magnitude(bot.position - at) else math.huge
        if bot and distance <= meters * hearing then
            visit(mind, bot, distance)
        end
    end
end

Events.WeaponFired:connect(function(shooter, weapon)
    local isGun = weapon.magazineSize > 0 and weapon.slot ~= "melee"
    if not isGun or not shooter.isAlive then
        return
    end
    local now = Timers.now()
    local meters = if QUIET_GUNS[weapon.name] then QUIET_SHOT_METERS else GUNSHOT_METERS
    eachListener(shooter.position, meters, function(mind, bot, distance)
        if bot == shooter then
            return
        end
        hear(mind, "gunshot", blurred(shooter.position, distance * 0.08), now)
        if BotSenses.seesNow(mind, bot, shooter, now) then
            BotEvidence.sawShot(mind, shooter.matchId, weapon.name, now)
        end
    end)
end)

Noises.listen(function(noise)
    local now = Timers.now()
    eachListener(noise.position, noise.meters, function(mind, _bot, distance)
        hear(mind, noise.kind, blurred(noise.position, distance * 0.08), now)
        if noise.kind == "beep" then
            BotHearing.addHazard(mind, noise.position, BEEP_HAZARD_METERS, BEEP_HAZARD_SECONDS)
        elseif noise.kind == "explosion" then
            BotHearing.addHazard(mind, noise.position, BLAST_HAZARD_METERS, BLAST_HAZARD_SECONDS)
        end
    end)
end)

-- ============================================================
-- 3. Hits and deaths
-- ============================================================

type Attack = { attacker: ServerPlayer, victim: ServerPlayer, at: number, isKill: boolean, isAimed: boolean }

local function isAimedAt(attacker: ServerPlayer, victim: ServerPlayer): boolean
    local toward = victim.eyePosition - attacker.eyePosition
    local meters = vector.magnitude(toward)
    return meters < 2 or vector.dot(vector.normalize(attacker.lookDirection), toward / meters) > AIMED_COSINE
end

local function attackerOf(hit: PlayerHit?): ServerPlayer?
    local attacker: any = if hit then hit.attacker else nil
    if attacker == nil or typeof(attacker) == "Character" then
        return nil
    end
    return attacker :: ServerPlayer
end

-- The bot that was hit knows roughly where from, and turns that way;
-- it knows who only if it can see them, whichever way it faced.
local function feelHit(mind: Mind, bot: ServerPlayer, attack: Attack)
    mind.hurtAt = attack.at
    local from = attack.attacker.position
    mind.threatSpot = blurred(from, vector.magnitude(from - bot.position) * 0.15)
    if BotSenses.seesAround(bot, attack.attacker) and attack.isAimed then
        BotSenses.note(mind, attack.attacker, attack.at)
        BotEvidence.wasHurtBy(mind, attack.attacker.matchId, attack.at)
    end
end

local function perceive(mind: Mind, attack: Attack)
    local bot = Players.get(mind.matchId)
    if not bot or not bot.isAlive then
        return
    end
    if bot == attack.attacker then
        if attack.isKill then
            BotSenses.discoverBody(mind, attack.victim.matchId, BotSenses.bodySpot(attack.victim), attack.at)
        end
        return
    end
    if bot == attack.victim then
        feelHit(mind, bot, attack)
        return
    end
    if attack.isAimed and BotSenses.seesNow(mind, bot, attack.attacker, attack.at) then
        BotEvidence.sawAttack(mind, attack.attacker.matchId, attack.victim.matchId, attack.isKill)
    end
    if attack.isKill and BotSenses.seesNow(mind, bot, attack.victim, attack.at) then
        BotSenses.discoverBody(mind, attack.victim.matchId, BotSenses.bodySpot(attack.victim), attack.at)
    end
end

local function harmedBy(victim: ServerPlayer, hit: PlayerHit?)
    local mind = BotMind.get(victim.matchId)
    if mind and hit and hit.kind ~= "fall" then
        BotHearing.addHazard(mind, victim.position, HARM_HAZARD_METERS, HARM_HAZARD_SECONDS)
    end
end

local function perceiveAll(victim: ServerPlayer, hit: PlayerHit?, isKill: boolean)
    local attacker = attackerOf(hit)
    if not attacker or attacker == victim then
        harmedBy(victim, hit)
        return
    end
    local isAimed = hit == nil or hit.kind ~= "bullet" or isAimedAt(attacker, victim)
    local attack: Attack = { attacker = attacker, victim = victim, at = Timers.now(), isKill = isKill, isAimed = isAimed }
    for _, mind in BotMind.all() do
        perceive(mind, attack)
    end
end

Events.PlayerDamaged:connect(function(victim, amount, hit)
    if amount > 0 and victim.isAlive then
        perceiveAll(victim, hit, false)
    end
end)

Events.PlayerDied:connect(function(victim, hit)
    BotSenses.noteDeath(victim.matchId)
    perceiveAll(victim, hit, true)
end)

return BotHearing
