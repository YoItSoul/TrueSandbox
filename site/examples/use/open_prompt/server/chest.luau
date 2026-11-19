--!strict

-- A chest players can use. Its useText is the word the prompt shows.
local chest = Entities.spawn("wooden_chest", vector.create(-2, 0.6, 2))
chest.usable = true
chest.useText = "Open"

chest.used:connect(function(player)
    Log.info(`{player.name} opened the chest`)
end)
