--!strict

-- ============================================================
-- The hand: what everyone else sees
-- ============================================================
-- client/arms.luau poses your own first-person arms. This file
-- moves your whole body, the one other players see, with clips
-- from the Universal Animation Library (base mod "ual"):
--
--   Picked up, or reaching   -> one hand out, casting
--   Pulled in                -> both hands out, holding
--   Shoving                  -> a one-handed push forward
--   Empty, or hand put away  -> the arm goes back to normal
--
-- `bones` keeps each clip on the arms, so legs keep walking and
-- the head keeps looking where you look. The clips play on their
-- own layer, so the body's other animations keep running under
-- them. The names are the humanoid's, so they fit every body.
-- ============================================================

local LAYER = 4
local FADE = 0.2

local ONE_HAND = { "RightUpperArm" }
local BOTH_HANDS = { "RightUpperArm", "LeftUpperArm" }

type Look = { clip: string, bones: { string } }

local LOOK_FOR_MODE: { [string]: Look? } = {
    reaching = { clip = "ual:Spell_Simple_Idle_Loop", bones = ONE_HAND },
    pickedUp = { clip = "ual:Spell_Simple_Idle_Loop", bones = ONE_HAND },
    pulled = { clip = "ual:Spell_Double_Idle_Loop", bones = BOTH_HANDS },
}

-- A body that isn't humanoid (Animation.rigOf says nil) has no arm
-- for these clips, so it's left alone. Without the ual mod there are
-- no clips at all: say so once in the log, then keep quiet. The hand
-- still works either way; only the body doesn't move.
local hasWarned = false

local function tryPlay(player: ServerPlayer, clip: string, options: AnimationPlayOptions)
    if not Animation.rigOf(player) then
        return
    end
    local ok, problem = pcall(Animation.play, player, clip, options)
    if not ok and not hasWarned then
        hasWarned = true
        Log.warn(`The hand's body animation didn't play (it needs the ual base mod): {problem}`)
    end
end

local shown: { [string]: string } = {}

local function show(player: ServerPlayer, mode: string)
    local look = LOOK_FOR_MODE[mode]
    local clip = if look then look.clip else ""
    if shown[player.matchId] == clip then
        return
    end
    shown[player.matchId] = clip
    if look then
        tryPlay(player, look.clip, { layer = LAYER, loop = true, fade = FADE, bones = look.bones })
    else
        Animation.stop(player, { layer = LAYER, fade = FADE })
    end
end

-- The push plays once, then the arm goes back to whatever the hand
-- is doing by then.
local SHOVE_SECONDS = 0.6

local function shove(player: ServerPlayer, modeAfter: () -> string)
    shown[player.matchId] = "ual:Spell_Simple_Shoot"
    tryPlay(player, "ual:Spell_Simple_Shoot", { layer = LAYER, fade = 0.05, bones = ONE_HAND })
    Timers.after(SHOVE_SECONDS, function()
        if player:isValid() and shown[player.matchId] == "ual:Spell_Simple_Shoot" then
            show(player, modeAfter())
        end
    end)
end

local function forget(player: ServerPlayer)
    shown[player.matchId] = nil
end

return table.freeze({
    show = show,
    shove = shove,
    forget = forget,
})
