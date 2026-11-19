--!strict

-- ============================================================
-- Traitor: who wins
-- ============================================================
-- The crew wins when every traitor is dead, or when time runs out. The
-- traitors win when everyone else is dead. Players who leave count as
-- dead. The round ends through "traitor:end_round" { why, winner }, and
-- "traitor:won" { winner, why } tells the rest of the mode and your
-- mods on the server.
-- ============================================================

local Shared = require("../shared/traitor")
local Roles = require("./modules/roles")

local isPlaying = false
local gone: { [string]: boolean } = {}

local function finish(winner: string, why: string)
    if not isPlaying then
        return
    end
    isPlaying = false
    Messages.post("traitor:won", { winner = winner, why = why })
    Messages.post("traitor:end_round", { why = why, winner = winner })
end

local function check()
    if not isPlaying then
        return
    end
    local traitors, others = 0, 0
    for matchId, role in Roles.all() do
        local player = Players.get(matchId)
        if player and player.isAlive and not gone[matchId] then
            if Roles.sideOf(role) == Roles.TRAITOR then
                traitors += 1
            else
                others += 1
            end
        end
    end
    if traitors == 0 then
        finish(Roles.CREW, "The crew found every traitor")
    elseif others == 0 then
        finish(Roles.TRAITOR, "The traitors took over")
    end
end

Messages.listen("traitor:roles_dealt", function()
    isPlaying = true
    gone = {}
    check()
end)

Messages.listen("traitor:phase", function(data: any)
    if data.phase ~= Shared.PLAYING then
        isPlaying = false
    end
end)

Messages.listen("traitor:time_up", function()
    finish(Roles.CREW, "Time ran out: the crew held on")
end)

Events.PlayerDied:connect(function()
    check()
end)

Events.PlayerLeft:connect(function(player)
    gone[player.matchId] = true
    check()
end)
