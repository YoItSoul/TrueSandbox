--!strict

-- ============================================================
-- Doors: what both sides share
-- ============================================================
-- Doors open with the game's use key (Use): the server works out
-- which door you mean from where you look, so a cheating client
-- can't open a door across the map.

-- The server tells only you: the handle you tried is locked, and
-- picking it has started for as long as you keep holding use. endsAt
-- is when it opens if you do, on the game's clock (Timers.now()).
local Locked: EventDescriptor<{ endsAt: number }> = Net.define("doors_locked", { endsAt = "number" })
-- Picking stopped: `picked` is true when the lock is open, false when
-- you let go or looked away.
local PickEnded: EventDescriptor<{ picked: boolean }> =
    Net.define("doors_pick_ended", { picked = "boolean" })

return table.freeze({
    Locked = Locked,
    PickEnded = PickEnded,
    MODEL = "doors:door",
    PICK_SECONDS = 4, -- How long you keep holding use to pick a lock.
})
