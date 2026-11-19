--!strict

-- ============================================================
-- Kill feed: telling everyone
-- ============================================================
-- Each time a player dies, everyone hears who died, who did it
-- (a player or a character a mod runs), and with which weapon.
-- ============================================================

local Shared = require("../shared/kill_feed")

Events.PlayerDied:connect(function(player, hit)
    local attacker: any = if hit then hit.attacker else nil
    local isPlayer = attacker ~= nil and typeof(attacker) ~= "Character"
    local isSelf = isPlayer and attacker.matchId == player.matchId
    local killer = if attacker and not isSelf then attacker.name else ""
    local weapon = if hit and hit.weapon then hit.weapon.title else ""
    Net.broadcast(Shared.Killed, {
        victimId = player.matchId,
        victim = player.name,
        killerId = if isPlayer and not isSelf then attacker.matchId else "",
        killer = killer,
        weapon = weapon,
        headshot = hit ~= nil and hit.bodyPart == "head",
    })
end)
