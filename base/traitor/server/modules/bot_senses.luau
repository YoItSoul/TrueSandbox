--!strict

-- ============================================================
-- Traitor bots: seeing
-- ============================================================
-- A bot sees what's in front of it, inside its view (about 110
-- degrees wide), close enough, and with nothing solid in between: a
-- ray from its eyes must reach the other person's head or chest.
-- Sounds and hits are in bot_hearing.luau. That's all a bot has: it
-- never reads where someone is unless one of these told it.
--
-- Rays cost a little, so they come from a shared budget (RAYS_PER_
-- SECOND). Each look spends at most LOOK_RAYS, closest people first.
-- When the budget runs dry, bots go on what they saw a moment ago,
-- the way a person does in a crowd, and 20 bots stay cheap.
-- ============================================================

local BotEvidence = require("./bot_evidence")
local BotMind = require("./bot_mind")
local BotRound = require("./bot_round")
local BotSkill = require("./bot_skill")

type Mind = BotMind.Mind

-- ============================================================
-- 1. Numbers you can change
-- ============================================================

local RAYS_PER_SECOND = 600
local MOST_SAVED_RAYS = 150
-- Something sudden (a shot, a hit) may borrow this many from later.
local BORROWED_RAYS = 60
local LOOK_RAYS = 6
-- Anyone this close is noticed whichever way the bot looks, the way a
-- person hears or glimpses someone a step or two behind them.
local NOTICE_METERS = 3
local CHEST_BELOW_EYES = vector.create(0, 0.45, 0)
local BODY_BELOW_MIDDLE = vector.create(0, 0.75, 0)
local ABOVE_THE_FLOOR = vector.create(0, 0.25, 0)
-- How short of the spot a ray may stop and still count as reaching it.
local PERSON_SLACK = 0.45
local BODY_SLACK = 1.2
local PICKUP_SLACK = 0.6
local PICKUP_TAG = "traitor_pickup"
-- Someone faster than this is running.
local RUN_SPEED = 4.5
-- How long the bot's latest look still counts as seeing someone now,
-- and how often a sudden thing may check again for one person.
local LOOK_COUNTS_SECONDS = 0.5
local RECHECK_SECONDS = 0.4

local BotSenses = {}

-- ============================================================
-- 2. The ray budget
-- ============================================================

local rays = MOST_SAVED_RAYS

function BotSenses.refill(seconds: number)
    rays = math.min(MOST_SAVED_RAYS, rays + RAYS_PER_SECOND * seconds)
end

local function takeRay(): boolean
    if rays < 1 then
        return false
    end
    rays -= 1
    return true
end

local function borrowRay(): boolean
    if rays < 1 - BORROWED_RAYS then
        return false
    end
    rays -= 1
    return true
end

-- ============================================================
-- 3. Seeing
-- ============================================================

local looksCache: { [string]: string } = {}

-- What a weapon looks like in someone's hands: its model. The quiet
-- pistol is the pistol's model, so it looks like any pistol.
function BotSenses.looksOf(name: string): string
    local cached = looksCache[name]
    if cached then
        return cached
    end
    local weapon = Weapons.get(name)
    local model = if weapon and weapon.model then weapon.model else name
    local looks = string.match(model, ":(.+)$") or model
    looksCache[name] = looks
    return looks
end

-- Gear only a traitor can have, and that looks like nothing else: a
-- decoy box in someone's hands is a giveaway, but a wall charge that
-- looks like an ordinary grenade isn't.
local function isTraitorGear(name: string): boolean
    if name ~= "decoy" and name ~= "wall_charge" then
        return false
    end
    return Weapons.get(BotSenses.looksOf(name)) == nil
end

local function isInViewFrom(eyes: vector, point: vector, look: vector, sight: number, cone: number): boolean
    local toward = point - eyes
    local meters = vector.magnitude(toward)
    if meters > sight then
        return false
    end
    return meters < NOTICE_METERS or vector.dot(toward / meters, look) >= cone
