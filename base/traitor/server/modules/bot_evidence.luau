--!strict

-- ============================================================
-- Traitor bots: who to trust
-- ============================================================
-- Each bot keeps a suspicion score for everyone, built only from
-- what it saw, heard, and was told, the way a person keeps track in
-- their head. 0 is a stranger; 100 or more is sure they're a traitor;
-- below 0 is someone it trusts. Some things settle it for good
-- ("proven"): a body that shows the one they killed was crew, and a
-- quiet pistol heard and seen. The inspector is known to everyone, so
-- every bot trusts them.
--
-- What counts, and how much (the numbers below):
--   seeing someone shoot a person who did nothing first, or kill them
--   being shot at by someone aiming at it, when it didn't shoot first
--   being close to a fresh body, more if right by it or running off
--   a decoy or a wall charge in someone's hands
--   what others say in chat, worth more from someone trusted and
--   nothing from someone it's sure about; on its own, never enough to
--   be sure, unless the inspector says it
-- Scores drift back toward 0 over time, as a person's doubts fade.
-- ============================================================

local BotChat = require("./bot_chat")
local BotMind = require("./bot_mind")
local BotRound = require("./bot_round")
local Roles = require("./roles")

type Mind = BotMind.Mind
type Claim = BotChat.Claim

-- ============================================================
-- 1. Numbers you can change
-- ============================================================

local SURE = 100
local LEANING = 60
local SAW_A_HIT = 35
local SAW_A_KILL = 100
local HURT_ME = 45
local HURT_THEIR_VICTIM = 60
local NEAR_A_BODY = 15
local RIGHT_BY_A_BODY = 10
local RAN_FROM_A_BODY = 15
local NEAR_BODY_METERS = 10
local RIGHT_BY_METERS = 4
-- A body is fresh when the bot saw them alive this recently.
local FRESH_SECONDS = 40
-- Someone who fired or hurt someone this recently started it.
local STARTED_IT_SECONDS = 6
local SAID_WORTH: { [string]: number } = { killed = 45, traitor = 35, watch = 12, clear = -25 }
-- What others say can make a bot wary, but not sure: only the word of
-- someone it fully trusts (the inspector) takes it past this.
local HEARSAY_LIMIT = 90
-- One attack counts once, however many shots it takes.
local ONE_ATTACK_SECONDS = 3
-- Traitor gear in someone's hands is a strong sign, not proof: it
-- might have been picked up off a body.
local SAW_GEAR = 70
-- Dragging off a body nobody has searched yet: hiding it, most likely.
local SAW_DRAGGING = 80
-- Wiping up blood: cleaning up after something, most likely.
local SAW_CLEANING = 60
-- Someone who said aloud that their target is a traitor, then shot
-- them, isn't trusted for it, but isn't damned either until the body
-- says which of them was right.
local CALLED_HIT = 10
local CALLED_SECONDS = 30
-- Once a body is searched, someone said to have killed them looks
-- better if it was a traitor, and worse if not.
local TOLD_KILLER_OF_TRAITOR = -50
local TOLD_KILLER_OF_CREW = 30
local FORGET_PER_SECOND = 0.4
local MOST_NEWS = 12

local BotEvidence = {}

BotEvidence.SURE = SURE
BotEvidence.LEANING = LEANING

local function push(mind: Mind, kind: string, subject: string?, victim: string?)
    table.insert(mind.news, { kind = kind, subject = subject, victim = victim, at = Timers.now() })
    if #mind.news > MOST_NEWS then
        table.remove(mind.news, 1)
    end
end

function BotEvidence.suspicionOf(mind: Mind, matchId: string): number
    local proven = mind.proven[matchId]
    if proven == "traitor" then
        return SURE
    elseif proven == "clear" or BotRound.isInspector(matchId) then
        return -SURE
    end
    return mind.suspicion[matchId] or 0
end

function BotEvidence.add(mind: Mind, matchId: string, amount: number)
    if mind.proven[matchId] or matchId == mind.matchId then
        return
    end
    mind.suspicion[matchId] = math.clamp((mind.suspicion[matchId] or 0) + amount, -SURE, SURE * 1.5)
end

local function prove(mind: Mind, matchId: string, verdict: string)
    if matchId ~= mind.matchId then
        mind.proven[matchId] = verdict
    end
end

-- Whether someone is a danger to this bot: proven, sure, or hurting it.
function BotEvidence.isHostile(mind: Mind, matchId: string, now: number): boolean
    local hurtAt = mind.hurtBy[matchId]
    return BotEvidence.suspicionOf(mind, matchId) >= SURE or (hurtAt ~= nil and now - hurtAt < STARTED_IT_SECONDS)
