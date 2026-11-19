--!strict

-- ============================================================
-- The house, and Pip standing at its door
-- ============================================================
-- A 6 by 6 meter room west of spawn on Training Yard, made of the
-- building blocks: walls all round with a door in the east wall,
-- and a roof of nine plates tagged with the roof tag. The camera
-- (client/camera.luau) hides the roof you stand under, and every
-- roof piece touching it, so stepping through the door shows the
-- inside. Pip waits outside the door: walk up and click them to talk.
-- ============================================================

local Iso = require("../shared/iso")

local HOUSE = vector.create(-12, 0, 0)
local FLOOR_TOP = 0.025
local WALL_MIDDLE = FLOOR_TOP + 1.5
local ROOF_HEIGHT = FLOOR_TOP + 3.05
local SIDEWAYS = vector.create(0, 90, 0)
local STILL = table.freeze({ frozen = true } :: EntitySpawnOptions)
local TURNED = table.freeze({ frozen = true, rotation = SIDEWAYS } :: EntitySpawnOptions)
local ROOF = table.freeze({ frozen = true, tags = { Iso.ROOF_TAG } } :: EntitySpawnOptions)
local PIP_LINES = {
    "Hello! The roof comes off when you step inside.",
    "Press Q or E to turn the view around.",
    "The wheel zooms. Try the bumpers on a controller.",
}

local function wall(model: string, x: number, z: number, options: EntitySpawnOptions)
    Entities.spawn(`building_blocks:{model}`, HOUSE + vector.create(x, WALL_MIDDLE, z), options)
end

-- Walls 4 m and 2 m wide stand along x; turned, they stand along z.
-- The east wall (x = 3) leaves a 2 m door in its middle.
local function buildWalls()
    for _, z in { -3, 3 } do
        wall("wall_4x3m", -1, z, STILL)
        wall("wall_2x3m", 2, z, STILL)
    end
    wall("wall_4x3m", -3, -1, TURNED)
    wall("wall_2x3m", -3, 2, TURNED)
    wall("wall_2x3m", 3, -2, TURNED)
    wall("wall_2x3m", 3, 2, TURNED)
end

local function buildRoof()
    for x = -2, 2, 2 do
        for z = -2, 2, 2 do
            Entities.spawn("building_blocks:plate_2x2m", HOUSE + vector.create(x, ROOF_HEIGHT, z), ROOF)
        end
    end
end

buildWalls()
buildRoof()

-- ============================================================
-- Pip, and talking to them through Interactions
-- ============================================================
-- Talking is an interaction like any other: the server offers it to
-- a player looking at Pip from close by and checks it again when they
-- pick it. A click on Pip (client/clicking.luau) only asks.

local pip = Characters.spawn(HOUSE + vector.create(4.5, 1, 1.5), { name = "Pip" })
pip:lookAt(vector.create(0, 1.6, 2))
local saidSoFar = 0

local function tellAboutPip(player: ServerPlayer)
    Net.sendTo(Iso.PipIs, player, { pip = pip.entity, health = pip.health, maxHealth = pip.maxHealth })
end

Events.PlayerJoined:connect(tellAboutPip)

Interactions.add("talk", {
    text = "Talk",
    on = "people",
    anyone = true,
    reach = 4,
    canRun = function(_, target)
        return target == pip.entity
    end,
    run = function(player)
        saidSoFar = saidSoFar % #PIP_LINES + 1
        Net.sendTo(Iso.Said, player, { line = PIP_LINES[saidSoFar] })
    end,
})
