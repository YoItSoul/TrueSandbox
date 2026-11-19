--!strict

-- ============================================================
-- The hand: how the arms look
-- ============================================================
-- The server decides what the hand does (server/hand.luau). This
-- file only changes how your own arms look in first person, so
-- the hand feels like it's doing the work:
--
--   Nothing held               -> a relaxed open hand
--   Picked up with left click  -> a finger gun: index and middle
--                                 finger out, thumb up, with a beam
--                                 from the fingertips to the object
--   Turning it with E          -> the left hand comes up and twists
--                                 along with the object
--   Pulled in with right click -> both hands open and apart
--   Shoving something away     -> the arm pushes forward
--
-- Arms come from an arms pack (like KINEMATION's). Without one,
-- there are no arms to pose and this file quietly does nothing.
-- ============================================================

local HandState = require("./modules/hand_state")

-- ============================================================
-- 1. Poses
-- ============================================================
-- A pose can come from two places, and most poses here use both:
--
--   A shape: a clip from the arms pack, used as a still pose.
--   The arms pack builds "hand_finger_gun", "hand_relaxed", and
--   "hand_relaxed_left" from motion capture, so the fingers look
--   like a real hand made them. The right-hand shapes only bend
--   the fingers, so the wrist and arm stay wherever turns put them.
--
--   Turns: a list of bones and how far to turn each one, in
--   degrees, on top of whatever the arms are already doing.
--   vector.create(x, y, z) turns the bone around its own x, y,
--   and z axes. Each bone's axes point their own way, so finding
--   the right numbers takes some trying: change one, look, repeat.
--
-- The resting hand and the finger gun share one set of turns that
-- puts the hand in place (HAND_PLACE below), so clicking only
-- changes the fingers.
--
-- Bone names follow the usual humanoid rig: upperarm_l is the
-- left upper arm, index_02_r is the middle joint of the right
-- index finger, and so on.
--
-- The left arm gets its own section below, because it moves on
-- its own while you turn things.

type Pose = {
    placed: boolean?,
    shape: string?,
    turns: { [string]: vector }?,
    leftDown: boolean?,
}

-- Where the hand sits. The arms pack holds the hand like a pistol,
-- in the middle of the screen. These turns swing the upper arm out
-- to the right, open the elbow so the hand reaches forward, roll
-- the forearm, and tip the wrist, so the hand ends up low on the
-- right with the thumb up and the fingers pointing in toward the
-- middle of the screen, like a gun held out in front of you.
local HAND_PLACE = {
    upperarm_r = vector.create(-5, -25, 7),
    lowerarm_r = vector.create(-46, -45, 56),
    hand_r = vector.create(-2, 40, 30),
}

-- Resting: a relaxed open hand, ready to grab.
local RELAXED: Pose = {
    placed = true,
    shape = "hand_relaxed",
    leftDown = true,
}

-- The finger gun: index and middle finger straight out together,
-- thumb up, ring and little finger curled into the palm.
local FINGER_GUN: Pose = {
    placed = true,
    shape = "hand_finger_gun",
    leftDown = true,
}

-- Open hands: straighten every finger on both hands, then swing
-- the arms apart so the open hands spread out in front of you.
local function openFingers(side: string, turns: { [string]: vector })
    for _, finger in { "index", "middle", "ring", "pinky" } do
        for _, joint in { "01", "02", "03" } do
            turns[`{finger}_{joint}_{side}`] = vector.create(0, 35, 0)
        end
    end
end

local openTurns: { [string]: vector } = {
    upperarm_r = vector.create(0, 15, 0),
    upperarm_l = vector.create(0, -15, 0),
}
openFingers("r", openTurns)
openFingers("l", openTurns)
local OPEN_HANDS: Pose = { turns = openTurns }

-- The pose to show for each of the hand's modes. "away" means the
-- hand isn't out at all (you're holding a gun, say), so no pose:
-- the gun's own arms take over.
local POSE_FOR_MODE: { [string]: Pose? } = {
    away = nil,
    empty = RELAXED,
    reaching = FINGER_GUN,
    pickedUp = FINGER_GUN,
    pulled = OPEN_HANDS,
}

