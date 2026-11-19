--!strict

-- ============================================================
-- The tool gun: buoyancy
-- ============================================================
-- Whip an object to set how well it floats (entity.buoyancy), from
-- the tool menu: 0 sinks like a stone, 1 is real (what its own mass
-- and size give it), 2 floats twice as well. Right click puts it
-- back to real.
-- ============================================================

local Shared = require("../../shared/tools")
local PlayerSettings = require("./player_settings")

local MOST_BUOYANCY = 10
local REAL = 1

local buoyancy = PlayerSettings.new(function(): number
    return REAL
end)

-- Never trust a message blindly: the number is kept in its limits.
Net.listen(Shared.BuoyancySettings, function(player, wanted)
    buoyancy.set(player, math.clamp(wanted.buoyancy, 0, MOST_BUOYANCY))
end)

local function setBuoyancy(player: ServerPlayer, object: ServerEntity)
    object.buoyancy = buoyancy.of(player)
end

local function makeReal(_player: ServerPlayer, object: ServerEntity)
    object.buoyancy = REAL
end

return table.freeze({ setBuoyancy = setBuoyancy, makeReal = makeReal })
