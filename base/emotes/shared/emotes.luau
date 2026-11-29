--!strict

export type Emote = { name: string, title: string, clip: string, loops: boolean, help: string }

local EMOTES: { Emote } = {
    { name = "dance", title = "Dance", clip = "ual:Dance_Loop", loops = true, help = "Dance until you move" },
    { name = "cheer", title = "Cheer", clip = "ual:Celebration", loops = false, help = "Cheer" },
    { name = "yes", title = "Yes", clip = "ual:Yes", loops = false, help = "Nod yes" },
    { name = "no", title = "No", clip = "ual:Idle_No_Loop", loops = true, help = "Shake your head no" },
    { name = "surprised", title = "Surprised", clip = "ual:Surprise", loops = false, help = "Look surprised" },
    { name = "foldarms", title = "Fold arms", clip = "ual:Idle_FoldArms_Loop", loops = true, help = "Fold your arms" },
    { name = "talk", title = "Talk", clip = "ual:Idle_Talking_Loop", loops = true, help = "Talk with your hands" },
    { name = "sit", title = "Sit", clip = "ual:GroundSit_Idle_Loop", loops = true, help = "Sit on the ground" },
    { name = "cry", title = "Cry", clip = "ual:Crying", loops = false, help = "Cry" },
    { name = "rock", title = "Rock", clip = "ual:Idle_Rock", loops = false, help = "Throw rock" },
    { name = "paper", title = "Paper", clip = "ual:Idle_Paper", loops = false, help = "Throw paper" },
    { name = "scissors", title = "Scissors", clip = "ual:Idle_Scissors", loops = false, help = "Throw scissors" },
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