-- ============================================================
-- 2. Knowing what the hand is doing
-- ============================================================
-- The server writes the hand's mode (`handMode`), what it holds
-- (`handHeld`, a value that holds the object itself, read with
-- getEntity), whether you're turning it
-- (`handTurning`), and a count of shoves (`handShoves`) into
-- player values that only you can see. We read the first three
-- every frame, and wait for the shove count to change. The mode
-- comes through modules/hand_state.luau, which client/hints.luau
-- reads too.

local function heldObject(): Entity?
    return LocalPlayer:getEntity("handHeld")
end

-- ============================================================
-- 3. Showing a pose
-- ============================================================
-- Arms.pose blends a named pose in over `blendSeconds`, and
-- Arms.clear blends it back out. Posing a name that's already
-- showing swaps it at once, so each part that should fade gets
-- its own name:
--
--   "handPlace" for where the hand sits
--   each shape under its own name, so the old fingers fade out
--   while the new ones fade in
--   "handTurns" for any other turns

local BLEND_SECONDS = 0.15
local SHAPES = { "hand_relaxed", "hand_finger_gun" }

local function show(pose: Pose?)
    local blend = { blendSeconds = BLEND_SECONDS }
    if pose and pose.placed then
        Arms.pose("handPlace", HAND_PLACE, blend)
    else
        Arms.clear("handPlace", blend)
    end
    for _, shape in SHAPES do
        if pose and pose.shape == shape then
            Arms.pose(shape, shape, blend)
        else
            Arms.clear(shape, blend)
        end
    end
    if pose and pose.turns then
        Arms.pose("handTurns", pose.turns, blend)
    else
        Arms.clear("handTurns", blend)
    end
end

-- ============================================================
-- 4. The left hand
-- ============================================================
-- Most of the time the left arm hangs down out of view. While you
-- turn a held object with E, it comes up and twists along with
-- the object: tilting sideways as it spins left and right, and
-- bending as it tips up and down.
--
-- "Down" and "turning" are two poses with their own names, so
-- when one fades out and the other fades in, the arm moves
-- smoothly between them. While turning, the left hand also takes
-- the pack's relaxed left-hand shape, so it's open, not clenched.

local LEFT_DOWN = { upperarm_l = vector.create(60, 0, 0) }
local MOST_TWIST = 60 -- Don't twist the wrist further than this.
local TWIST_SHARE = 0.5 -- The hand twists half as far as the object.

-- Angles go around in a circle, so 350 degrees is really -10.
local function shortestTurn(degrees: number): number
    return (degrees + 180) % 360 - 180
end

local function leftTurning(startRotation: vector, rotation: vector): { [string]: vector }
    local spun = shortestTurn(rotation.y - startRotation.y) * TWIST_SHARE
    local tipped = shortestTurn(rotation.x - startRotation.x) * TWIST_SHARE
    return {
        upperarm_l = vector.create(-40, -20, 0),
        lowerarm_l = vector.create(0, -30, 0),
        hand_l = vector.create(0, math.clamp(-tipped, -MOST_TWIST, MOST_TWIST), math.clamp(spun, -MOST_TWIST, MOST_TWIST)),
    }
end

local turnStartRotation: vector? = nil

local function showLeftHand(pose: Pose?)
    local isTurning = LocalPlayer:getValue("handTurning") == true
    local held = heldObject()
    if isTurning and held then
        local start = turnStartRotation or held.rotation
        turnStartRotation = start
        Arms.clear("leftDown", { blendSeconds = BLEND_SECONDS })
        Arms.pose("leftShape", "hand_relaxed_left", { blendSeconds = BLEND_SECONDS })
        Arms.pose("leftTurning", leftTurning(start, held.rotation), { blendSeconds = BLEND_SECONDS })
        return
    end
    turnStartRotation = nil
    Arms.clear("leftShape", { blendSeconds = BLEND_SECONDS })
    Arms.clear("leftTurning", { blendSeconds = BLEND_SECONDS })
    if pose and pose.leftDown then
        Arms.pose("leftDown", LEFT_DOWN, { blendSeconds = BLEND_SECONDS })
    else
        Arms.clear("leftDown", { blendSeconds = BLEND_SECONDS })
    end
