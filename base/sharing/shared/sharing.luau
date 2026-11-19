--!strict

-- ============================================================
-- Sharing: what both sides share
-- ============================================================
-- What you spawn or make is yours (entity.owner). The hand and
-- the tool gun leave other players' things alone unless their
-- owner shares them (entity:allows). Your game only asks to share
-- or stop sharing with someone; the server keeps the list.
-- ============================================================

-- The matchIds you share with, as a player value only you can see.
local SHARING_WITH = "sharing:with"

local Share: EventDescriptor<{ matchId: string, isShared: boolean }> = Net.define("sharing_share", {
    matchId = "string",
    isShared = "boolean",
})

return table.freeze({
    SHARING_WITH = SHARING_WITH,
    Share = Share,
})
