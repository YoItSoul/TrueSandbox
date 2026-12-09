--!strict

-- ============================================================
-- Traitor: weapons and ammo lying around
-- ============================================================
-- Everyone starts with only a crowbar and their hands (the carry tool). While a round gets ready, guns
-- and boxes of ammo are put around the map: on the map's own weapon
-- and ammo spots when it has them (see modules/pickup_spots.luau),
-- otherwise scattered near the spawn points. Look at one and press use
-- to take it; if you already carry a gun in that slot, you leave it
-- on the ground in its place. Gear (shared/gear.luau) lies there too
-- when its owner dies, and anyone can take it; it never swaps out
-- anything, and you can't carry two of the same. A gun on the ground
-- holds one spare magazine, and an ammo box adds a magazine to each
-- gun you carry.
-- Whoever dies drops their guns, with the ammo left in them. While
-- warming up, whatever has been taken is put back every 30 seconds.
--
-- Change how much with "traitor:setup" { pickupsPerPlayer,
-- leastPickups, ammoPerGun } and the lists below. Weapons whose mods
-- aren't installed are skipped; the licensed tactical weapons are used
-- when they're there. A gun lies on the ground as its still world
-- model (`model` in Weapons.define); one whose model is animated (a
-- rig, which can be held but not spawned as a prop) never lies around.
-- ============================================================

local Shared = require("../shared/traitor")
local Gear = require("../shared/gear")
local PickupSpots = require("./modules/pickup_spots")
local Topics = require("./modules/topics")

-- ============================================================
-- 1. What's on the ground
-- ============================================================

local POOL = {
    -- Licensed tactical weapons, when installed.
    "ak105", "tr15", "mk14", "mkr9", "mx68", "srm12", "herrington", "wk11", "r08",
    -- The base game's own.
    "rifle_basic", "pistol_basic", "odd_shotgun",
}
-- Never dropped or left behind: everyone starts with these.
local KEPT = { odd_crowbar = true, carry = true }
local TAG = "traitor_pickup"
local AMMO_MODEL = "traitor:ammo_box"
-- How far from a spawn point a weapon may lie, in meters.
local SCATTER_METERS = 6
-- While warming up, how often taken guns and ammo are put back.
local RESTOCK_SECONDS = 30
-- A spot counts as taken while anything lies this close to it, and
-- nothing is put out this close to anyone, so a gun never lands
-- inside a person standing on a spawn point and wedges them there.
local SPOT_TAKEN_METERS = 1.5
local CLEAR_OF_PEOPLE_METERS = 1
-- A scattered thing must be in the open: a clear line to it at waist
-- height, and nothing within ROOM_RADIUS of that point.
local WAIST = vector.create(0, 0.5, 0)
local ROOM_RADIUS = 0.3
-- Random spots miss the floor or a clear line to their spawn point:
-- this many tries for each thing scattered, shared between them.
local TRIES_PER_THING = 6
-- How many guns and ammo boxes go out each tick at the round's start.
local JOBS_PER_TICK = 20

-- pickupsPerPlayer, leastPickups, and ammoPerGun, changed with
-- "traitor:setup" (modules/settings.luau).
local settings = require("./modules/settings").values

-- Only weapons with a still model of their own can lie on the ground.
local function groundModelOf(weapon: WeaponDescriptor): string?
    local model = if weapon.model then Models.get(weapon.model) else nil
    return if model and model.kind == "prop" then model.name else nil
end

local function canLieAround(weapon: WeaponDescriptor): boolean
    return groundModelOf(weapon) ~= nil
end

local function available(): { WeaponDescriptor }
    local found: { WeaponDescriptor } = {}
    for _, name in POOL do
        local weapon = Weapons.get(name)
        if weapon and canLieAround(weapon) then
            table.insert(found, weapon)
        end
    end
    return found
end

-- ============================================================
-- 2. Putting things out
-- ============================================================

local points: { Topics.SpawnPoint } = {}

local isWarmingUp = false

Messages.listen(Topics.MapSpawns, function(data: Topics.MapSpawns)
    points = data.points
end)