end

local function viewCone(viewDegrees: number): number
    return math.cos(math.rad(viewDegrees / 2))
end

local function isInView(bot: ServerPlayer, point: vector, look: vector): boolean
    local skill = BotSkill.current()
    return isInViewFrom(bot.eyePosition, point, look, skill.sightMeters, viewCone(skill.viewDegrees))
end

-- Whether a straight line from the bot's eyes gets to the point with
-- nothing solid in between. Hitting `who` on the way counts.
local function reaches(bot: ServerPlayer, point: vector, slack: number, who: ServerPlayer?): boolean
    local from = bot.eyePosition
    local toward = point - from
    local meters = vector.magnitude(toward)
    if meters < 0.1 then
        return true
    end
    local hit = Physics.raycast(from, toward / meters, { range = meters, ignore = { bot } })
    if hit == nil or hit.distance >= meters - slack then
        return true
    end
    return who ~= nil and hit.entity ~= nil and Players.fromEntity(hit.entity) == who
end

-- Their head, and if that's hidden, their chest: someone half behind
-- a crate is still seen.
local function seesPerson(bot: ServerPlayer, other: ServerPlayer, take: () -> boolean): boolean
    if not take() then
        return false
    end
    if reaches(bot, other.eyePosition, PERSON_SLACK, other) then
        return true
    end
    return take() and reaches(bot, other.eyePosition - CHEST_BELOW_EYES, PERSON_SLACK, other)
end

local function flatSpeed(velocity: vector): number
    return vector.magnitude(vector.create(velocity.x, 0, velocity.z))
end

-- Whether what they hold is a body nobody has searched yet: the carry
-- tool drags a body by its handle (player.bodyAnchor).
local function isDraggingUnsearchedBody(other: ServerPlayer): boolean
    local held = other.held
    for _, dead in Players.all() do
        if dead.bodyAnchor ~= nil and dead.bodyAnchor == held and not dead.isAlive then
            return BotRound.foundRoleOf(dead.matchId) == nil
        end
    end
    return false
end

local function note(mind: Mind, other: ServerPlayer, now: number)
    mind.inView[other.matchId] = true
    local held = other.activeWeapon
    local name = if held then held.name else ""
    local sighting = mind.sightings[other.matchId]
    if not sighting then
        sighting = { at = now, position = other.position, looks = "", isMoving = false }
        mind.sightings[other.matchId] = sighting
    end
    sighting.at = now
    sighting.position = other.position
    sighting.looks = if name ~= "" then BotSenses.looksOf(name) else ""
    sighting.isMoving = flatSpeed(other.velocity) > RUN_SPEED
    if isTraitorGear(name) then
        BotEvidence.sawTraitorGear(mind, other.matchId)
    end
    if other.held and isDraggingUnsearchedBody(other) then
        BotEvidence.sawDragging(mind, other.matchId)
    end
end

local candidates: { ServerPlayer } = {}
local distances: { [ServerPlayer]: number } = {}

local function closerFirst(first: ServerPlayer, second: ServerPlayer): boolean
    return distances[first] < distances[second]
end

-- Everyone in view, the one it's fighting first, then closest first.
-- Where everyone stands, read once for all the bots that look in the
-- same moment.
type Placed = { player: ServerPlayer, matchId: string, eyes: vector, position: vector }
local placed: { Placed } = {}
local placedAt = -1

local function placedPeople(people: { ServerPlayer }, now: number): { Placed }
    if placedAt == now then
        return placed
    end
    placedAt = now
    table.clear(placed)
    for _, person in people do
        table.insert(placed, { player = person, matchId = person.matchId, eyes = person.eyePosition, position = person.position })
    end
    return placed
end


