--!strict

-- ============================================================
-- The tool gun: tools that change one thing about an object
-- ============================================================
-- Material, Weight, Physical properties, Keep upright, Light, and
-- Lamp each whip one object and set something about it from your
-- settings. A right click puts it back.
--
-- To put something back, we have to know how it was. The first
-- time a tool changes something, we keep how it was in one of the
-- object's values ("tools_own_mass" and so on). Values come back
-- from a save with the object, so a right click still works after
-- loading one. Putting it back forgets it again.
--
-- Each change, and each putting back, is one step on your undo list:
-- undo sets back exactly what the tool touched (modules/put_back.luau).
--
-- Each tool is defined in shared/tools.luau. This file says what
-- they do, next to server/tools.luau, which runs the tool gun.
-- ============================================================

local Shared = require("../shared/tools")
local PutBack = require("./modules/put_back")

type Chosen = { read [string]: number | boolean | string }

-- ============================================================
-- 1. Remembering how it was
-- ============================================================

local function remember(object: ServerEntity, field: string, value: number)
    local key = `tools_own_{field}`
    if object:getValue(key) == nil then
        object:setValue(key, value)
    end
end

-- How it was, or `fallback` when no tool has changed it.
local function recall(object: ServerEntity, field: string, fallback: number): number
    local key = `tools_own_{field}`
    local value = object:getValue(key, fallback)
    object:removeValue(key)
    return value
end

-- ============================================================
-- 2. Material, Weight, Keep upright
-- ============================================================

local function setLook(object: ServerEntity, chosen: Chosen)
    local look = Shared.LOOKS[chosen.look :: number]
    if look then
        object.material = look.preset
    end
end

-- Taking the look off shows the object as its model made it.
local function clearLook(object: ServerEntity)
    object.material = nil
end

local function setMass(object: ServerEntity, chosen: Chosen)
    remember(object, "mass", object.mass)
    object.mass = chosen.mass :: number
end

local function resetMass(object: ServerEntity)
    object.mass = recall(object, "mass", object.mass)
end

local function setUpright(object: ServerEntity, chosen: Chosen)
    object.upright = chosen.strength :: number
end

local function letFall(object: ServerEntity)
    object.upright = 0
end

-- ============================================================
-- 3. Physical properties
-- ============================================================
-- Air drag slows both moving and spinning.

local function setPhysical(object: ServerEntity, chosen: Chosen)
    remember(object, "friction", object.friction)
    remember(object, "bounce", object.bounce)
    remember(object, "gravity", object.gravityScale)
    remember(object, "drag", object.damping)
    remember(object, "spinDrag", object.spinDamping)
    object.friction = chosen.friction :: number
    object.bounce = chosen.bounce :: number
    object.gravityScale = chosen.gravity :: number
    object.damping = chosen.drag :: number
    object.spinDamping = chosen.drag :: number
end

local function resetPhysical(object: ServerEntity)
    object.friction = recall(object, "friction", object.friction)
    object.bounce = recall(object, "bounce", object.bounce)
    object.gravityScale = recall(object, "gravity", object.gravityScale)
    object.damping = recall(object, "drag", object.damping)
    object.spinDamping = recall(object, "spinDrag", object.spinDamping)
end

-- ============================================================
-- 4. Light and Lamp
-- ============================================================
-- Both set the object's one light, in its own space, so the light
-- moves with it. Light glows all around from just off the spot you
-- whipped; Lamp shines a beam out of that side.

local LIGHT_OFF_SURFACE = 0.1

local function colorOf(chosen: Chosen): Color
    local paint = Shared.PAINT_COLORS[chosen.color :: number] or Shared.PAINT_COLORS[1]
    return Color.new(paint.color.x, paint.color.y, paint.color.z)
end

local function setGlow(object: ServerEntity, catch: ToolCatch, chosen: Chosen)
    object.light = {
        kind = "point",
        color = colorOf(chosen),
        brightness = chosen.brightness :: number,
        range = chosen.range :: number,
        shadows = chosen.shadows :: boolean,
        offset = object:toLocal(catch.point + catch.normal * LIGHT_OFF_SURFACE),
    }
end

local function setBeam(object: ServerEntity, catch: ToolCatch, chosen: Chosen)
    object.light = {
        kind = "spot",
        color = colorOf(chosen),
        brightness = chosen.brightness :: number,
        range = chosen.range :: number,
        angle = chosen.angle :: number,
        shadows = chosen.shadows :: boolean,
        offset = object:toLocal(catch.point + catch.normal * LIGHT_OFF_SURFACE),
        direction = object:toLocalDirection(catch.normal),
    }
end

local function putOut(object: ServerEntity)
    object.light = nil
end

-- ============================================================
-- 5. Connecting them to the tools
-- ============================================================
-- Each tool's use and right click, by its short name. Tools.use has
-- checked the player may change what they whipped, and each aims
-- only at things, so every catch has one.

type Use = (object: ServerEntity, catch: ToolCatch, chosen: Chosen) -> ()

local USES: { [string]: Use } = {
    material = function(object, _, chosen) setLook(object, chosen) end,
    weight = function(object, _, chosen) setMass(object, chosen) end,
    physical = function(object, _, chosen) setPhysical(object, chosen) end,
    keep_upright = function(object, _, chosen) setUpright(object, chosen) end,
    light = setGlow,
    lamp = setBeam,
}

local PUT_BACK: { [string]: (object: ServerEntity) -> () } = {
    material = clearLook,
    weight = resetMass,
    physical = resetPhysical,
    keep_upright = letFall,
    light = putOut,
    lamp = putOut,
}

-- What each tool touches, so undo puts exactly that back.
local OWN_PHYSICAL = { "tools_own_friction", "tools_own_bounce", "tools_own_gravity", "tools_own_drag", "tools_own_spinDrag" }
local TOUCHES: { [string]: PutBack.Touches } = {
    material = { fields = { "material" } },
    weight = { fields = { "mass" }, values = { "tools_own_mass" } },
    physical = { fields = { "friction", "bounce", "gravityScale", "damping", "spinDamping" }, values = OWN_PHYSICAL },
    keep_upright = { fields = { "upright" } },
    light = { fields = { "light" } },
    lamp = { fields = { "light" } },
}

local function titleOf(name: string): string
    local tool = Shared.toolNamed(`tools:{name}`)
    return if tool then tool.title or tool.name else name
end

for name, use in USES do
    Tools.onUse(name, function(player, catches, chosen)
        local catch = catches[1]
        local object = catch.entity
        if object then
            PutBack.change(player, titleOf(name), object, TOUCHES[name], function()
                use(object, catch, chosen)
            end)
        end
    end)
end

for name, putBack in PUT_BACK do
    Tools.onRightUse(name, function(player, catch)
        local object = catch.entity
        if object then
            PutBack.change(player, `{titleOf(name)}: put back`, object, TOUCHES[name], function()
                putBack(object)
            end)
        end
    end)
end