-- A gun on the ground, with the rounds in it and its spare ammo.
local function leave(weapon: WeaponDescriptor, at: vector, ammo: number?, reserve: number?)
    local model = groundModelOf(weapon)
    if not model then
        return
    end
    local pickup = Entities.spawn(model, at, {
        rotation = vector.create(0, math.random(0, 359), 90),
        tags = { TAG },
        values = {
            ["traitor:weapon"] = weapon.name,
            ["traitor:ammo"] = ammo or weapon.magazineSize,
            ["traitor:reserve"] = reserve or weapon.magazineSize,
        },
    })
    pickup.usable = true
    pickup.useText = `Take the {weapon.title}`
end

local function leaveAmmo(at: vector, facing: number)
    local options: EntitySpawnOptions = { rotation = vector.create(0, facing, 0), tags = { TAG } }
    local ok, box = pcall(Entities.spawn, AMMO_MODEL, at, options)
    if ok then
        box:setValue("traitor:ammo_box", true)
        box.usable = true
        box.useText = "Take the ammo"
    end
end

-- The floor under a spot, or nil when there's none close below it.
local function floorUnder(spot: vector): vector?
    local floor = Physics.raycast(spot + vector.create(0, 0.5, 0), vector.create(0, -1, 0), { range = 3 })
    return if floor and floor.normal.y > 0.7 then floor.point + vector.create(0, 0.1, 0) else nil
end

-- Whether a spot on the floor can be walked to from the spawn point it
-- was scattered round: a clear line between them at waist height. A ray
-- from above can start inside a wall and find the floor beneath it, or
-- land beyond a wall in a room nobody gets into; a gun there is one
-- nobody can pick up. A prop standing on the spot rules it out too.
local function isOpenFrom(origin: vector, floor: vector): boolean
    local from = origin + WAIST
    local toward = floor + WAIST - from
    local meters = vector.magnitude(toward)
    if meters > 0.01 and Physics.raycast(from, toward / meters, { range = meters }) then
        return false
    end
    for _, entity in Physics.overlapSphere(floor + WAIST, ROOM_RADIUS) do
        if not entity:hasTag(TAG) then
            return false
        end
    end
    return true
end

local function isNearSomeone(spot: vector): boolean
    for _, player in Players.all() do
        local apart = player.position - spot
        local isClose = vector.magnitude(vector.create(apart.x, 0, apart.z)) < CLEAR_OF_PEOPLE_METERS
        if isClose and player.isAlive then
            return true
        end
    end
    return false
end

-- Putting everything out at once stalls the round's first tick, so it
-- goes out JOBS_PER_TICK things a tick: a round's worth in a handful of
-- ticks, before anyone has gone anywhere. A new round's start drops
-- whatever the last one hadn't put out.
local jobs: { () -> () } = {}
local nextJob = 1
local jobListener: Connection? = nil

local function dropJobs()
    table.clear(jobs)
    nextJob = 1
end

