--!strict

-- ============================================================
-- The tool gun: dynamite
-- ============================================================
-- A bundle of sticks you place on what you click, lying flat on its
-- surface: welded to a thing, or held still on the world. Its key
-- lights the fuse (key_binds.luau, like thrusters), and when the fuse
-- has burned it goes off with Damage.explode and is gone. With no key
-- it's lit the moment you place it.
--
-- It's a kind of entity (Entities.define), so its settings are values
-- and it comes back from a save or a paste. "lit" is one every
-- player's game sees, to hiss and throw sparks (client/tools.luau,
-- section 6). A lit stick that comes back from a save starts its fuse
-- over, so it never goes off the moment it's back.
-- ============================================================

local Shared = require("../../shared/tools")
local KeyBinds = require("./key_binds")

-- What a stick's blast looks and sounds like: Base's rocket, its fire
-- sized to the blast's reach (the rocket's own reaches 6 m).
local PRESET = "rocket"
local PRESET_RADIUS = 6
-- How hard the blast throws things, for each point of damage, like
-- the rocket's (60 for 160).
local PUSH_PER_DAMAGE = 0.4

-- When each lit stick was lit, on the game's clock (Timers.now).
local litAt: { [Entity]: number } = {}

local function light(stick: ServerEntity)
    if not stick:isValid() or litAt[stick] then
        return
    end
    litAt[stick] = Timers.now()
    stick:setValue("lit", true, { visibleTo = "everyone" })
end

local function bindStick(stick: ServerEntity)
    if stick:getValue("lit", false) then
        litAt[stick] = Timers.now()
    end
    local key = stick:getValue("key", "")
    local owner = stick.owner
    if key == "" or not owner then
        return
    end
    KeyBinds.bind(owner, key, false, function()
        return stick:isValid()
    end, function(pressed)
        if pressed then
            light(stick)
        end
    end)
end

local function goOff(stick: ServerEntity)
    litAt[stick] = nil
    local damage = stick:getValue("damage", 80)
    local radius = stick:getValue("radius", 5)
    local position = stick.position
    local owner = stick.owner
    stick:destroy()
    Damage.explode({
        preset = PRESET,
        position = position,
        damage = damage,
        radius = radius,
        push = damage * PUSH_PER_DAMAGE,
        effectScale = radius / PRESET_RADIUS,
        owner = owner,
    })
end

local Dynamite = Entities.define("dynamite", {
    model = "tool_dynamite",
    values = { key = "", damage = 80, radius = 5, fuse = 2, lit = false },
    shown = { "lit" },
    onSpawned = bindStick,
    onStep = function(stick)
        local since = litAt[stick]
        if since and Timers.now() - since >= stick:getValue("fuse", 2) then
            goOff(stick)
        end
    end,
    onRemoved = function(stick)
        litAt[stick] = nil
    end,
})

-- Lying flat on the surface: the bundle's up (+Y) out of it
-- (Shared.facing, which the ghost uses too).
local function placeDynamite(owner: ServerPlayer, catch: ToolCatch, chosen: { read [string]: number | boolean | string }): ServerEntity
    local key = chosen.key :: string
    local stick = Dynamite:spawn(catch.point + catch.normal * Shared.DYNAMITE_GAP, {
        owner = owner,
        rotation = Shared.facing(catch.normal),
        frozen = catch.entity == nil,
        values = { key = key, damage = chosen.damage :: number, radius = chosen.radius :: number, fuse = chosen.fuse :: number },
    })
    local object = catch.entity
    if object then
        Physics.weld(object, stick)
    end
    if key == "" then
        light(stick)
    end
    return stick
end

return table.freeze({ placeDynamite = placeDynamite })
