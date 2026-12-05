--!strict

-- Two crates keyed on your timeline the way clicks of the Timeline
-- tool would key them: the big one rises and turns by 2 seconds and
-- comes down turned further by 4, and the small one slides toward
-- you by 2. Then the timeline shows 1.2 seconds, partway between,
-- and the big crate, keyed last, shows its onion skin: ghosts where
-- it is at the keys either side.
--
-- A message arrives a frame after it's posted, so each step waits
-- a moment for the keys before it to be taken.
local big = Entities.spawn("crates:crate_large", vector.create(-0.9, 0.5, -3), { frozen = true })
local small = Entities.spawn("crates:crate_small", vector.create(1.2, 0.3, -3.4), { frozen = true })

local function key(player: ServerPlayer, thing: ServerEntity, seconds: number)
    Messages.post("tools:timeline", { matchId = player.matchId, action = "key", id = thing.id, seconds = seconds })
end

local STEPS: { (ServerPlayer) -> () } = {
    function(player)
        player:equip(player:giveWeapon("tools:tool_gun"))
        key(player, big, 0)
        key(player, small, 0)
    end,
    function(player)
        big.position += vector.create(0, 1.2, 0)
        big.rotation = vector.create(0, 90, 20)
        small.position += vector.create(-0.6, 0, 1.4)
        key(player, big, 2)
        key(player, small, 2)
    end,
    function(player)
        big.position -= vector.create(0, 1.2, 0)
        big.rotation = vector.create(0, 180, 0)
        key(player, big, 4)
    end,
    function(player)
        Messages.post("tools:timeline", { matchId = player.matchId, action = "seek", seconds = 1.2 })
    end,
}

for index, step in STEPS do
    Timers.after(index * 0.25, function()
        for _, player in Players.all() do
            step(player)
        end
    end)
end
