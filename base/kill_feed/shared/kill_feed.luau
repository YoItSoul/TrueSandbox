--!strict

-- ============================================================
-- Kill feed: what both sides share
-- ============================================================
-- The server tells everyone who died, who (if anyone) did it, and
-- with what. `killer` and `weapon` are "" when there's nothing to
-- name, like a fall. The matchIds let each player's game show the
-- names its own way; `killerId` is "" when the killer isn't a
-- player (a character a mod runs) or there's none.
-- ============================================================

local Killed: EventDescriptor<{
    victimId: string,
    victim: string,
    killerId: string,
    killer: string,
    weapon: string,
    headshot: boolean,
}> = Net.define("kill_feed_killed", {
    victimId = "string",
    victim = "string",
    killerId = "string",
    killer = "string",
    weapon = "string",
    headshot = "boolean",
})

return table.freeze({ Killed = Killed })
