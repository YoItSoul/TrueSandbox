--!strict

-- ============================================================
-- Telling you what got you
-- ============================================================
-- When you die, the server sends your game who did it, with what,
-- and the kind of damage, so the "You died" card can say "Bea got
-- you with the Shotgun" or "You fell too far" (client/death.luau).
-- Only you are told; the kill feed tells everyone its own way.
-- ============================================================

local Shared = require("../shared/base")

Events.PlayerDied:connect(function(player, hit)
    local attacker: any = if hit then hit.attacker else nil
    local isSelf = attacker ~= nil and typeof(attacker) ~= "Character" and attacker.matchId == player.matchId
    Net.sendTo(Shared.Died, player, {
        killer = if attacker and not isSelf then attacker.name else "",
        weapon = if hit and hit.weapon then hit.weapon.title else "",
        kind = if hit then hit.kind else "",
        isSelf = isSelf,
    })
end)
