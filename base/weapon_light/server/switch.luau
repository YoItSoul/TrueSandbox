--!strict

local Shared = require("../shared/light")

-- ============================================================
-- Switching
-- ============================================================
-- The server keeps who has their light on, so everyone agrees. Only
-- living players can switch, and no faster than a real switch. The
-- shortest gap is a cooldown on the game's clock, so it's the same at
-- any frame rate.

local SHORTEST_SECONDS = 0.15
local switching = Timers.cooldown(SHORTEST_SECONDS)

Net.listen(Shared.Switch, function(player)
    if not player.isAlive or player.isSpectating or not switching:take(player) then
        return
    end
    player:setValue(Shared.VALUE, player:getValue(Shared.VALUE) ~= true, { visibleTo = "everyone" })
end)

-- A fresh life starts with the light off.
Events.PlayerSpawned:connect(function(player)
    player:setValue(Shared.VALUE, false, { visibleTo = "everyone" })
end)

-- ============================================================
-- Bots at night
-- ============================================================
-- A dark map says so with "map:dark", and then every bot (a
-- character tagged "bot") carries its light on, like any officer
-- would. The value sits on the bot's entity, where players' games
-- can see it.

local isDark = false

local function lightBot(entity: ServerEntity)
    if isDark and entity:hasTag("bot") then
        entity:setValue(Shared.VALUE, true, { visibleTo = "everyone" })
    end
end

Messages.listen("map:dark", function()
    isDark = true
    for _, entity in Entities.withTag("bot") do
        lightBot(entity)
    end
end)

-- Whoever spawned it has tagged it "bot" by now, since the game passes
-- EntitySpawned on a moment later. Another mod may have destroyed it.
Events.EntitySpawned:connect(function(entity)
    if entity:isValid() then
        lightBot(entity)
    end
end)

-- A fallen bot's light goes out with it.
Events.CharacterDied:connect(function(character)
    if character.entity:isValid() and character.entity:hasTag("bot") then
        character.entity:setValue(Shared.VALUE, false, { visibleTo = "everyone" })
    end
end)
