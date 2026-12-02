--!strict

local Plan = require("./modules/plan")

type Plan = Plan.Plan

-- ============================================================
-- 1. Sizes
-- ============================================================
-- Rooms are 4 by 4 meters with 3 meter walls, built from
-- building_blocks pieces. A doorway is 1 meter wide and starts 2
-- meters along its wall. Every piece is frozen and tagged "map" and
-- "drill_house", so a new plan can clear the old one away.

local CELL = 4
local FLOOR_TOP = 0.025
local WALL_MIDDLE = FLOOR_TOP + 3 / 2
local DOOR_GAP = 1
local DOOR_ALONG = 2
local PIECE_TAG = "drill_house"
local FROZEN = table.freeze({ frozen = true, tags = { "map", PIECE_TAG } } :: EntitySpawnOptions)
local EAST = vector.create(1, 0, 0)
local SOUTH = vector.create(0, 0, 1)

local function put(model: string, position: vector, rotation: vector?)
    local piece = Entities.spawn(model, position, FROZEN)
    if rotation then
        piece.rotation = rotation
    end
end

-- Which door hangs in each doorway: Base's doors unless a game mode
-- posts "drill:setup" { door = "my_doors:door" }. It's a door about
-- 1 meter wide and 2 tall, with its middle 1 meter up. A kind that
-- can't be spawned is named in the log, and the house uses Base's.
local DEFAULT_DOOR = "doors:door"
local settings = { door = DEFAULT_DOOR }

local function putDoor(position: vector, rotation: vector)
    if settings.door ~= DEFAULT_DOOR and pcall(put, settings.door, position, rotation) then
        return
    end
    if settings.door ~= DEFAULT_DOOR then
        Log.warn(`Drill House can't spawn the door "{settings.door}", so it uses {DEFAULT_DOOR}.`)
        settings.door = DEFAULT_DOOR
    end
    put(DEFAULT_DOOR, position, rotation)
end

-- ============================================================
-- 2. Walls and doors
-- ============================================================
-- A wall runs 4 meters from `from` along `along`. With a door, it's
-- a 2 meter wall, a 1 meter doorway with a strip over it, and a 1
-- meter filler.

local function buildWall(from: vector, along: vector, hasDoor: boolean)
    local yaw = if along.x ~= 0 then 0 else 90
    local turned = vector.create(0, yaw, 0)
    local standing = vector.create(90, yaw, 0)
    local function at(meters: number, height: number): vector
        local spot = from + along * meters
        return vector.create(spot.x, height, spot.z)
    end
    if not hasDoor then
        put("building_blocks:wall_4x3m", at(CELL / 2, WALL_MIDDLE), turned)
        return
    end
    put("building_blocks:wall_2x3m", at(1, WALL_MIDDLE), turned)
    put("building_blocks:plate_1x2m", at(3.5, FLOOR_TOP + 1), standing)
    put("building_blocks:plate_1x1m", at(3.5, FLOOR_TOP + 2.5), standing)
    put("building_blocks:plate_1x1m", at(DOOR_ALONG + DOOR_GAP / 2, FLOOR_TOP + 2.55), standing)
    putDoor(at(DOOR_ALONG + DOOR_GAP / 2, FLOOR_TOP + 1.03), turned)
end

-- ============================================================
-- 3. Building a plan
-- ============================================================
-- The house is centered on the origin, with the front wall on the
-- south side and a strip of floor outside it to start on.

type Corner = { west: number, north: number }

local function cornerOf(plan: Plan): Corner
    return { west = -plan.columns * CELL / 2, north = -plan.rows * CELL / 2 }
end

local function buildFloor(plan: Plan, corner: Corner)
    for column = 1, plan.columns do
        local x = corner.west + (column - 0.5) * CELL
        for row = 1, plan.rows + 1 do
            put("building_blocks:plate_4x4m", vector.create(x, 0, corner.north + (row - 0.5) * CELL))
        end
    end
end

local function buildRowsOfWalls(plan: Plan, corner: Corner)
    for line = 0, plan.rows do
        for column = 1, plan.columns do
            local from = vector.create(corner.west + (column - 1) * CELL, 0, corner.north + line * CELL)
            local isFront = line == plan.rows and column == plan.front
            local isInside = line > 0 and line < plan.rows
            buildWall(from, EAST, isFront or (isInside and plan.doors[`h:{column}:{line}`] == true))
        end
    end
end

local function buildColumnsOfWalls(plan: Plan, corner: Corner)
    for line = 0, plan.columns do
        for row = 1, plan.rows do
            local from = vector.create(corner.west + line * CELL, 0, corner.north + (row - 1) * CELL)
            local isInside = line > 0 and line < plan.columns
            buildWall(from, SOUTH, isInside and plan.doors[`v:{line}:{row}`] == true)
        end
    end
end

type Spot = { x: number, y: number, z: number, facing: number }

local function spotsIn(plan: Plan, corner: Corner): { Spot }
    local spots: { Spot } = {}
    for column = 1, plan.columns do
        for row = 1, plan.rows do
            local x = corner.west + (column - 0.5) * CELL
            local z = corner.north + (row - 0.5) * CELL
            for _, offset in { -1, 1 } do
                table.insert(spots, { x = x + offset, y = 1, z = z + offset, facing = plan.facings[#spots + 1] })
            end
        end
    end
    return spots
end

-- ============================================================
-- 4. Building a house on request
-- ============================================================
-- The map builds the house for seed 1 when it loads. Any mod can
-- ask for another with "drill:build" { seed }. We clear the old
-- one, build the plan that seed draws, work out the walkable
-- ground again, and answer with "drill:house": the seed it built,
-- where players start, and where people may stand. A new door kind
-- from "drill:setup" builds the same house again with it.
--
-- The walkable ground is worked out in the background, so laying a
-- house out mid-round never holds up the game, and the answer waits
-- for Events.NavigationRebuilt: bots only go in once routes know
-- the new rooms. Each rebuild fires the event once, so we count
-- ours, and only the newest house is answered.

-- The old pieces are only gone after this frame, so the walkable
-- ground is worked out a moment later.
local NAVIGATION_DELAY = 0.1

local builtSeed = 1
local rebuildsPending = 0
local answer: JsonValue? = nil

Events.NavigationRebuilt:connect(function()
    rebuildsPending = math.max(0, rebuildsPending - 1)
    if rebuildsPending == 0 and answer ~= nil then
        Messages.post("drill:house", answer)
        answer = nil
    end
end)

local function build(seed: number)
    builtSeed = seed
    for _, piece in Entities.withTag(PIECE_TAG) do
        piece:destroy()
    end
    local plan = Plan.draw(seed)
    local corner = cornerOf(plan)
    buildFloor(plan, corner)
    buildRowsOfWalls(plan, corner)
    buildColumnsOfWalls(plan, corner)
    local frontX = corner.west + (plan.front - 1) * CELL + DOOR_ALONG + DOOR_GAP / 2
    answer = {
        seed = seed,
        start = { x = frontX, y = 1, z = -corner.north + 1.6, facing = 0 },
        spots = spotsIn(plan, corner),
    }
    rebuildsPending += 1
    Timers.after(NAVIGATION_DELAY, function()
        Navigation.rebuild({ background = true })
    end)
end

Messages.listen("drill:build", function(data: any)
    build(tonumber(data.seed) or 1)
end)

Messages.takeSettings("drill:setup", settings, {
    changed = function(names)
        if #names > 0 then
            build(builtSeed)
        end
    end,
})

build(1)