local function gatherInView(mind: Mind, bot: ServerPlayer, people: { ServerPlayer }, look: vector, now: number)
    table.clear(candidates)
    table.clear(distances)
    local skill = BotSkill.current()
    local cone = viewCone(skill.viewDegrees)
    local eyes, feet = bot.eyePosition, bot.position
    for _, other in placedPeople(people, now) do
        if other.player ~= bot and isInViewFrom(eyes, other.eyes, look, skill.sightMeters, cone) then
            table.insert(candidates, other.player)
            local meters = vector.magnitude(other.position - feet)
            distances[other.player] = if other.matchId == mind.target then -1 else meters
        end
    end
    table.sort(candidates, closerFirst)
end

local function lookAtPeople(mind: Mind, bot: ServerPlayer, people: { ServerPlayer }, now: number)
    table.clear(mind.inView)
    local look = vector.normalize(bot.lookDirection)
    gatherInView(mind, bot, people, look, now)
    local spent = 0
    local function take(): boolean
        spent += 1
        return spent <= LOOK_RAYS and takeRay()
    end
    for _, other in candidates do
        if spent >= LOOK_RAYS then
            break
        end
        if seesPerson(bot, other, take) then
            note(mind, other, now)
        end
    end
    mind.lookedAt = now
end

-- Whether the bot sees someone right now: on its latest look, or, for
-- something sudden, a fresh check (at most every RECHECK_SECONDS).
local function seesNow(mind: Mind, bot: ServerPlayer, other: ServerPlayer, now: number): boolean
    if mind.inView[other.matchId] and now - mind.lookedAt < LOOK_COUNTS_SECONDS then
        return true
    end
    local checked = mind.checkedAt[other.matchId]
    if checked and now - checked < RECHECK_SECONDS then
        return false
    end
    mind.checkedAt[other.matchId] = now
    if not isInView(bot, other.eyePosition, vector.normalize(bot.lookDirection)) then
        return false
    end
    if seesPerson(bot, other, borrowRay) then
        note(mind, other, now)
        return true
    end
    return false
end

-- ============================================================
-- 4. Bodies and things lying around
-- ============================================================

-- Everyone who died this round, by matchId, in order.
local dead: { string } = {}

function BotSenses.bodySpot(player: ServerPlayer): vector
    local anchor = player.bodyAnchor
    return if anchor then anchor.position else player.position - BODY_BELOW_MIDDLE
end

local function discoverBody(mind: Mind, matchId: string, spot: vector, now: number)
    local body: BotMind.KnownBody = {
        matchId = matchId,
        position = spot,
        seenAt = now,
        isFound = BotRound.foundRoleOf(matchId) ~= nil,
        foundBy = nil,
    }
    mind.bodies[matchId] = body
    BotEvidence.sawBody(mind, body, now)
end

-- One body a look, at most: the first unknown one in view.
local function lookForBodies(mind: Mind, bot: ServerPlayer, now: number)
    local look = vector.normalize(bot.lookDirection)
    for _, matchId in dead do
        local player = if mind.bodies[matchId] then nil else Players.get(matchId)
        if not player or player.isAlive then
            continue
        end
        local spot = BotSenses.bodySpot(player)
        if not isInView(bot, spot, look) then
            continue
        end
        if takeRay() and reaches(bot, spot + ABOVE_THE_FLOOR, BODY_SLACK, nil) then
            discoverBody(mind, matchId, spot, now)
        end
        return
    end
end

-- The closest gun or ammo box in view it doesn't know of yet, checked
-- with one ray. It remembers what it found until someone takes it.
-- Every gun and ammo box lying about, and where, gathered once for
-- all the bots that look in the same moment.
type LyingPickup = { id: number, position: vector }
local lying: { LyingPickup } = {}
local lyingIds: { [number]: boolean } = {}
local lyingAt = -1

