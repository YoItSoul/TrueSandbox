--!strict

Events.PlayerDied:connect(function(player)
    Log.info(`{player.name} died`)
end)
