--!strict

-- ============================================================
-- Traitor: the tracker dart's mark
-- ============================================================
-- After the inspector darts someone, the server sends where that
-- player is twice a second for a minute. A diamond and their name
-- float over them (as "Player 3" in streamer mode, from the game's
-- settings), in the inspector's color. If the server stops sending,
-- the mark fades out within a second.
-- ============================================================

local Gear = require("../shared/gear")
local RoleColors = require("./modules/role_colors")

local FRESH_SECONDS = 0.8
local ABOVE_HEAD = vector.create(0, 2, 0)
local NAME_SHIFT = 20

local label =
    UI.label({ anchor = "top_left", level = "world", text = "", role = "small", visible = false })
local tracked: { position: vector, endsAt: number }? = nil

-- The words and color are set when news comes, not every frame.
Net.listen(Gear.Tracked, function(data)
    tracked = { position = data.position, endsAt = os.clock() + FRESH_SECONDS }
    label.text = `◆ {Players.shownNameOf(data.matchId, data.name)}`
    label.color = RoleColors.forText("inspector")
end)

Events.Update:connect(function()
    local mark = tracked
    local isFresh = mark ~= nil and os.clock() < mark.endsAt
    local spot = if mark and isFresh then Cameras.toScreen(mark.position + ABOVE_HEAD) else nil
    label.visible = spot ~= nil
    if spot then
        label.offset = { x = spot.x - NAME_SHIFT, y = spot.y }
    end
end)