local function lyingPickups(now: number): { LyingPickup }
    if lyingAt == now then
        return lying
    end
    lyingAt = now
    table.clear(lying)
    table.clear(lyingIds)
    for _, pickup in Entities.withTag(PICKUP_TAG) do
        table.insert(lying, { id = pickup.id, position = pickup.position })
        lyingIds[pickup.id] = true
    end
    return lying
end

-- Whether a gun or ammo box is still lying about, as of this moment.
function BotSenses.isLying(id: number, now: number): boolean
    lyingPickups(now)
    return lyingIds[id] == true
end

local function lookForPickups(mind: Mind, bot: ServerPlayer, now: number)
    local look = vector.normalize(bot.lookDirection)
    local eyes = bot.eyePosition
    local nearest: LyingPickup? = nil
    local nearestMeters = math.huge
    local skill = BotSkill.current()
    local cone = viewCone(skill.viewDegrees)
    for _, pickup in lyingPickups(now) do
        local meters = vector.magnitude(pickup.position - eyes)
        if meters < nearestMeters and not mind.pickups[pickup.id] and isInViewFrom(eyes, pickup.position, look, skill.sightMeters, cone) then
            nearest, nearestMeters = pickup, meters
        end
    end
    if nearest and takeRay() and reaches(bot, nearest.position + ABOVE_THE_FLOOR, PICKUP_SLACK, nil) then
        mind.pickups[nearest.id] = nearest.position
    end
end

-- Everyone who died this round goes on the list of bodies to look
-- out for.
function BotSenses.noteDeath(matchId: string)
    if BotRound.isPlaying() then
        table.insert(dead, matchId)
    end
end

Messages.listen("traitor:phase", function()
    table.clear(dead)
end)

-- The marks a bot comes to see (server/evidence.luau decides when),
-- and forgets once they're gone.
Messages.listen("traitor:evidence_seen", function(data: any)
    local mind = if type(data) == "table" then BotMind.get(data.player) else nil
    if mind then
        mind.evidence[data.id] = { kind = data.kind, position = vector.create(data.x, data.y, data.z) }
    end
end)

Messages.listen("traitor:evidence_removed", function(data: any)
    for _, mind in BotMind.all() do
        mind.evidence[data.id] = nil
    end
end)

-- Someone starting to wipe up blood, seen by the bots who have them
-- in view right then.
Messages.listen("traitor:wiping", function(data: any)
    if type(data) ~= "table" or type(data.player) ~= "string" then
        return
    end
    for _, mind in BotMind.all() do
        if mind.inView[data.player] and mind.matchId ~= data.player then
            BotEvidence.sawCleaning(mind, data.player)
        end
    end
end)

-- A searched body is shown to everyone, with where it lies.
Messages.listen("traitor:body_found", function(data: any)
    local player = Players.get(data.matchId)
    if not player then
        return
    end
    local spot = BotSenses.bodySpot(player)
    for _, mind in BotMind.all() do
        local body = mind.bodies[data.matchId]
        if body then
            body.isFound = true
            body.foundBy = data.finder
        else
            mind.bodies[data.matchId] = { matchId = data.matchId, position = spot, seenAt = Timers.now(), isFound = true, foundBy = data.finder }
        end
    end
end)

-- ============================================================
-- 5. One look
-- ============================================================

function BotSenses.look(mind: Mind, bot: ServerPlayer, people: { ServerPlayer }, now: number)
    lookAtPeople(mind, bot, people, now)
    lookForBodies(mind, bot, now)
    lookForPickups(mind, bot, now)
end

BotSenses.seesNow = seesNow
BotSenses.discoverBody = discoverBody
BotSenses.note = note
BotSenses.borrowRay = borrowRay

-- Whether the bot can see someone whichever way it faces, as when it
-- turns to where a shot came from.
function BotSenses.seesAround(bot: ServerPlayer, other: ServerPlayer): boolean
    local isClose = vector.magnitude(other.position - bot.position) <= BotSkill.current().sightMeters
    return isClose and seesPerson(bot, other, borrowRay)
end

return BotSenses
