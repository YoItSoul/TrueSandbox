--!strict

-- Press use (E) on a loose object to pick it up, and again to throw it where you look.
Events.PlayerUsed:connect(function(player)
    if player.held then
        player:throw({ speed = 25 })
        return
    end
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, { range = 4, ignore = { player } })
    if hit and hit.entity then
        player:grab(hit.entity, { distance = 1.5 })
    end
end)
