--!strict

-- A gate in front of the pile of crates. It's shut for everyone at first, and opens for each
-- player once they've been in the game for a minute. drawn = false turns off the game's own
-- amber wall, since client/gate_edges.luau draws the gate its own way.
local OPENS_AFTER_SECONDS = 60

local gate = Zones.add({
    position = vector.create(0, 1.5, -3),
    size = vector.create(6, 3, 0.5),
    barrier = true,
    drawn = false,
    tags = { "gate" },
})

Events.PlayerJoined:connect(function(player)
    Timers.after(OPENS_AFTER_SECONDS, function()
        if player:isValid() and gate:isValid() then
            gate:openFor(player)
        end
    end)
end)