local function workOnJobs()
    local last = math.min(nextJob + JOBS_PER_TICK - 1, #jobs)
    for index = nextJob, last do
        jobs[index]()
    end
    nextJob = last + 1
    local listener = jobListener
    if nextJob > #jobs and listener then
        dropJobs()
        listener:disconnect()
        jobListener = nil
    end
end

local function queueJob(job: () -> ())
    table.insert(jobs, job)
    jobListener = jobListener or Events.FixedUpdate:connect(workOnJobs)
end

-- A spot on the floor near a random spawn point, clear of everyone,
-- or nil.
local function scatterSpot(): vector?
    if #points == 0 then
        return nil
    end
    local point = points[math.random(1, #points)]
    local angle = math.random() * math.pi * 2
    local reach = math.random() * SCATTER_METERS
    local floor = floorUnder(vector.create(point.x + math.cos(angle) * reach, point.y + 1, point.z + math.sin(angle) * reach))
    local origin = vector.create(point.x, point.y, point.z)
    return if floor and not isNearSomeone(floor) and isOpenFrom(origin, floor) then floor else nil
end

-- Queues count things to put out at random spots near the spawn points,
-- with TRIES_PER_THING tries each between them.
local function scatterNearSpawns(count: number, put: (vector) -> ())
    -- The things share their tries: one that finds a spot at once
    -- leaves more for one that keeps missing.
    local triesLeft = count * TRIES_PER_THING
    for _ = 1, count do
        queueJob(function()
            while triesLeft > 0 do
                triesLeft -= 1
                local spot = scatterSpot()
                if spot then
                    put(spot)
                    return
                end
            end
        end)
    end
end

local function clearPickups()
    for _, pickup in Entities.withTag(TAG) do
        pickup:destroy()
    end
end

-- What a weapon spot asks for: "any", a slot, or one weapon by name.
local function pick(weapons: { WeaponDescriptor }, wanted: string): WeaponDescriptor?
    if wanted ~= "any" then
        local named = Weapons.get(wanted)
        if named and canLieAround(named) then
            return named
        end
        local inSlot: { WeaponDescriptor } = {}
        for _, weapon in weapons do
            if weapon.slot == wanted then
                table.insert(inSlot, weapon)
            end
        end
        if #inSlot > 0 then
            return inSlot[math.random(1, #inSlot)]
        end
    end
    return if #weapons > 0 then weapons[math.random(1, #weapons)] else nil
end

local function putOut()
    clearPickups()
    dropJobs()
    local weapons = available()
    local spots = PickupSpots.all()
    local guns, boxes = 0, 0
    if #spots.weapons > 0 then
        for _, spot in spots.weapons do
            local weapon = pick(weapons, spot.weapon)
            local floor = floorUnder(spot.position)
            if weapon and floor and math.random() * 100 < spot.chance then
                guns += 1
                queueJob(function()
                    leave(weapon, floor)
                end)
            end
        end
    elseif #weapons > 0 then
        guns = math.max(settings.leastPickups, Players.count() * settings.pickupsPerPlayer)
        scatterNearSpawns(guns, function(spot)
            leave(weapons[math.random(1, #weapons)], spot)
        end)
    end
    if #spots.ammo > 0 then
        for _, spot in spots.ammo do
            local floor = floorUnder(spot.position)
            if floor and math.random() * 100 < spot.chance then
                queueJob(function()
                    leaveAmmo(floor, spot.facing)
                end)
                boxes += 1
            end
        end
    else
        boxes = math.ceil(guns * settings.ammoPerGun)
        scatterNearSpawns(boxes, function(spot)
            leaveAmmo(spot, math.random(0, 359))
        end)
    end
end

local function isSpotTaken(at: vector): boolean
    if isNearSomeone(at) then
        return true
    end
    for _, pickup in Entities.withTag(TAG) do
        if vector.magnitude(pickup.position - at) < SPOT_TAKEN_METERS then
            return true
        end
    end
    return false
end

-- A random map spot with nothing on it, on the floor, or nil.
local function freeSpot(spots: { PickupSpots.Spot }): (vector?, PickupSpots.Spot?)
    for _ = 1, 8 do
        local spot = spots[math.random(1, #spots)]
        local floor = floorUnder(spot.position)
        if floor and not isSpotTaken(floor) then
            return floor, spot
        end
    end
    return nil, nil
end

-- How many guns and ammo boxes the warm-up keeps out: about what
-- the map's spots would hold, or what's scattered near the spawns.
local function wantedCounts(spots: PickupSpots.Spots): (number, number)
    local function expected(list: { PickupSpots.Spot }): number
        local total = 0
        for _, spot in list do
            total += spot.chance / 100
        end
        return math.ceil(total)
    end
    local guns = if #spots.weapons > 0 then expected(spots.weapons)
        else math.max(settings.leastPickups, Players.count() * settings.pickupsPerPlayer)
    local boxes = if #spots.ammo > 0 then expected(spots.ammo) else math.ceil(guns * settings.ammoPerGun)
    return guns, boxes
end

-- Puts back as many guns and ammo boxes as have been taken.
local function restock()
    local guns, boxes = 0, 0
    for _, pickup in Entities.withTag(TAG) do
        if pickup:getValue("traitor:ammo_box") == true then
            boxes += 1
        else
            guns += 1
        end
    end
    local weapons = available()
    local spots = PickupSpots.all()
    local wantedGuns, wantedBoxes = wantedCounts(spots)
    for _ = guns + 1, wantedGuns do
        if #spots.weapons > 0 then
            local floor, spot = freeSpot(spots.weapons)
            local weapon = if spot then pick(weapons, spot.weapon) else nil
            if floor and weapon then
                leave(weapon, floor)
            end
        elseif #weapons > 0 then
            scatterNearSpawns(1, function(spot)
                leave(weapons[math.random(1, #weapons)], spot)
            end)
        end
    end
    for _ = boxes + 1, wantedBoxes do
        if #spots.ammo > 0 then
            local floor, spot = freeSpot(spots.ammo)
            if floor and spot then
                leaveAmmo(floor, spot.facing)
            end
        else
            scatterNearSpawns(1, function(spot)
                leaveAmmo(spot, math.random(0, 359))
            end)
        end
    end
end

Messages.listen("traitor:phase", function(data: any)
    isWarmingUp = data.phase == Shared.WARM_UP
    if data.phase == Shared.PREPARING or isWarmingUp then
        putOut()
    elseif data.phase == Shared.WAITING then
        clearPickups()
    end
end)

Timers.every(RESTOCK_SECONDS, function()
    if isWarmingUp then
        restock()
    end
end)

-- The warm-up can start before the map says where its spawns are,
-- or with nobody there yet; fill in as soon as either changes.
Messages.listen("map:spawns", function()
    -- A moment later, so the map's floors are in place.
    Timers.after(0.5, function()
        if isWarmingUp then
            restock()
        end
    end)
end)

Events.PlayerJoined:connect(function()
    -- A moment later, so a map loaded alongside has its floors in place.
    Timers.after(0.5, function()
        if isWarmingUp then
            restock()
        end
    end)
end)

-- ============================================================
-- 3. Taking and dropping
-- ============================================================

local function inFront(player: ServerPlayer): vector
    local ahead = player.lookDirection
    return player.position + vector.create(ahead.x * 0.6, 0.4, ahead.z * 0.6)
end

local function drop(held: ServerWeapon, at: vector)
    local weapon = Weapons.get(held.name)
    if weapon and not KEPT[held.name] then
        leave(weapon, at, held.ammo, held.reserveAmmo)
    end
end

local function numberOn(entity: ServerEntity, key: string, fallback: number): number
    return entity:getValue(key, fallback)
end

local function isGear(name: string): boolean
    return Gear.find(name) ~= nil
end

-- One gun per slot: the one already there is left on the ground, with
-- its ammo. It's put down before it's taken away, since a weapon that's
-- been taken away can't be read any more.
local function dropGunsIn(player: ServerPlayer, slot: WeaponSlot)
    for _, held in player:weaponsIn(slot) do
        if not KEPT[held.name] and not isGear(held.name) then
            drop(held, inFront(player))
            player:removeWeapon(held)
        end
    end
end

local function takeGun(player: ServerPlayer, used: ServerEntity, weapon: WeaponDescriptor)
    local isTakingGear = isGear(weapon.name)
    if isTakingGear and player:hasWeapon(weapon) then
        return
    end
    if not isTakingGear then
        dropGunsIn(player, weapon.slot)
    end
    local given = player:giveWeapon(weapon)
    given.ammo = numberOn(used, "traitor:ammo", weapon.magazineSize)
    given.reserveAmmo = numberOn(used, "traitor:reserve", weapon.magazineSize)
    used:destroy()
end

-- A magazine more for every gun the player carries, up to what each
-- can hold. The box stays if none of them needed any.
local function takeAmmo(player: ServerPlayer, box: ServerEntity)
    local filled = false
    for _, held in player.inventory do
        local weapon = Weapons.get(held.name)
        if weapon and weapon.magazineSize > 0 and held.reserveAmmo < weapon.reserveAmmo then
            held.reserveAmmo = math.min(weapon.reserveAmmo, held.reserveAmmo + weapon.magazineSize)
            filled = true
        end
    end
    if filled then
        box:destroy()
    end
end

Events.PlayerUsed:connect(function(player, used)
    if not used or not used:hasTag(TAG) or not player.isAlive then
        return
    end
    if used:getValue("traitor:ammo_box") == true then
        takeAmmo(player, used)
        return
    end
    local name = used:getValue("traitor:weapon")
    local weapon = if type(name) == "string" then Weapons.get(name) else nil
    if weapon then
        takeGun(player, used, weapon)
    end
end)

Events.PlayerDied:connect(function(player)
    local at = player.position + vector.create(0, 0.5, 0)
    for _, held in player.inventory do
        drop(held, at + vector.create(math.random() - 0.5, 0, math.random() - 0.5))
    end
end)
