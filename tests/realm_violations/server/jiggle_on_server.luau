--!strict

Events.PlayerJoined:connect(function(player)
    player:jiggle("Head", { stiffness = 1 })
end)
