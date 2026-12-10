--!strict

-- ============================================================
-- Traitor: evidence where it happens
-- ============================================================
-- During a round, what happens leaves marks on the floor:
--
--   blood    where someone was hurt, and a trail of drops behind
--            them while they're badly hurt
--   casing   where a gun was fired, from that gun
--   hole     where a shot landed on a wall, floor, or thing
--
-- A player's game is told of a mark (and draws it) only once that
-- player could see the spot: close enough, with nothing in the way,
-- so a cheat can't map every fight. Blood and casings are models lying
-- on the floor, and holes are decals; either way each is one thing
-- more players come to see (showTo).
--
-- Only traitors can clean up: press use looking at a casing to pick it up, or
-- press and hold use looking at blood for a few seconds to wipe it away.
-- It leaves nothing behind: the game draws decals unlit and tall enough
-- to paint a door standing over them, so a wiped patch stood out more
-- than the blood did. "traitor:wiping" { player, id, x, y, z } is posted
-- half a second into a wipe, for mods (and bots) that care who was seen
-- cleaning, and "traitor:evidence_added" { id, kind, x, y, z } and
-- "traitor:evidence_removed" { id, kind } as marks come and go, and
-- "traitor:evidence_seen" { player, id, kind, x, y, z } when a bot
-- comes to see one (a bot has no game to be told).
-- Everything is cleared when the round ends.
-- ============================================================

local Shared = require("../shared/traitor")
local Evidence = require("../shared/evidence")
local Roles = require("./modules/roles")
local BodySpots = require("./modules/body_spots")

-- ============================================================
-- 1. Numbers you can change
-- ============================================================
-- Meters, seconds, and counts.

local MOST_MARKS = 300
local SEEN_FROM_METERS = 14
local LOOK_EVERY_SECONDS = 0.5
local RAYS_PER_LOOK = 48
local TRAIL_STEP_METERS = 1.5
local BLEEDING_SECONDS = 20
-- Below this share of their health, a hurt player leaves a trail.
local TRAIL_BELOW_HEALTH = 0.6
local WIPE_METERS = 1
-- A wipe is told about ("traitor:wiping") only once it has gone on
-- this long, so a tap on use never looks like cleaning.
local WIPE_NOTICED_SECONDS = 0.5
local EYES_TO_FLOOR = 3
-- Guns that leave no casing.
local NO_CASING: { [string]: boolean } = { tracker_dart = true }

local HOLE = Color.new(0.06, 0.05, 0.05, 0.95)
local HOLE_RADIUS = 0.025

-- ============================================================
-- 2. The marks
-- ============================================================

type Mark = {
    id: number,
    kind: string,
    position: vector,
    -- Which way the surface faces: up for the floor, out of a wall for
    -- a bullet hole.
    normal: vector,
    radius: number,
    facing: number,
    at: number,
    gun: string,
    -- What people see: blood and casings are models lying on the floor,
    -- the rest marks drawn on surfaces. Only those who saw it get it.
    decal: ServerDecal?,
    model: ServerEntity?,
    seenBy: { [string]: boolean },
}

local marks: { [number]: Mark } = {}
local order: { number } = {}
local nextId = 0
local isPlaying = false

local COLORS: { [string]: Color } = { hole = HOLE }

-- One mark for everyone who comes to see it, seen by nobody at first.
local function decalFor(kind: string, position: vector, normal: vector, radius: number, facing: number): ServerDecal
    return Decals.add({
        shape = "circle",
        position = position,
        normal = normal,
        radius = radius,
        facing = facing,
        color = COLORS[kind],
        viewers = {},
    })
end

-- The splatter nearest in size to the blood: how far its pool reaches
-- in meters, by model size (make_traitor_blood.py's squares, whose
-- pool is about a fifth of the side across from the middle).
local SPLATTERS: { { size: string, reach: number } } = {
    { size = "drop", reach = 0.035 },
    { size = "small", reach = 0.09 },
    { size = "medium", reach = 0.165 },
    { size = "large", reach = 0.26 },
}
local SPLATTER_LOOKS = 3

