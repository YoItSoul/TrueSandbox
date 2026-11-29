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

-- Chat tells one player something with "chat:tell". Without the
-- chat mod nobody hears it, and that's fine.
local function tell(player: ServerPlayer, text: string)
    Messages.post("chat:tell", { matchId = player.matchId, text = text })
end

local LAYER = 5
local FADE = 0.25
local STOPS_ABOVE_SPEED = 0.5

type Emote = { clip: string, loops: boolean, help: string }

local EMOTES: { [string]: Emote } = {
    dance = { clip = "ual:Dance_Loop", loops = true, help = "Dance until you move" },
    cheer = { clip = "ual:Celebration", loops = false, help = "Cheer" },
    yes = { clip = "ual:Yes", loops = false, help = "Nod yes" },
    no = { clip = "ual:Idle_No_Loop", loops = true, help = "Shake your head no" },
    surprised = { clip = "ual:Surprise", loops = false, help = "Look surprised" },
    foldarms = { clip = "ual:Idle_FoldArms_Loop", loops = true, help = "Fold your arms" },
    talk = { clip = "ual:Idle_Talking_Loop", loops = true, help = "Talk with your hands" },
    sit = { clip = "ual:GroundSit_Idle_Loop", loops = true, help = "Sit on the ground" },
    cry = { clip = "ual:Crying", loops = false, help = "Cry" },
    rock = { clip = "ual:Idle_Rock", loops = false, help = "Throw rock" },
    paper = { clip = "ual:Idle_Paper", loops = false, help = "Throw paper" },
    scissors = { clip = "ual:Idle_Scissors", loops = false, help = "Throw scissors" },
}

-- Who's emoting, by player, so moving can stop a looping one.
local emoting: { [string]: boolean } = {}

local function stop(player: ServerPlayer)
    if emoting[player.matchId] then
        emoting[player.matchId] = nil
        Animation.stop(player, { layer = LAYER, fade = FADE })
    end
end

local function play(player: ServerPlayer, emote: Emote)
    if not Animation.rigOf(player) then
        tell(player, "Your body can't play emotes.")
        return
    end
    local options: AnimationPlayOptions = { layer = LAYER, loop = emote.loops, fade = FADE }
    local ok, track = pcall(Animation.play, player, emote.clip, options)
    if not ok then
        tell(player, "Emotes need the ual base mod.")
        return
    end
    emoting[player.matchId] = true
    if not emote.loops then
        track.ended:connect(function()
            stop(player)
        end)
    end
end

for name, emote in EMOTES do
    Console.command(name, { help = emote.help }, function(caller)
        if caller and caller.isAlive then
            play(caller, emote)
        end
    end)
end

Console.command("stopemote", { help = "Stop your emote" }, function(caller)
    if caller then
        stop(caller)
    end
end)

Console.command("emotes", { help = "List the emotes" }, function(caller)
    local names = {}
    for name in EMOTES do
        table.insert(names, `/{name}`)
    end
    table.sort(names)
    if caller then
        tell(caller, `Emotes: {table.concat(names, ", ")}, and /stopemote.`)
    end
end)

Events.FixedUpdate:connect(function()
    for matchId in emoting do
        local player = Players.get(matchId)
        if not player or not player.isAlive or vector.magnitude(player.velocity) > STOPS_ABOVE_SPEED then
            if player then
                stop(player :: ServerPlayer)
            else
                emoting[matchId] = nil
            end
        end
    end
end)

Events.PlayerLeft:connect(function(player)
    emoting[player.matchId] = nil
end)
