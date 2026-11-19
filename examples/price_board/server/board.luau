--!strict

-- The board's button only asks. The server checks the player is alive, really standing at the
-- board, and not asking too often, before it hands out a crate.

local Board = require("../shared/board")

local WAIT_SECONDS = 2
local GIVEN_AHEAD = vector.create(0, 1, 1)

-- One wait for each player, on the game's clock, so it's the same at any frame rate. take only
-- starts the wait when it's over, and gives back whether it did.
local giving = Timers.cooldown(WAIT_SECONDS)

Net.listen(Board.TakeCrate, function(sender)
    local isAtBoard = vector.magnitude(sender.eyePosition - Board.POSITION) <= Board.REACH + 1
    if not sender.isAlive or sender.isSpectating or not isAtBoard or not giving:take(sender) then
        return
    end
    Entities.spawn("crates:crate_small", Board.POSITION + GIVEN_AHEAD, { owner = sender })
end)