end

-- Whether someone had it coming, as far as this bot knows: it was
-- sure of them, or saw them fire or hurt someone a moment ago.
local function startedIt(mind: Mind, matchId: string, now: number): boolean
    local firedAt = mind.firedAt[matchId]
    if BotEvidence.suspicionOf(mind, matchId) >= LEANING or (firedAt and now - firedAt < STARTED_IT_SECONDS) then
        return true
    end
    for _, attackers in mind.attacks do
        local at = attackers[matchId]
        if at and now - at < STARTED_IT_SECONDS then
            return true
        end
    end
    return false
end

-- How much a person's word is worth to this bot.
function BotEvidence.trustOf(mind: Mind, speaker: string): number
    local suspicion = BotEvidence.suspicionOf(mind, speaker)
    if suspicion >= 80 then
        return 0
    elseif suspicion >= 40 then
        return 0.4
    elseif suspicion <= -SURE then
        return 1.6
    end
    return if suspicion <= -30 then 1.3 else 1
end

-- ============================================================
-- 2. What it saw and felt
-- ============================================================

function BotEvidence.sawAttack(mind: Mind, attacker: string, victim: string, isKill: boolean)
    local now = Timers.now()
    if attacker == mind.matchId then
        return
    end
    mind.struck[victim] = { by = attacker, at = now }
    if startedIt(mind, victim, now) then
        return
    end
    if isKill then
        mind.killers[victim] = attacker
    end
    local accusedBy = mind.accused[attacker]
    local calledAt = if accusedBy then accusedBy[victim] else nil
    if calledAt and now - calledAt < CALLED_SECONDS then
        BotEvidence.add(mind, attacker, CALLED_HIT)
        return
    end
    local byVictim = mind.attacks[victim] or {}
    mind.attacks[victim] = byVictim
    local earlier = byVictim[attacker]
    byVictim[attacker] = now
    if earlier and now - earlier < ONE_ATTACK_SECONDS and not isKill then
        return
    end
    if BotRound.isInspector(victim) then
        prove(mind, attacker, "traitor")
    end
    BotEvidence.add(mind, attacker, if isKill then SAW_A_KILL else SAW_A_HIT)
    push(mind, if isKill then "kill" else "attack", attacker, victim)
end

function BotEvidence.wasHurtBy(mind: Mind, attacker: string, now: number)
    mind.hurtBy[attacker] = now
    if mind.target == attacker then
        return
    end
    BotEvidence.add(mind, attacker, HURT_ME)
    push(mind, "hurt", attacker, mind.matchId)
end

function BotEvidence.sawShot(mind: Mind, shooter: string, weapon: string, now: number)
    mind.firedAt[shooter] = now
    if weapon == "quiet_pistol" and not BotRound.isInspector(shooter) and not mind.proven[shooter] then
        prove(mind, shooter, "traitor")
        push(mind, "quiet", shooter, nil)
    end
end

function BotEvidence.sawTraitorGear(mind: Mind, holder: string)
    if mind.proven[holder] or BotEvidence.suspicionOf(mind, holder) >= SAW_GEAR then
        return
    end
    BotEvidence.add(mind, holder, SAW_GEAR)
    push(mind, "gear", holder, nil)
end

-- Someone dragging off a body nobody has searched yet is hiding it, as
-- far as anyone can tell.
function BotEvidence.sawDragging(mind: Mind, dragger: string)
    if mind.proven[dragger] or BotEvidence.suspicionOf(mind, dragger) >= SAW_DRAGGING then
        return
    end
    BotEvidence.add(mind, dragger, SAW_DRAGGING)
    push(mind, "drag", dragger, nil)
end

-- Someone wiping up blood is cleaning up after something, as far as
-- anyone can tell, though they might be tidying for someone else.
function BotEvidence.sawCleaning(mind: Mind, cleaner: string)
    if mind.proven[cleaner] or BotEvidence.suspicionOf(mind, cleaner) >= SAW_CLEANING then
        return
    end
    BotEvidence.add(mind, cleaner, SAW_CLEANING)
    push(mind, "clean", cleaner, nil)
end

