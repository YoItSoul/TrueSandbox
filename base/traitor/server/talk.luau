--!strict

-- ============================================================
-- Traitor: who hears whom
-- ============================================================
-- Living players hear each other close by, like real voices. The dead
-- (and anyone watching) hear everyone, but only each other: they can't
-- tip off the living. Traitors have a radio (X, held) that reaches the
-- other traitors and nobody else, and team chat (Y) reaches only the
-- traitors too.
--
-- Chat follows the same rules through Base's chat: the dead are put in
-- the "dead" room, and the traitors on a "traitors" team only the
-- server can see.
-- ============================================================

local Shared = require("../shared/traitor")
local Roles = require("./modules/roles")

Voice.setReach("nearby")

local isPlaying = false
-- Traitors holding the radio key, by user id.
local onRadio: { [string]: boolean } = {}

local function isOut(player: ServerPlayer): boolean
    return not player.isAlive or Roles.of(player.matchId) == nil
end

Events.VoiceHearing:connect(function(hearing)
    if not isPlaying then
        return
    end
    local speaker, listener = hearing.speaker, hearing.listener
    if isOut(speaker) then
        hearing.how = if isOut(listener) then "radio" else "none"
    elseif isOut(listener) then
        hearing.how = "radio"
    elseif onRadio[speaker.matchId] then
        local bothTraitors = Roles.of(speaker.matchId) == Roles.TRAITOR and Roles.of(listener.matchId) == Roles.TRAITOR
        hearing.how = if bothTraitors then "radio" else "none"
    end
end)

Net.listen(Shared.Radio, function(player, data)
    local canTalk = data.on and not player.isSpectating and Roles.of(player.matchId) == Roles.TRAITOR
    onRadio[player.matchId] = if canTalk then true else nil
end)

local function putInRoom(player: ServerPlayer)
    player:setValue("chat:room", if isPlaying and isOut(player) then "dead" else nil)
end

Messages.listen("traitor:phase", function(data: any)
    isPlaying = data.phase == Shared.PLAYING
    onRadio = {}
    for _, player in Players.all() do
        putInRoom(player)
        if data.phase ~= Shared.PLAYING then
            player:setValue("team", nil)
        end
    end
end)

Messages.listen("traitor:roles_dealt", function(data: any)
    for matchId, role in data.roles do
        local player = Players.get(matchId)
        if player and role == Roles.TRAITOR then
            player:setValue("team", "traitors")
        end
    end
end)

Events.PlayerDied:connect(putInRoom)
Events.PlayerJoined:connect(putInRoom)
Events.PlayerLeft:connect(function(player)
    onRadio[player.matchId] = nil
end)
