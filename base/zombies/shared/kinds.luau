--!strict

-- ============================================================
-- The two zombies, and how they move
-- ============================================================
-- A walker shambles and scratches; a runner sprints and bites. Each
-- moves on the zombie clips from the ual base mod. Animation.defineMoves
-- names those clips once, here in shared code, so every player's game
-- knows what "zombies:walker" means when the server puts it on a
-- zombie (server/modules/zombie.luau). Everyone else keeps their
-- usual walk.
--
-- The spawn menu lists each kind in its NPCs tab. A kind is an entity
-- kind (Entities.define) whose stand-in, a small block, lies where you
-- aimed for a moment; the server swaps it for a zombie at once.

export type Kind = "walker" | "runner"

local KINDS: { Kind } = { "walker", "runner" }

local MENU_NAMES: { [Kind]: string } = {
    walker = "Zombie: walker",
    runner = "Zombie: runner",
}

local STAND_IN = "building_blocks:cube_50cm"

local function eightWays(gait: string): AnimationMoveDirections
    return {
        forward = `ual:Zombie_{gait}_Fwd_Loop`,
        forwardLeft = `ual:Zombie_{gait}_Fwd_L_Loop`,
        left = `ual:Zombie_{gait}_L_Loop`,
        backLeft = `ual:Zombie_{gait}_Bwd_L_Loop`,
        back = `ual:Zombie_{gait}_Bwd_Loop`,
        backRight = `ual:Zombie_{gait}_Bwd_R_Loop`,
        right = `ual:Zombie_{gait}_R_Loop`,
        forwardRight = `ual:Zombie_{gait}_Fwd_R_Loop`,
    }
end

-- A walker walks even when told to run; a runner runs.
local MOVES: { [Kind]: string } = {
    walker = Animation.defineMoves("walker", {
        idle = "ual:Zombie_Idle_Loop",
        walk = eightWays("Walk"),
        run = eightWays("Walk"),
    }),
    runner = Animation.defineMoves("runner", {
        idle = "ual:Zombie_Idle_Loop",
        walk = eightWays("Walk"),
        run = eightWays("Run"),
    }),
}

local function isKind(name: string?): boolean
    return name ~= nil and MENU_NAMES[name :: any] ~= nil
end

-- The menu's tile shows a body a zombie wears: one of the people
-- bodies, or the open
-- mannequin without that mod, rather than a plain cube.
local PICTURES = { "people_bodies:male_adult_01", "bodies:open_mannequin" }

local function picture(): string?
    for _, model in PICTURES do
        local mod = string.match(model, "^([%w_]+):")
        if mod and Mod.isLoaded(mod) then
            return model
        end
    end
    return nil
end

local function listInSpawnMenu()
    local previewModel = picture()
    for _, kind in KINDS do
        Spawnlist.add({ id = kind, category = "NPCs", name = MENU_NAMES[kind], spawns = kind, previewModel = previewModel })
    end
end

return table.freeze({
    KINDS = KINDS,
    MOVES = MOVES,
    STAND_IN = STAND_IN,
    isKind = isKind,
    listInSpawnMenu = listInSpawnMenu,
})