-- Whoever it saw near a fresh body is under a cloud: more if right
-- by it, and more again if they were running.
function BotEvidence.sawBody(mind: Mind, body: BotMind.KnownBody, now: number)
    if body.isFound then
        return
    end
    local lastAlive = mind.sightings[body.matchId]
    local share = if lastAlive and now - lastAlive.at < FRESH_SECONDS then 1 else 0.5
    local nearest: string? = nil
    local nearestMeters = NEAR_BODY_METERS
    for matchId, sighting in mind.sightings do
        local meters = vector.magnitude(sighting.position - body.position)
        if matchId == body.matchId or now - sighting.at > 20 or meters > NEAR_BODY_METERS then
            continue
        end
        local isRightBy = meters < RIGHT_BY_METERS and now - sighting.at < 4
        local amount = NEAR_A_BODY + (if isRightBy then RIGHT_BY_A_BODY else 0) + (if sighting.isMoving then RAN_FROM_A_BODY else 0)
        BotEvidence.add(mind, matchId, amount * share)
        if meters < nearestMeters then
            nearest, nearestMeters = matchId, meters
        end
    end
    push(mind, "body", nearest, body.matchId)
end

-- ============================================================
-- 3. What everyone learns when a body is searched
-- ============================================================
-- Its role is shown to all. Anyone the bot saw kill a crew member
-- is a traitor; anyone it saw kill a traitor is on its side.

local function settle(mind: Mind, victim: string, role: string)
    local killer = mind.killers[victim]
    if role == Roles.TRAITOR then
        prove(mind, victim, "traitor")
    end
    if killer then
        prove(mind, killer, if role == Roles.TRAITOR then "clear" else "traitor")
        push(mind, "proven", killer, victim)
    end
    for attacker in mind.attacks[victim] or {} do
        if attacker ~= killer then
            BotEvidence.add(mind, attacker, if role == Roles.TRAITOR then -40 else HURT_THEIR_VICTIM)
        end
    end
    for told in mind.toldKillers[victim] or {} do
        BotEvidence.add(mind, told, if role == Roles.TRAITOR then TOLD_KILLER_OF_TRAITOR else TOLD_KILLER_OF_CREW)
    end
end

Messages.listen("traitor:body_found", function(data: any)
    local role = BotRound.foundRoleOf(data.matchId)
    if not role then
        return
    end
    for _, mind in BotMind.all() do
        settle(mind, data.matchId, role)
    end
end)

-- ============================================================
-- 4. What it's told
-- ============================================================

-- Who accused whom, and who was said to have killed whom, to weigh
-- later against what the bot sees and what bodies show.
local function remember(mind: Mind, speaker: string, claim: Claim)
    local subject = claim.subject
    if not subject or claim.kind == "clear" or claim.kind == "watch" then
        return
    end
    local bySpeaker = mind.accused[speaker] or {}
    mind.accused[speaker] = bySpeaker
    bySpeaker[subject] = Timers.now()
    local victim = claim.victim
    if claim.kind == "killed" and victim then
        local told = mind.toldKillers[victim] or {}
        mind.toldKillers[victim] = told
        told[subject] = true
    end
end

function BotEvidence.heard(mind: Mind, speaker: string, claim: Claim)
    local subject = claim.subject
    local worth = SAID_WORTH[claim.kind]
    if claim.isTeamLine or not subject or not worth or subject == speaker then
        return
    end
    if subject == mind.matchId then
        if worth > 0 then
            BotEvidence.add(mind, speaker, 12)
            push(mind, "accused", speaker, claim.victim)
        end
        return
    end
    if BotRound.isInspector(subject) or mind.proven[subject] == "clear" then
        BotEvidence.add(mind, speaker, if worth > 0 then 15 else 0)
        return
    end
    local trust = BotEvidence.trustOf(mind, speaker)
    local now = BotEvidence.suspicionOf(mind, subject)
    local limit = if trust >= 1.6 then SURE * 1.5 else HEARSAY_LIMIT
    local amount = if worth > 0 then math.clamp(limit - now, 0, worth * trust) else worth * trust
    BotEvidence.add(mind, subject, amount)
    remember(mind, speaker, claim)
end

-- Doubts fade, but what's proven stays.
function BotEvidence.fade(mind: Mind, seconds: number)
    local step = FORGET_PER_SECOND * seconds
    for matchId, value in mind.suspicion do
        if math.abs(value) < SURE then
            mind.suspicion[matchId] = if value > 0 then math.max(0, value - step) else math.min(0, value + step)
        end
    end
end

-- The person it suspects most among those given, and how much.
function BotEvidence.mostSuspect(mind: Mind, people: { ServerPlayer }): (ServerPlayer?, number)
    local worst: ServerPlayer? = nil
    local worstValue = 0
    for _, other in people do
        local value = BotEvidence.suspicionOf(mind, other.matchId)
        if other.matchId ~= mind.matchId and value > worstValue then
            worst, worstValue = other, value
        end
    end
    return worst, worstValue
end

return BotEvidence
