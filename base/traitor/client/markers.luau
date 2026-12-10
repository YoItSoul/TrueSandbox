--!strict

-- ============================================================
-- Traitor: markers over heads
-- ============================================================
-- Traitors see a red "Traitor" over each other, even through walls,
-- so they don't shoot their own. Everyone sees "Inspector" over the
-- inspector, who is known to all, but only when they can see them:
-- within 30 m, in plain view, and sent to this game. Someone the
-- server isn't sending (isOutOfSight) stays where they were last seen,
-- so a tag on them would point at a stale spot, and a tag through a
-- wall would tell traitors where the inspector is.
--
-- Only traitors are told who the traitors are, so a crew member's game
-- has nothing to draw. Each marker is a word on a small dark pill
-- (client/modules/world_tag.luau). The colors change for colour-blind
-- players (client/modules/role_colors.luau); the words stay.

local Shared = require("../shared/traitor")
local WorldTag = require("./modules/world_tag")

local TRAITOR_METERS = 60
local INSPECTOR_METERS = 30
local ABOVE_HEAD = vector.create(0, 2.15, 0)

local allies: { [string]: boolean } = {}
local tags: { [string]: WorldTag.WorldTag } = {}

Net.listen(Shared.Allies, function(data)
    allies = {}
    for _, name in data.names do
        allies[name] = true
    end
end)

Net.listen(Shared.Round, function(data)
    if data.phase ~= Shared.PLAYING then
        allies = {}
    end
end)

local function isInView(player: Player, eye: vector, distance: number): boolean
    if player.isOutOfSight or distance > INSPECTOR_METERS then
        return false
    end
    local head = player.eyePosition
    local gap = vector.magnitude(head - eye)
    if gap < 0.05 then
        return true
    end
    local hit = Physics.raycast(eye, (head - eye) / gap, { range = gap, ignore = { LocalPlayer, player } })
    return hit == nil
end

local function tagFor(matchId: string): WorldTag.WorldTag
    local tag = tags[matchId]
    if not tag then
        tag = WorldTag.new()
        tags[matchId] = tag
    end
    return tag
end

Events.Update:connect(function()
    local eye = if LocalPlayer:isValid() then LocalPlayer.eyePosition else vector.zero
    local seen: { [string]: boolean } = {}
    for _, player in Players.all() do
        local isSelf = LocalPlayer:isValid() and player.matchId == LocalPlayer.matchId
        if isSelf or not player.isAlive then
            continue
        end
        local distance = vector.magnitude(player.position - eye)
        local text, role = "", "traitor"
        if allies[player.name] and distance < TRAITOR_METERS then
            text = "Traitor"
        elseif player:getValue("traitor:inspector") == true and isInView(player, eye, distance) then
            text, role = "Inspector", "inspector"
        end
        local spot = if text ~= "" then Cameras.toScreen(player.position + ABOVE_HEAD) else nil
        if spot then
            local tag = tagFor(player.matchId)
            WorldTag.show(tag, text, role)
            WorldTag.place(tag, spot)
            seen[player.matchId] = true
        end
    end
    for matchId, tag in tags do
        if not seen[matchId] then
            WorldTag.hide(tag)
        end
    end
end)

Events.PlayerLeft:connect(function(player)
    local tag = tags[player.matchId]
    if tag then
        WorldTag.destroy(tag)
        tags[player.matchId] = nil
    end
end)
