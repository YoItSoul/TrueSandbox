--!strict

-- ============================================================
-- The tool gun: Face's expressions
-- ============================================================
-- A face here is a few plain numbers, so a mod can read these, make
-- its own, or start from one:
--
--   jaw      how far the mouth opens, from 0 (shut) to 1 (wide)
--   lids     how far the eyelids close, from 0 (open) to 1 (shut),
--            on a body with eyelid bones (eyelid_u_l and the like)
--   eyes     which way the eyes look, in the body's own space (x is
--            its left, y up, z the way it faces), or nil for ahead
--   shapes   shape keys by name, each from 0 to 1, for a body made
--            with them. These use the names most face rigs share
--            (Apple's ARKit set: mouthSmileLeft, eyeBlinkRight, ...);
--            a body without one just skips it.
--
-- Our bodies have a jaw and eyes, and the robot eyelids too, so on
-- them an expression is the mouth, the eyes, and the lids. A body
-- with shape keys gets the whole face. Each is named for what it
-- shows, so they're easy to find.
-- ============================================================

export type Preset = {
    name: string,
    jaw: number,
    lids: number,
    eyes: vector?,
    shapes: { [string]: number }?,
}

local function both(left: string, right: string, weight: number): { [string]: number }
    return { [left] = weight, [right] = weight }
end

local function joined(...: { [string]: number }): { [string]: number }
    local all: { [string]: number } = {}
    for _, part in { ... } do
        for name, weight in part do
            all[name] = weight
        end
    end
    return all
end

local SMILE = both("mouthSmileLeft", "mouthSmileRight", 0.8)
local FROWN = both("mouthFrownLeft", "mouthFrownRight", 0.8)
local BROWS_DOWN = both("browDownLeft", "browDownRight", 0.8)
local BLINK = both("eyeBlinkLeft", "eyeBlinkRight", 1)
local WIDE = both("eyeWideLeft", "eyeWideRight", 1)
local SQUINT = both("eyeSquintLeft", "eyeSquintRight", 0.5)
local PRESS = both("mouthPressLeft", "mouthPressRight", 0.5)

local PRESETS: { Preset } = {
    { name = "Neutral", jaw = 0, lids = 0 },
    { name = "Talking", jaw = 0.3, lids = 0 },
    { name = "Mouth open", jaw = 0.6, lids = 0 },
    { name = "Shouting", jaw = 1, lids = 0, shapes = joined(BROWS_DOWN, both("mouthStretchLeft", "mouthStretchRight", 0.6)) },
    { name = "Surprised", jaw = 0.7, lids = 0, shapes = joined(WIDE, { browInnerUp = 1 }) },
    { name = "Smiling", jaw = 0, lids = 0.1, shapes = joined(SMILE, both("cheekSquintLeft", "cheekSquintRight", 0.4)) },
    { name = "Grinning", jaw = 0.15, lids = 0.15, shapes = joined(both("mouthSmileLeft", "mouthSmileRight", 1), both("cheekSquintLeft", "cheekSquintRight", 0.7)) },
    { name = "Frowning", jaw = 0, lids = 0.1, shapes = joined(FROWN, BROWS_DOWN) },
    { name = "Angry", jaw = 0.1, lids = 0.2, shapes = joined(BROWS_DOWN, both("noseSneerLeft", "noseSneerRight", 0.6), FROWN) },
    { name = "Sad", jaw = 0, lids = 0.25, eyes = vector.create(0, -0.4, 1), shapes = joined(FROWN, { browInnerUp = 0.8 }) },
    {
        name = "Laughing",
        jaw = 0.55,
        lids = 0.35,
        shapes = joined(both("mouthSmileLeft", "mouthSmileRight", 1), both("cheekSquintLeft", "cheekSquintRight", 0.8), SQUINT),
    },
    {
        name = "Scared",
        jaw = 0.35,
        lids = 0,
        shapes = joined(WIDE, { browInnerUp = 1 }, both("browOuterUpLeft", "browOuterUpRight", 0.6), both("mouthStretchLeft", "mouthStretchRight", 0.7)),
    },
    {
        name = "Disgusted",
        jaw = 0.05,
        lids = 0.3,
        shapes = joined(both("noseSneerLeft", "noseSneerRight", 1), both("mouthUpperUpLeft", "mouthUpperUpRight", 0.7), both("browDownLeft", "browDownRight", 0.6)),
    },
    { name = "Worried", jaw = 0.05, lids = 0.1, eyes = vector.create(0, -0.2, 1), shapes = joined({ browInnerUp = 0.9 }, PRESS, both("mouthFrownLeft", "mouthFrownRight", 0.3)) },
    { name = "Confused", jaw = 0.05, lids = 0, eyes = vector.create(0, 0.2, 1), shapes = { browOuterUpLeft = 0.9, browDownRight = 0.5, mouthLeft = 0.4 } },
    { name = "Smirking", jaw = 0, lids = 0.15, shapes = { mouthSmileLeft = 0.7, mouthDimpleLeft = 0.4, cheekSquintLeft = 0.3 } },
    { name = "Thinking", jaw = 0, lids = 0.1, eyes = vector.create(0.6, 0.5, 1), shapes = joined(PRESS, { mouthLeft = 0.3, browInnerUp = 0.3 }) },
    { name = "Determined", jaw = 0, lids = 0.25, shapes = joined(both("browDownLeft", "browDownRight", 0.5), PRESS, SQUINT) },
    { name = "Suspicious", jaw = 0, lids = 0.4, eyes = vector.create(-0.7, 0, 1), shapes = joined(SQUINT, PRESS, { browDownRight = 0.5 }) },
    { name = "Bored", jaw = 0.05, lids = 0.45, eyes = vector.create(0.3, -0.1, 1), shapes = joined(both("eyeBlinkLeft", "eyeBlinkRight", 0.4), { mouthRollLower = 0.3 }) },
    {
        name = "Pained",
        jaw = 0.25,
        lids = 0.6,
        shapes = joined(both("eyeSquintLeft", "eyeSquintRight", 1), { browInnerUp = 0.6 }, both("mouthStretchLeft", "mouthStretchRight", 0.6)),
    },
    { name = "Pouting", jaw = 0, lids = 0.1, shapes = joined({ mouthPucker = 0.8, browInnerUp = 0.4 }, both("mouthFrownLeft", "mouthFrownRight", 0.3)) },
    { name = "Kissing", jaw = 0, lids = 0.6, shapes = joined({ mouthPucker = 1, mouthFunnel = 0.3 }, both("eyeBlinkLeft", "eyeBlinkRight", 0.6)) },
    { name = "Puffed cheeks", jaw = 0, lids = 0, shapes = { cheekPuff = 1, mouthClose = 0.3 } },
    { name = "Tongue out", jaw = 0.35, lids = 0.2, shapes = joined({ tongueOut = 1 }, both("mouthSmileLeft", "mouthSmileRight", 0.3)) },
    { name = "Yawning", jaw = 1, lids = 0.7, shapes = joined(both("eyeBlinkLeft", "eyeBlinkRight", 0.7), { browInnerUp = 0.5 }, both("mouthStretchLeft", "mouthStretchRight", 0.3)) },
    { name = "Sleepy", jaw = 0.05, lids = 0.6, eyes = vector.create(0, -0.3, 1), shapes = both("eyeBlinkLeft", "eyeBlinkRight", 0.6) },
    { name = "Eyes closed", jaw = 0, lids = 1, shapes = BLINK },
    { name = "Winking", jaw = 0, lids = 0, shapes = joined(SMILE, { eyeBlinkLeft = 1 }) },
    { name = "Looking left", jaw = 0, lids = 0, eyes = vector.create(1, 0, 1) },
    { name = "Looking right", jaw = 0, lids = 0, eyes = vector.create(-1, 0, 1) },
    { name = "Looking up", jaw = 0, lids = 0, eyes = vector.create(0, 0.6, 1) },
    { name = "Looking down", jaw = 0, lids = 0.2, eyes = vector.create(0, -0.6, 1) },
}

return table.freeze({ PRESETS = PRESETS })