local function splatterFor(radius: number): string
    local nearest = SPLATTERS[1]
    for _, splatter in SPLATTERS do
        if math.abs(splatter.reach - radius) < math.abs(nearest.reach - radius) then
            nearest = splatter
        end
    end
    return `traitor:blood_{nearest.size}_{math.random(1, SPLATTER_LOOKS)}`
end

-- The casing a gun throws: a shell from a shotgun, a long casing from
-- any other long gun, a short one from the rest (make_traitor_casings.py).
local function casingOf(weapon: ServerWeapon): string
    if string.find(weapon.name, "shotgun") then
        return "traitor:casing_shell"
    end
    return if weapon.slot == "primary" then "traitor:casing_rifle" else "traitor:casing_pistol"
end

-- One model lying on the floor, seen by nobody at first.
local function modelAt(model: string, position: vector, facing: number): ServerEntity
    return Entities.spawn(model, position, { frozen = true, ghost = true, rotation = vector.create(0, facing, 0), viewers = {} })
end

local function show(mark: Mark, viewer: ServerPlayer)
    mark.seenBy[viewer.matchId] = true
    local decal, model = mark.decal, mark.model
    if decal then
        decal:showTo(viewer)
    elseif model and model:isValid() then
        model:showTo(viewer)
    end
    if viewer.isBot then
        -- A bot has no game to tell; its mind hears it here instead.
        local at = mark.position
        Messages.post("traitor:evidence_seen", { player = viewer.matchId, id = mark.id, kind = mark.kind, x = at.x, y = at.y, z = at.z })
    end
    Net.sendTo(Evidence.Seen, viewer, {
        id = mark.id,
        kind = mark.kind,
        position = mark.position,
        gun = mark.gun,
    })
end

local function remove(mark: Mark)
    local decal, model = mark.decal, mark.model
    if decal then
        decal:destroy()
    end
    if model and model:isValid() then
        model:destroy()
    end
    for matchId in mark.seenBy do
        local viewer = Players.get(matchId)
        if viewer then
            Net.sendTo(Evidence.Gone, viewer, { id = mark.id })
        end
    end
    marks[mark.id] = nil
    Messages.post("traitor:evidence_removed", { id = mark.id, kind = mark.kind })
    local index = table.find(order, mark.id)
    if index then
        table.remove(order, index)
    end
end

-- Whether the player could see the spot now: close, with nothing but
-- people in the way.
local function canSee(viewer: ServerPlayer, spot: vector): boolean
    local from = viewer.eyePosition
    local toward = spot - from
    local meters = vector.magnitude(toward)
    if meters > SEEN_FROM_METERS or meters < 0.1 then
        return meters < 0.1
    end
    local hit = Physics.raycast(from, toward / meters, { range = meters, ignore = { viewer } })
    if hit == nil or hit.distance >= meters - 0.3 then
        return true
    end
    return hit.entity ~= nil and Players.fromEntity(hit.entity) ~= nil
end

-- Where to look at a mark from: a hand's breadth off its surface.
local function seenSpot(mark: Mark): vector
    return mark.position + mark.normal * 0.1
end

local function floorUnder(position: vector): vector
    local hit = Physics.raycast(position + vector.create(0, 0.5, 0), vector.create(0, -1, 0), { range = EYES_TO_FLOOR })
    return if hit then hit.point else position
end

local UP = vector.create(0, 1, 0)

-- Lays a mark: on the floor under position, or, given a normal, right
-- where position is, on the surface facing that way.
-- model is what lies there, for blood and casings; other marks are
-- drawn on the surface.
local function add(kind: string, position: vector, radius: number, gun: string, normal: vector?, model: string?): Mark
    if #order >= MOST_MARKS then
        local oldest = marks[order[1]]
        if oldest then
            remove(oldest)
        end
    end
    nextId += 1
    local spot = if normal then position else floorUnder(position)
    local facing = math.random(-180, 180)
    local mark: Mark = {
        id = nextId,
        kind = kind,
        position = spot,
        normal = normal or UP,
        radius = radius,
        facing = facing,
        at = Timers.now(),
        gun = gun,
        decal = if model then nil else decalFor(kind, spot, normal or UP, radius, facing),
        model = if model then modelAt(model, spot, facing) else nil,
        seenBy = {},
    }
    marks[mark.id] = mark
    table.insert(order, mark.id)
    local at = mark.position
    Messages.post("traitor:evidence_added", { id = mark.id, kind = kind, x = at.x, y = at.y, z = at.z })
    for _, viewer in Players.all() do
        if viewer.isAlive and canSee(viewer, seenSpot(mark)) then
            show(mark, viewer)
        end
    end
    return mark
