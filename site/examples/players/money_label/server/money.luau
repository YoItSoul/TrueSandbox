--!strict

-- Everyone gets $250, and only they can see how much they have.
local function giveStartingMoney(player: ServerPlayer)
    player:setValue("money", 250, { visibleTo = "owner" })
end

-- Everyone here now, and everyone who joins later.
Players.each(giveStartingMoney)
