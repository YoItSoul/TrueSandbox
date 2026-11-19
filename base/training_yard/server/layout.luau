--!strict

local FirstView = require("./modules/first_view")

local PLATE = "plate_4x4m"
local PLATE_SIZE = 4
local PLATES_PER_SIDE = 8
local PLATE_HEIGHT = 0
local FLOOR_TOP = 0.025
local FROZEN = table.freeze({ frozen = true, tags = { "map" } } :: EntitySpawnOptions)

local function buildFloor()
    local half = PLATES_PER_SIDE * PLATE_SIZE / 2
    for row = 0, PLATES_PER_SIDE - 1 do
        for column = 0, PLATES_PER_SIDE - 1 do
            local x = column * PLATE_SIZE - half + PLATE_SIZE / 2
            local z = row * PLATE_SIZE - half + PLATE_SIZE / 2
            Entities.spawn(PLATE, vector.create(x, PLATE_HEIGHT, z), FROZEN)
        end
    end
end

local function restingOnFloor(x: number, height: number, z: number): vector
    return vector.create(x, FLOOR_TOP + height / 2, z)
end

local function buildCourse()
    Entities.spawn("ramp_2x1m", restingOnFloor(-6, 1, -6), FROZEN)
    Entities.spawn("cube_1m", restingOnFloor(-6, 1, -8), FROZEN)
    Entities.spawn("cube_25cm", restingOnFloor(-3, 0.25, -4), FROZEN)
    Entities.spawn("cube_50cm", restingOnFloor(-3, 0.5, -5), FROZEN)
    Entities.spawn("cube_75cm", restingOnFloor(-3, 0.75, -6), FROZEN)
    Entities.spawn("cube_1m", restingOnFloor(-3, 1, -7.5), FROZEN)
    Entities.spawn("wall_4x3m", restingOnFloor(4, 3, -10), FROZEN)
    Entities.spawn("cube_2m", restingOnFloor(8, 2, -6), FROZEN)
end

-- A raised pool in the far corner: a ring of 1 m blocks around 5 by 5 m
-- of water (Physics.addWater) 0.9 m deep, and a surface to see it by,
-- spawned as a ghost so things fall through it into the water.
local POOL_CENTER = vector.create(12, 0, 12)
local POOL_INSIDE = 5
local POOL_DEPTH = 0.9

local function buildPool()
    local reach = (POOL_INSIDE + 1) / 2
    for step = -reach, reach do
        for _, offset in { vector.create(step, 0, -reach), vector.create(step, 0, reach) } do
            Entities.spawn("cube_1m", restingOnFloor(POOL_CENTER.x + offset.x, 1, POOL_CENTER.z + offset.z), FROZEN)
        end
    end
    for step = -reach + 1, reach - 1 do
        for _, offset in { vector.create(-reach, 0, step), vector.create(reach, 0, step) } do
            Entities.spawn("cube_1m", restingOnFloor(POOL_CENTER.x + offset.x, 1, POOL_CENTER.z + offset.z), FROZEN)
        end
    end
    local surface = FLOOR_TOP + POOL_DEPTH
    Physics.addWater({
        position = vector.create(POOL_CENTER.x, FLOOR_TOP + POOL_DEPTH / 2, POOL_CENTER.z),
        size = vector.create(POOL_INSIDE, POOL_DEPTH, POOL_INSIDE),
    })
    local sheet = Entities.spawn("pool_surface", vector.create(POOL_CENTER.x, surface, POOL_CENTER.z), {
        frozen = true,
        ghost = true,
        tags = { "map" },
    })
    sheet.material = "water"
end

local function scatterCrates()
    for index = 0, 5 do
        Entities.spawn("crate_small", restingOnFloor(3 + index * 0.8, 0.5, 3))
    end
    Entities.spawn("crate_large", restingOnFloor(6, 1, 6))
    Entities.spawn("crate_large", restingOnFloor(6, 1, 7.2))
    Entities.spawn("crate_small", restingOnFloor(6, 0.5, 6))
end

-- The first thing you see: the free spawn spots (server/spawns.luau)
-- all face this pile in the open middle. A pyramid of small crates,
-- four rows high, with wine bottles standing on top and a rubber ball
-- beside it (when the toys mod is on). Pull one crate out and the
-- bottles fall far enough to smash. Each crate sits a hair apart from
-- its neighbours so the pile starts at rest instead of pushing itself
-- apart.
local FIRST_PILE = FirstView.PILE
local CRATE = 0.5
local CRATE_STEP = CRATE + 0.01
local PILE_ROWS = 4
local BOTTLE_HEIGHT = 0.316
local BOTTLES = { "true:wine_bottle_green", "true:wine_bottle_clear", "true:wine_bottle_orange" }
local BOTTLE_SPACING = 0.15
local BALL = "toys:rubber_ball"
local BALL_SIZE = 0.22
local BALL_FROM_PILE = vector.create(1.6, 0, 1.8)

local function buildFirstPile()
    for row = 0, PILE_ROWS - 1 do
        local count = PILE_ROWS - row
        local lift = vector.create(0, row * CRATE_STEP, 0)
        for column = 0, count - 1 do
            local x = FIRST_PILE.x + (column - (count - 1) / 2) * CRATE_STEP
            Entities.spawn("crate_small", restingOnFloor(x, CRATE, FIRST_PILE.z) + lift)
        end
    end
    local onTop = vector.create(0, PILE_ROWS * CRATE_STEP, 0)
    for index, bottle in BOTTLES do
        local x = FIRST_PILE.x + (index - (#BOTTLES + 1) / 2) * BOTTLE_SPACING
        Entities.spawn(bottle, restingOnFloor(x, BOTTLE_HEIGHT, FIRST_PILE.z) + onTop)
    end
    if Models.get(BALL) then
        local ball = FIRST_PILE + BALL_FROM_PILE
        Entities.spawn(BALL, restingOnFloor(ball.x, BALL_SIZE, ball.z))
    end
end

local function placeProps()
    local props = {
        { name = "true:road_barrier", height = 1.11, x = -8, z = 4 },
        { name = "true:oil_drum", height = 0.93, x = -6, z = 6 },
        { name = "true:oil_drum", height = 0.93, x = -5.3, z = 6.2 },
        { name = "true:plastic_chair", height = 0.88, x = -2, z = 8 },
        { name = "true:round_table", height = 0.75, x = -1, z = 9 },
        { name = "true:cardboard_box", height = 0.34, x = 1, z = 8 },
        { name = "true:wooden_bucket", height = 0.55, x = 0, z = 4 },
        { name = "true:potted_plant", height = 0.27, x = 2, z = 9 },
        { name = "true:old_tyre", height = 0.6, x = -7, z = 9 },
    }
    for _, prop in props do
        Entities.spawn(prop.name, restingOnFloor(prop.x, prop.height, prop.z))
    end
end

buildFloor()
buildCourse()
buildPool()
scatterCrates()
buildFirstPile()
placeProps()