end

local function clearAll()
    for _, id in table.clone(order) do
        local mark = marks[id]
        if mark then
            remove(mark)
        end
    end
end

-- ============================================================
-- 3. What leaves marks
-- ============================================================

-- Who is bleeding, until when, and where their last drop fell.
local bleeding: { [string]: { untilAt: number, last: vector } } = {}

Events.WeaponFired:connect(function(shooter, weapon, hit)
    if not isPlaying or weapon.magazineSize <= 0 or NO_CASING[weapon.name] then
        return
    end
    local look = shooter.lookDirection
    local right = vector.normalize(vector.create(-look.z, 0, look.x) + vector.create(1e-3, 0, 0))
    add("casing", shooter.position + right * (0.4 + math.random() * 0.5), 0, weapon.title, nil, casingOf(weapon))
    -- A hole where the shot landed on something that stays, not a person.
    local isOnPerson = hit ~= nil and hit.entity ~= nil and Players.fromEntity(hit.entity) ~= nil
    if hit and not isOnPerson then
        add("hole", hit.point, HOLE_RADIUS, weapon.title, hit.normal)
    end
end)

Events.PlayerDamaged:connect(function(victim, amount)
    -- Only someone in the round bleeds: not a newcomer the round sets
    -- aside to watch.
    if not isPlaying or amount <= 0 or not Roles.of(victim.matchId) then
        return
    end
    local size = math.clamp(0.12 + amount / 200, 0.12, 0.35)
    add("blood", victim.position, size, "", nil, splatterFor(size))
    bleeding[victim.matchId] = { untilAt = Timers.now() + BLEEDING_SECONDS, last = victim.position }
end)

local function dripTrails(now: number)
    for matchId, bleed in bleeding do
        local player = Players.get(matchId)
        local isHurt = player ~= nil and player.isAlive and player.health < player.maxHealth * TRAIL_BELOW_HEALTH
        if not player or not isHurt or now > bleed.untilAt then
            bleeding[matchId] = nil
        elseif vector.magnitude(player.position - bleed.last) >= TRAIL_STEP_METERS then
            bleed.last = player.position
            add("blood", player.position, 0.08, "", nil, splatterFor(0.08))
        end
    end
end

-- ============================================================
-- 4. Seeing marks
-- ============================================================
-- Every half second, each living player may come to see marks close by
-- that they haven't seen yet, the closest first, within a budget of
-- rays shared by everyone.

-- Looks for one viewer; gives back the rays left.
local function lookFor(viewer: ServerPlayer, rays: number): number
    local eyes = viewer.eyePosition
    for _, id in order do
        local mark = marks[id]
        local isNew = mark ~= nil and mark.seenBy[viewer.matchId] == nil
        if rays <= 0 then
            break
        elseif isNew and vector.magnitude(mark.position - eyes) <= SEEN_FROM_METERS then
            rays -= 1
            if canSee(viewer, seenSpot(mark)) then
                show(mark, viewer)
            end
        end
    end
    return rays
end

local function lookAround()
    local rays = RAYS_PER_LOOK
    for _, viewer in Players.all() do
        if viewer.isAlive and rays > 0 then
            rays = lookFor(viewer, rays)
        end
    end
end

-- ============================================================
-- 5. Cleaning up
-- ============================================================

local cone = math.cos(math.rad(Evidence.CONE_DEGREES))

-- The mark of this kind the player looks at, close enough to reach,
-- among the ones they've seen, and how near the crosshair it is.
local function markInReach(player: ServerPlayer, kind: string): (Mark?, number)
    local eyes = player.eyePosition
    local best: Mark? = nil
    local bestDot = cone
    for _, id in order do
        local mark = marks[id]
        if mark and mark.kind == kind and mark.seenBy[player.matchId] then
            local toward = mark.position - eyes
            local flat = vector.magnitude(vector.create(toward.x, 0, toward.z))
            local dot = vector.dot(vector.normalize(toward), player.lookDirection)
            if flat <= Evidence.REACH and dot >= bestDot then
                best, bestDot = mark, dot
            end
        end
    end
    return best, bestDot
