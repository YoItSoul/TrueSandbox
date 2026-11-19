--!strict

-- A box in front of spawn where players heal 10 health a second. The zone is shared with every
-- player's game (visibleTo = "everyone") so their HUD can say when they're in it; what's inside
-- is still decided here, on the server.

local CENTER = vector.create(0, 1.5, -7)
local SIZE = vector.create(3, 3, 3)
local HEAL_PER_SECOND = 10

local zone = Zones.add({ position = CENTER, size = SIZE, kinds = { "player" }, tags = { "safe" }, visibleTo = "everyone" })

-- The zone is only physics; a ghost box of glass shows where it is.
local glass = Entities.spawn("building_blocks:cube_3m", CENTER, { frozen = true, ghost = true })
glass.material = "glass"

-- Who's inside, kept from the zone's own signals instead of checking every player each second.
local inside: { [ServerPlayer]: boolean } = {}
zone.entered:connect(function(member)
    if typeof(member) == "ServerPlayer" then
        inside[member] = true
    end
end)
zone.left:connect(function(member)
    if typeof(member) == "ServerPlayer" then
        inside[member] = nil
    end
end)

Timers.every(1, function()
    for player in inside do
        if player:isValid() and player.isAlive then
            player:heal(HEAL_PER_SECOND)
        end
    end
end)
