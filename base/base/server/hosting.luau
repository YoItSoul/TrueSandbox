--!strict

-- ============================================================
-- Who's hosting
-- ============================================================
-- The host's own game is told it's hosting, in a value only that
-- player sees ("base:hosting"), so the pause menu can say leaving
-- ends the game for everyone else. Nobody else's game is told who
-- hosts, and on a dedicated server nobody is.
-- ============================================================

Players.each(function(player: ServerPlayer)
    if player.isHost then
        player:setValue("base:hosting", true, { visibleTo = "owner" })
    end
end)
