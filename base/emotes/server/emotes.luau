--!strict

-- ============================================================
-- Emotes: /dance, /cheer, /yes, and the rest
-- ============================================================
-- Type /dance in chat (or `dance` in the console) and your body,
-- the one everyone else sees, plays the Universal Animation
-- Library's dance (base mod "ual"). /emotes lists them all.
--
-- Some play once and end by themselves. The rest loop until you
-- move, jump, or type /stopemote. Emotes play on their own layer, so
-- they sit on top of the body's other animations and go away
-- without disturbing them.
--
-- Chat runs a line that starts with / as a console command, with
-- the player who typed it, so Console.command is all this needs.
-- ============================================================

local Shared = require("../shared/emotes")

-- Chat tells one player something with "chat:tell". Without the
-- chat mod nobody hears it, and that's fine.
local function tell(player: ServerPlayer, text: string)
    Messages.post("chat:tell", { matchId = player.matchId, text = text })
end

local LAYER = 5
local FADE = 0.25
local STOPS_ABOVE_SPEED = 0.5

-- Who's emoting, by player, so moving can stop a looping one. Only
-- while someone emotes is that looked at each tick (below).
local emoting: { [string]: boolean } = {}
local followEmoting: () -> ()

local function stop(player: ServerPlayer)
    if emoting[player.matchId] then
        emoting[player.matchId] = nil
        Animation.stop(player, { layer = LAYER, blendSeconds = FADE })
    end
end

local function isInPlay(player: ServerPlayer): boolean
    return player.isAlive and not player.isSpectating
end

local function play(player: ServerPlayer, emote: Shared.Emote)
    if not Animation.rigOf(player) then
        tell(player, "Your body can't play emotes.")
        return
    end
    local options: AnimationPlayOptions = { layer = LAYER, looping = emote.looping, blendSeconds = FADE }
    local ok, track = pcall(Animation.play, player, emote.clip, options)
    if not ok then
        tell(player, "Emotes need the ual base mod.")
        return
    end
    emoting[player.matchId] = true
    followEmoting()
    if not emote.looping then
        track.ended:connect(function()
            stop(player)
        end)
    end
end

for _, emote in Shared.EMOTES do
    Console.command(emote.name, { help = emote.help }, function(caller)
        if caller and isInPlay(caller) then
            play(caller, emote)
        end
    end)
end

Net.listen(Shared.Play, function(player, asked)
    local emote = Shared.find(asked.name)
    if emote and isInPlay(player) then
        play(player, emote)
    end
end)

Console.command("stopemote", { help = "Stop your emote" }, function(caller)
    if caller then
        stop(caller)
    end
end)

Console.command("emotes", { help = "List the emotes" }, function(caller)
    local names = {}
    for _, emote in Shared.EMOTES do
        table.insert(names, `/{emote.name}`)
    end
    table.sort(names)
    if caller then
        tell(caller, `Emotes: {table.concat(names, ", ")}, and /stopemote.`)
    end
end)

local tickListener: Connection? = nil

local function everyTick()
    for matchId in emoting do
        local player = Players.get(matchId)
        if not player or not isInPlay(player :: ServerPlayer) or vector.magnitude(player.velocity) > STOPS_ABOVE_SPEED then
            if player then
                stop(player :: ServerPlayer)
            else
                emoting[matchId] = nil
            end
        end
    end
    if next(emoting) == nil and tickListener then
        tickListener:disconnect()
        tickListener = nil
    end
end

function followEmoting()
    if not tickListener then
        tickListener = Events.FixedUpdate:connect(everyTick)
    end
end

Events.PlayerLeft:connect(function(player)
    emoting[player.matchId] = nil
end)
