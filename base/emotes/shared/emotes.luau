--!strict

export type Emote = { name: string, title: string, clip: string, looping: boolean, help: string }

local EMOTES: { Emote } = {
    { name = "dance", title = "Dance", clip = "ual:Dance_Loop", looping = true, help = "Dance until you move" },
    { name = "cheer", title = "Cheer", clip = "ual:Celebration", looping = false, help = "Cheer" },
    { name = "yes", title = "Yes", clip = "ual:Yes", looping = false, help = "Nod yes" },
    { name = "no", title = "No", clip = "ual:Idle_No_Loop", looping = true, help = "Shake your head no" },
    { name = "surprised", title = "Surprised", clip = "ual:Surprise", looping = false, help = "Look surprised" },
    { name = "foldarms", title = "Fold arms", clip = "ual:Idle_FoldArms_Loop", looping = true, help = "Fold your arms" },
    { name = "talk", title = "Talk", clip = "ual:Idle_Talking_Loop", looping = true, help = "Talk with your hands" },
    { name = "sit", title = "Sit", clip = "ual:GroundSit_Idle_Loop", looping = true, help = "Sit on the ground" },
    { name = "cry", title = "Cry", clip = "ual:Crying", looping = false, help = "Cry" },
    { name = "rock", title = "Rock", clip = "ual:Idle_Rock", looping = false, help = "Throw rock" },
    { name = "paper", title = "Paper", clip = "ual:Idle_Paper", looping = false, help = "Throw paper" },
    { name = "scissors", title = "Scissors", clip = "ual:Idle_Scissors", looping = false, help = "Throw scissors" },
}

local Play: EventDescriptor<{ name: string }> = Net.define("emotes_play", { name = "string" })

local function find(name: string): Emote?
    for _, emote in EMOTES do
        if emote.name == name then
            return emote
        end
    end
    return nil
end

return table.freeze({ EMOTES = EMOTES, Play = Play, find = find })
