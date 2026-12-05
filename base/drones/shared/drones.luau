--!strict

-- ============================================================
-- Kinds of drone
-- ============================================================
-- Each kind says which models it's built from, where its fans sit on
-- the body, how tough each part is, and how it hunts. Positions are
-- meters from the middle of the body: x right, y up, z back (so the
-- gun, at the front, is at negative z).

export type FlightStyle = "circle" | "stalk" | "dive"

export type FanLayout = {
    model: string,
    offset: vector,
}

export type DroneKind = {
    id: string,
    name: string,
    body: string,
    fans: { FanLayout },
    gun: string,
    gunOffset: vector, -- where the gun's mount meets the body
    muzzle: vector, -- the end of the barrels, measured from the gun's mount
    bodyHealth: number,
    fanHealth: number,
    armor: number, -- the share of body damage the armor stops while every fan is on
    speed: number, -- meters a second
    style: FlightStyle,
    gunDamage: number, -- each minigun round that hits
    missilePods: { vector }?, -- where missiles leave from, left then right
}

-- The models, from tools/drones/build_drones.py: the body, its two fans
-- (Drone 03's are its wing engines), its gun, and where they all sit.
type Model = { body: string, fans: { FanLayout }, gun: string, gunOffset: vector, muzzle: vector }

local function model(number: string, fan: vector, gunOffset: vector, muzzle: vector): Model
    local prefix = `scifi_drones:drone_{number}_`
    return {
        body = prefix .. "body",
        fans = {
            { model = prefix .. "fan_left", offset = vector.create(-fan.x, fan.y, fan.z) },
            { model = prefix .. "fan_right", offset = fan },
        },
        gun = prefix .. "gun",
        gunOffset = gunOffset,
        muzzle = muzzle,
    }
end

local DRONE_01 = model("01", vector.create(0.698, -0.144, -0.044), vector.create(0, -0.266, -0.292), vector.create(0, -0.174, -0.785))
local DRONE_02 = model("02", vector.create(1.03, -0.212, -0.007), vector.create(0, -0.491, -0.433), vector.create(0, -0.412, -0.904))
local DRONE_03 = model("03", vector.create(0.872, -0.432, 0.044), vector.create(0, -0.384, -0.386), vector.create(0, -0.455, -0.984))

type Toughness = { body: number, fans: number, armor: number }

local function makeKind(id: string, name: string, from: Model, toughness: Toughness, style: FlightStyle, speed: number): DroneKind
    return {
        id = id,
        name = name,
        body = from.body,
        fans = from.fans,
        gun = from.gun,
        gunOffset = from.gunOffset,
        muzzle = from.muzzle,
        bodyHealth = toughness.body,
        fanHealth = toughness.fans,
        armor = toughness.armor,
        speed = speed,
        style = style,
        gunDamage = 5,
    }
end

local LIGHT = { body = 300, fans = 100, armor = 0.75 }
local HEAVY = { body = 500, fans = 160, armor = 0.85 }
local FAST = { body = 240, fans = 90, armor = 0.7 }

-- The Raptor fires missiles from under each wing engine.
local raptor = makeKind("raptor", "Drone: Raptor", DRONE_03, FAST, "dive", 18)
raptor.gunDamage = 3 -- it dives close and has missiles too, so each round does less
raptor.missilePods = { vector.create(-0.87, -0.58, -0.2), vector.create(0.87, -0.58, -0.2) }

local KINDS: { DroneKind } = {
    makeKind("circler", "Drone: Circler", DRONE_01, LIGHT, "circle", 9),
    makeKind("stalker", "Drone: Stalker", DRONE_01, LIGHT, "stalk", 7),
    makeKind("diver", "Drone: Diver", DRONE_01, LIGHT, "dive", 16),
    makeKind("warden", "Drone: Warden", DRONE_02, HEAVY, "stalk", 6),
    raptor,
}

-- ============================================================
-- Spawn menu
-- ============================================================
-- Each kind of drone is a kind of entity too (Entities.define), named
-- by its id: "drones:circler", "drones:raptor", and so on. Both sides
-- define them first, then list them in the spawn menu under NPCs, so
-- the menu spawns the kind. The models come from the scifi_drones
-- pack, which is optional: a game without it defines none and leaves
-- the drones out of the menu.

local function isBuildable(kind: DroneKind): boolean
    return Models.get(kind.body) ~= nil
end

local function listInSpawnMenu()
    for _, kind in KINDS do
        if isBuildable(kind) then
            Spawnlist.add({ id = kind.id, category = "NPCs", name = kind.name, spawns = kind.id })
        end
    end
end

-- Values every player's game reads: how fast the fans and the minigun
-- barrels turn, in turns a second (the models mark those parts to spin).
local FAN_SPIN = "fan_spin"
local GUN_SPIN = "gun_spin"

return table.freeze({
    KINDS = KINDS,
    isBuildable = isBuildable,
    listInSpawnMenu = listInSpawnMenu,
    FAN_SPIN = FAN_SPIN,
    GUN_SPIN = GUN_SPIN,
})
