--!strict

Events.PlayerJoined:connect(function(player)
    Log.info(player.shownName)
end)
