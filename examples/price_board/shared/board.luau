--!strict

-- Where the board stands, and the one message its button sends. Both sides read these, so the
-- server checks presses against the same place the board is drawn.

local POSITION = vector.create(0, 1.6, -6)
local REACH = 3

local TakeCrate: EventDescriptor<{}> = Net.define("take_crate", {})

return table.freeze({
    POSITION = POSITION,
    REACH = REACH,
    TakeCrate = TakeCrate,
})
