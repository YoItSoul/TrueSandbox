--!strict

-- ============================================================
-- The tool gun: balloons and thrusters
-- ============================================================
-- Two whip tools leave something behind that keeps working, each a
-- kind of entity (Entities.define), so it comes back from a save:
--
--   - a balloon, tied on with a rope, that keeps pulling up
--   - a thruster, welded on a side, that keeps pushing
--
-- This file is a module (it lives in a subfolder, so the game
-- doesn't run it on its own). server/tools.luau requires it and
-- calls these functions when you whip something.
-- ============================================================

local Shared = require("../../shared/tools")
local KeyBinds = require("./key_binds")

-- ============================================================
-- 1. Numbers you can tune
-- ============================================================

local BALLOON_LIFT = 60 -- How hard each balloon pulls up, in newtons. About 6 kg.
local GRAVITY = 9.8
local UP = vector.create(0, 1, 0)

-- ============================================================
-- 2. Balloons
-- ============================================================
-- A balloon floats just above the object, tied on with a rope, which
-- passes its pull on to whatever it's tied to. It's a kind of entity
-- (Entities.define): each step lifts its own weight plus its lift, a
-- saved value, so a balloon that comes back from a save floats again.
local Balloon = Entities.define("balloon", {
    model = "tool_balloon",
    values = { lift = BALLOON_LIFT },
    onStep = function(floating, deltaSeconds)
        local lift = floating:getValue("lift", BALLOON_LIFT) :: number
        local upward = floating.mass * GRAVITY + lift
        floating:push(vector.create(0, upward * deltaSeconds, 0))
    end,
})

local function tieBalloon(owner: ServerPlayer, object: ServerEntity): ServerEntity
    local floating = Balloon:spawn(object.position + vector.create(0, Shared.BALLOON_STRING, 0), { owner = owner })
    Physics.rope(object, floating, { length = Shared.BALLOON_STRING })
    return floating
end

-- ============================================================
-- 3. Thrusters
-- ============================================================
-- A thruster is a small model welded where you whipped, its nozzle
-- pointing out of the surface. It pushes itself the other way, and
-- the weld passes that on, so a thruster off to one side spins the
-- object like a real one would. Remove it like any other object.
-- A thruster with a key only runs when that key says so (see
-- key_binds.luau); one without a key is always on.
--
-- It's a kind of entity too. Its force, key, and whether it's
-- running are values, so a thruster that comes back from a save
-- pushes again. "running" is one every player's game sees, to light
-- its flame (client/tools.luau, section 6).

-- Binds the thruster's key for its owner. This runs whenever the
-- game hands us a thruster: a new one, one back from a save, or each
-- one in the world when this mod reloads. A thruster whose key you
-- hold (not toggle) starts off, since nobody is holding it yet.
local function bindThruster(thruster: ServerEntity)
    local key = thruster:getValue("key", "")
    local toggles = thruster:getValue("toggles", false)
    if key == "" then
        return
    end
    if not toggles then
        thruster:setValue("running", false, { visibleTo = "everyone" })
    end
    local owner = thruster.owner
    if not owner then
        return
    end
    KeyBinds.bind(owner, key, toggles, function()
        return thruster:isValid()
    end, function(active)
        thruster:setValue("running", active, { visibleTo = "everyone" })
    end)
end

-- Each step a running thruster pushes the way its nozzle doesn't
-- point, right now.
local Thruster = Entities.define("thruster", {
    model = "tool_thruster",
    values = { force = 150, key = "", toggles = false, running = true },
    shown = { "running" },
    onSpawned = bindThruster,
    onStep = function(thruster, deltaSeconds)
        if thruster:getValue("running", false) then
            local force = thruster:getValue("force", 150)
            thruster:push(thruster:toWorldDirection(-UP) * force * deltaSeconds)
        end
    end,
})

-- The model's nozzle points up (+Y), so it's turned to face out of
-- the surface (Shared.facing, which the ghost uses too). The
-- settings are the player's from the tool menu, fitted to the
-- tool's list; they only change thrusters fitted afterwards, so ones
-- already placed keep their key.
local function fitThruster(
    owner: ServerPlayer,
    object: ServerEntity,
    spot: vector,
    normal: vector,
    chosen: { read [string]: number | boolean | string }
): ServerEntity
    local key = chosen.key :: string
    local thruster = Thruster:spawn(spot, {
        owner = owner,
        rotation = Shared.facing(normal),
        values = { force = chosen.force :: number, key = key, toggles = chosen.toggles :: boolean, running = key == "" },
    })
    Physics.weld(object, thruster)
    return thruster
end

return table.freeze({
    tieBalloon = tieBalloon,
    fitThruster = fitThruster,
})
