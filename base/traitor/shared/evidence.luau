--!strict

-- ============================================================
-- Traitor: evidence's messages
-- ============================================================
-- server/evidence.luau keeps the marks; client/evidence.luau shows
-- the prompts for cleaning them up and the inspector's reading of a
-- casing. A player's game hears of a mark only once that player could
-- see the spot, the same moment its mark appears on their screen.
-- ============================================================

-- To one player: a mark they can now see. kind is "blood", "casing",
-- "hole", or "wiped"; gun is a casing's weapon title ("" otherwise); at is when
-- the shot was fired, on the game's clock, for the inspector only (0
-- for everyone else).
local Seen: NetDescriptor<{ id: number, kind: string, position: vector, gun: string, at: number }> =
    Net.define("traitor_evidence_seen", {
        id = "number",
        kind = "string",
        position = "vector",
        gun = "string",
        at = "number",
    })

-- To those who saw it: a mark is gone (cleaned up, or the round ended).
local Gone: NetDescriptor<{ id: number }> = Net.define("traitor_evidence_gone", { id = "number" })

-- To the one wiping: how far along the wipe is, 0 to 1 (0 when they
-- stopped).
local Wiping: NetDescriptor<{ progress: number }> = Net.define("traitor_evidence_wiping", { progress = "number" })

return table.freeze({
    Seen = Seen,
    Gone = Gone,
    Wiping = Wiping,
    -- How close and how straight at a mark someone must look to clean
    -- it up, shared so the prompt and the server agree.
    REACH = 2,
    CONE_DEGREES = 20,
    WIPE_SECONDS = 3,
})