end

-- ============================================================
-- 5. The beam
-- ============================================================
-- While you hold left click, a beam runs from between your index
-- and middle fingertips: to the object once it has one, and until
-- then out to whatever you're pointing at.
-- Arms.bonePosition tells us where a bone of your arms is in the
-- world, after every pose has been applied. We start one long
-- beam when you pick something up, move its ends every frame, and
-- stop it when you let go.

local BEAM: BeamOptions = {
    style = "laser",
    width = 0.006,
    duration = 3600,
    brightness = 1.5,
    color = { r = 0.35, g = 0.75, b = 1, a = 1 },
}

-- A finger's last bone starts at its last knuckle, not at the tip.
-- To find the tip, carry on past that knuckle, in the direction
-- the finger points, for about the length of a fingertip.
local FINGERTIP_LENGTH = 0.025

local function fingertip(finger: string): vector?
    local middleKnuckle = Arms.bonePosition(`{finger}_02_r`)
    local lastKnuckle = Arms.bonePosition(`{finger}_03_r`)
    if not (middleKnuckle and lastKnuckle) then
        return nil
    end
    return lastKnuckle + vector.normalize(lastKnuckle - middleKnuckle) * FINGERTIP_LENGTH
end

local beam: BeamHandle? = nil

-- With nothing caught yet, the beam stops at the first thing your
-- view runs into, or at the hand's reach if that's nothing. The
-- server says how far that is, in a value only you can see, since
-- a game mode can change it ("hand:setup").
local STARTING_REACH = 40

local function beamReach(): number
    return LocalPlayer:getValue("handReach", STARTING_REACH)
end

local function beamEnd(): vector?
    local held = heldObject()
    if held then
        return held.position
    end
    local reach = beamReach()
    local hit = Physics.raycast(LocalPlayer.eyePosition, LocalPlayer.lookDirection, {
        range = reach,
        ignore = { LocalPlayer },
    })
    return if hit then hit.point else LocalPlayer.eyePosition + LocalPlayer.lookDirection * reach
end

local function drawBeam()
    local index = fingertip("index")
    local middle = fingertip("middle")
    local target = beamEnd()
    if not (index and middle and target) then
        return
    end
    local betweenFingertips = (index + middle) / 2
    if beam and beam:isValid() then
        beam.from = betweenFingertips
        beam.to = target
    else
        beam = Effects.beam(betweenFingertips, target, BEAM)
    end
end

local function stopBeam()
    if beam then
        beam:stop()
        beam = nil
    end
end

-- ============================================================
-- 6. Every frame
-- ============================================================
-- Arms.play plays a whole clip from the arms pack once. The
-- KINEMATION arms have "hand_push", a hand pushing a door open,
-- which makes a good shove.

local shownMode = "away"

Events.Update:connect(function()
    if not LocalPlayer:isValid() then
        return -- Not in the game yet.
    end
    local mode = HandState.currentMode()
    local pose = POSE_FOR_MODE[mode]
    if mode ~= shownMode then
        shownMode = mode
        show(pose)
    end
    showLeftHand(pose)
    if mode == "pickedUp" or mode == "reaching" then
        drawBeam()
    else
        stopBeam()
    end
end)

-- A shove only needs to play once, so instead of checking every
-- frame we wait for the server to change the shove count. Your
-- player only exists once you spawn, so we start listening then.
local function onValueChanged(key: string)
    if key == "handShoves" then
        Arms.play("hand_push", { speed = 2 })
    end
end

local isListening = false
Events.LocalPlayerSpawned:connect(function(player)
    if not isListening then
        isListening = true
        player.valueChanged:connect(onValueChanged)
    end
end)
