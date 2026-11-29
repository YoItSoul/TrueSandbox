--!strict

-- What the Magnet does. The tool gun catches what the player whips
-- and calls Tools.use, which checks they may change it before these
-- run. The things pulled weren't caught, so each one is checked here
-- with entity:allows.

require("../shared/magnet")

type Settings = { read [string]: number | boolean | string }

local function numberIn(settings: Settings, id: string, fallback: number): number
    local value = settings[id]
    return if type(value) == "number" then value else fallback
end

-- Each thing near the object, but not the object itself, and only
-- those the player may change and that aren't frozen.
local function thingsNear(player: ServerPlayer, center: ServerEntity, reach: number): { ServerEntity }
    local near = {}
    for _, thing in Physics.overlapSphere(center.position, reach) do
        if thing.id ~= center.id and not thing.frozen and thing:allows(player) then
            table.insert(near, thing)
        end
    end
    return near
end

-- One push for each thing: toward the object (way = 1) or away
-- from it (way = -1), as fast as the Pull setting.
local function fling(player: ServerPlayer, catch: ToolCatch, settings: Settings, way: number)
    local center = catch.entity
    if not center then
        return
    end
    local pull = numberIn(settings, "pull", 5)
    for _, thing in thingsNear(player, center, numberIn(settings, "reach", 4)) do
        local toward = center.position - thing.position
        if vector.magnitude(toward) > 0 then
            thing:applyImpulse(vector.normalize(toward) * pull * thing.mass * way)
        end
    end
end

Tools.onUse("magnet", function(player, catches, settings)
    fling(player, catches[1], settings, 1)
end)

Tools.onRightUse("magnet", function(player, catch, settings)
    fling(player, catch, settings, -1)
end)