end

-- Only a traitor has anything to hide, so only a traitor cleans up:
-- anyone seen at it is one.
local function canClean(player: ServerPlayer): boolean
    return player.isAlive and Roles.of(player.matchId) == Roles.TRAITOR
end

-- Who pressed use on blood (and nothing else) and still holds it down.
-- Only that press can start a wipe: use held on from taking a gun that
-- lay in the blood, or from opening a door, never does. Nor does a
-- press that searches a body (server/bodies.luau), as the player's game
-- shows the search prompt over the wipe's: blood under a body is wiped
-- once the body is moved off it.
local pressedOnBlood: { [string]: boolean } = {}

Events.PlayerUsed:connect(function(player, used)
    pressedOnBlood[player.matchId] = nil
    if used or not isPlaying or not canClean(player) then
        return
    end
    -- Of a casing and blood, the one nearer the crosshair, as the
    -- player's game offers it (client/evidence.luau).
    local casing, casingDot = markInReach(player, "casing")
    local blood, bloodDot = markInReach(player, "blood")
    if casing and (not blood or casingDot >= bloodDot) then
        remove(casing)
    elseif blood and not BodySpots.isInSight(player) then
        pressedOnBlood[player.matchId] = true
    end
end)

-- Who is wiping, which mark, since when, and whether it's been told.
local wiping: { [string]: { mark: number, since: number, isNoticed: boolean } } = {}

local function stopWiping(player: ServerPlayer)
    if wiping[player.matchId] then
        wiping[player.matchId] = nil
        Net.sendTo(Evidence.Wiping, player, { progress = 0 })
    end
end

local function finishWiping(player: ServerPlayer, mark: Mark)
    local spot = mark.position
    for _, id in table.clone(order) do
        local near = marks[id]
        if near and near.kind == "blood" and vector.magnitude(near.position - spot) <= WIPE_METERS then
            remove(near)
        end
    end
    stopWiping(player)
end

local function keepWiping(player: ServerPlayer, now: number)
    if not player.using then
        pressedOnBlood[player.matchId] = nil
    end
    -- Use held on something else (a door, a gun lying in the blood)
    -- isn't wiping.
    local isPressed = player.using and pressedOnBlood[player.matchId] == true
    local inReach = if isPressed and canClean(player) then markInReach(player, "blood") else nil
    local blood = if inReach and Use.targetOf(player) == nil then inReach else nil
    local job = wiping[player.matchId]
    if not blood then
        stopWiping(player)
        return
    end
    if not job or job.mark ~= blood.id then
        wiping[player.matchId] = { mark = blood.id, since = now, isNoticed = false }
        return
    end
    if not job.isNoticed and now - job.since >= WIPE_NOTICED_SECONDS then
        job.isNoticed = true
        local at = blood.position
        Messages.post("traitor:wiping", { player = player.matchId, id = blood.id, x = at.x, y = at.y, z = at.z })
    end
    local progress = (now - job.since) / Evidence.WIPE_SECONDS
    if progress >= 1 then
        finishWiping(player, blood)
    else
        Net.sendTo(Evidence.Wiping, player, { progress = progress })
    end
end

-- ============================================================
-- 6. The round
-- ============================================================

Messages.listen("traitor:phase", function(data: any)
    isPlaying = data.phase == Shared.PLAYING
    if not isPlaying then
        clearAll()
        table.clear(bleeding)
        table.clear(wiping)
        table.clear(pressedOnBlood)
    end
end)

Events.PlayerLeft:connect(function(player)
    bleeding[player.matchId] = nil
    wiping[player.matchId] = nil
    pressedOnBlood[player.matchId] = nil
end)

local lookedAt = 0
local wipedAt = 0

Events.FixedUpdate:connect(function()
    if not isPlaying then
        return
    end
    local now = Timers.now()
    dripTrails(now)
    if now - lookedAt >= LOOK_EVERY_SECONDS then
        lookedAt = now
        lookAround()
    end
    if now - wipedAt >= 0.25 then
        wipedAt = now
        for _, player in Players.all() do
            keepWiping(player, now)
        end
    end
end)
