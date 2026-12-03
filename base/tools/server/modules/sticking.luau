--!strict

-- ============================================================
-- The tool gun: Easy weld's move
-- ============================================================
-- Easy weld catches a side of one object, then a spot on another.
-- Before it welds them, the first object turns so the side you
-- caught faces into the second surface, and slides so the spot you
-- caught on it sits on the spot you caught on the second. A crate
-- caught on its bottom and then on a wall ends up stuck to the wall
-- by its bottom.
--
-- This file is a module (it lives in a subfolder, so the game
-- doesn't run it on its own). server/tools.luau requires it.
-- ============================================================

local SIDEWAYS = vector.create(1, 0, 0)
local ACROSS = vector.create(0, 0, 1)

-- Any direction at right angles to `direction`, to turn half a
-- circle about when the side already faces straight away.
local function rightAngleTo(direction: vector): vector
    local across = vector.cross(direction, SIDEWAYS)
    if vector.magnitude(across) < 0.001 then
        across = vector.cross(direction, ACROSS)
    end
    return vector.normalize(across)
end

-- Turns `object` so `from` (a direction in the world) points along
-- `to`, the shortest way round.
local function turnToward(object: ServerEntity, from: vector, to: vector)
    local degrees = math.deg(math.acos(math.clamp(vector.dot(from, to), -1, 1)))
    local axis = vector.cross(from, to)
    if vector.magnitude(axis) > 0.0001 then
        object:turn(vector.normalize(axis), degrees)
    elseif degrees > 90 then
        object:turn(rightAngleTo(from), 180)
    end
end

-- The spot and side are kept in the object's own space while it
-- turns, so they turn with it. It ends at rest, so it doesn't fly
-- off with what it was doing.
local function stickOn(object: ServerEntity, side: ToolCatch, onto: ToolCatch)
    local spot = object:toLocal(side.point)
    local facing = object:toLocalDirection(side.normal)
    turnToward(object, object:toWorldDirection(facing), -onto.normal)
    object.position += onto.point - object:toWorld(spot)
    object.velocity = vector.zero
    object.spin = vector.zero
end

return table.freeze({ stickOn = stickOn })
