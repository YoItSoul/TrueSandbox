--!strict

-- ============================================================
-- Sharing: the server's side
-- ============================================================
-- Shares a player's things with another, or stops. Each player's
-- own game sees who they share with, for the scoreboard's menu.
-- ============================================================

local Shared = require("../shared/sharing")

local function shareList(player: ServerPlayer)
    local list = {}
    for _, other in Players.all() do
        if player:isSharingWith(other) then
            table.insert(list, other.matchId)
        end
    end
    player:setValue(Shared.SHARING_WITH, list, { visibleTo = "owner" })
end

Net.listen(Shared.Share, function(player, asked)
    local other = Players.get(asked.matchId)
    if not other or other.matchId == player.matchId or player:isSharingWith(other) == asked.isShared then
        return
    end
    if asked.isShared then
        player:shareWith(other)
    else
        player:stopSharingWith(other)
    end
    shareList(player)
end)

Events.PlayerLeft:connect(function(left)
    for _, player in Players.all() do
        if player.matchId ~= left.matchId and player:isSharingWith(left) then
            player:stopSharingWith(left)
            shareList(player)
        end
    end
end)
