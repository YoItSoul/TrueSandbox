--!strict

-- ============================================================
-- The hand: how the arms look
-- ============================================================
-- The server decides what the hand does (server/hand.luau). This
-- file only changes how your own arms look in first person, so
-- the hand feels like it's doing the work:
--
--   Nothing held               -> a relaxed open hand
--   Picked up with left click  -> the right hand casts a spell,
--                                 with a beam from each fingertip,
--                                 meeting in one on to the object
--   Turning it with E          -> the left hand comes up and twists
--                                 along with the object
--   Pulled in with right click -> both hands cast, holding it
--   Shoving something away     -> the right hand casts forward
--
-- The spells are clips from the Universal Animation Library (the
-- base mod "ual"), the same ones other players see your body play
-- (server/modules/body.luau). Without them, the hand makes a
-- finger gun instead, its fingertips beaming the same way, and
-- opens both hands to pull. The finger shapes are an arms pack's
-- own clips: Basic Weapons' arms have none, so with them and no
-- ual the hand stays open.
--
-- Arms come from the "hand" hold: Basic Weapons' own, or an arms
-- pack's (like KINEMATION's). Without any, there are no arms to pose
-- and this file quietly does nothing.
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

-- The pose to show for each of the hand's modes, when there are
-- no spells to cast. "away" means the hand isn't out at all
-- (you're holding a gun, say), so no pose: the gun's own arms
-- take over.
local POSE_FOR_MODE: { [string]: Pose? } = {
    away = nil,
    empty = RELAXED,
    reaching = FINGER_GUN,
    pickedUp = FINGER_GUN,
    pulled = OPEN_HANDS,
}

-- ============================================================
-- 2. Spells
-- ============================================================
-- Arms.pose and Arms.play also take a clip from an animation pack
-- by its full name, like "ual:Spell_Simple_Idle_Loop". Those clips
-- were made on a whole body, not on arms, so the game fits them
-- onto your arms first, the way it fits them onto any body.
--
-- `bones` keeps a clip to part of the arms: "RightUpperArm" is
-- the right arm and everything under it, down to the fingertips.
-- These are the humanoid's names, so they fit any arms pack.
--
-- Each spell has three clips: one that raises the hands, one that
-- goes round while they're up, and one that lowers them. Posed, a
-- pack's clip goes round by itself. Arms.play plays one once, on
-- top of the poses, then fades out. So we pose the clip that goes
-- round, and play the one that raises the hands over it.
--
-- A clip made on a whole body holds the hand where that body's eyes
-- would see it, not where your view is. The one-hand spell keeps the
-- casting hand too low, behind your eyes and under the bottom of the
-- screen, so `lift` swings the upper arm forward and in on top of it,
-- the way HAND_PLACE puts the resting hand in place. Turns always go
-- on top of a clip, so the lift shows over the spell. The palm ends
-- up low on the right, about where the resting hand is.

type Spell = { enter: string, idle: string, exit: string, bones: { string }, lift: { [string]: vector }? }

local ONE_HAND: Spell = {
    enter = "ual:Spell_Simple_Enter",
    idle = "ual:Spell_Simple_Idle_Loop",
    exit = "ual:Spell_Simple_Exit",
    bones = { "RightUpperArm" },
    lift = {
        upperarm_r = vector.create(0, -75, -25),
    },
}

-- The two-hand spell, fitted onto arms, brings each hand across to the
-- other side, so your arms cross. Its lift turns each upper arm back
-- out (around its own z): the right hand ends up right of the middle
-- of the screen, the left hand left of it, both in front at chest
-- height.
local BOTH_HANDS: Spell = {
    enter = "ual:Spell_Double_Enter",
    idle = "ual:Spell_Double_Idle_Loop",
    exit = "ual:Spell_Double_Exit",
    bones = { "RightUpperArm", "LeftUpperArm" },
    lift = {
        upperarm_r = vector.create(0, 0, 48),
        upperarm_l = vector.create(0, 0, 38),
    },
}

local SHOVE = "ual:Spell_Simple_Shoot"

local SPELL_FOR_MODE: { [string]: Spell? } = {
    reaching = ONE_HAND,
    pickedUp = ONE_HAND,
    pulled = BOTH_HANDS,
}

-- Without the ual mod, or on arms its clips can't be fitted onto,
-- Arms.pose raises an error that says why. pcall catches it, and
-- the hand keeps its finger gun. The arms can only be asked once
-- they're out, which Arms.bonePosition tells us, so we ask then,
-- once, with a pose we clear straight away.
local canCast: boolean? = nil

local function spellsFit(): boolean
    if canCast == nil and Arms.bonePosition("hand_r") then
        local check: ArmsPoseOptions = { bones = ONE_HAND.bones }
        canCast = pcall(Arms.pose, "spellCheck", ONE_HAND.idle, check)
        Arms.clear("spellCheck", { blendSeconds = 0 })
    end
    return canCast == true
end

-- ============================================================
-- 3. Knowing what the hand is doing
-- ============================================================
-- The server writes the hand's mode (`handMode`), what it holds
-- (`handHeld`, a value that holds the object itself, read with
-- getEntity), whether you're turning it
-- (`handTurning`), and a count of shoves (`handShoves`) into
-- player values that only you can see. We read the first three
-- every frame, and wait for the shove count to change. The mode
-- comes through modules/hand_state.luau.

local function heldObject(): Entity?
    return LocalPlayer:getEntity("handHeld")
end

-- ============================================================
-- 4. Showing a pose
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

local function showPose(pose: Pose?)
    local blend: ArmsPoseOptions = { blendSeconds = BLEND_SECONDS }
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

-- A spell is posed under its idle clip's name. Changing spells
-- raises the new one's hands; putting them down plays the old
-- one's exit. When the hand goes away there's no exit to play:
-- the arms you see next are another weapon's.
local shownSpell: Spell? = nil

-- Arms without these bones can't be lifted, so the spell shows as
-- the clip has it.
local function showLift(spell: Spell?)
    local blend: ArmsPoseOptions = { blendSeconds = BLEND_SECONDS }
    if spell and spell.lift and pcall(Arms.pose, "spellLift", spell.lift, blend) then
        return
    end
    Arms.clear("spellLift", blend)
end

local function showSpell(spell: Spell?, isLowering: boolean)
    if spell == shownSpell then
        return
    end
    if shownSpell then
        Arms.clear(shownSpell.idle, { blendSeconds = BLEND_SECONDS })
    end
    if shownSpell and not spell and isLowering then
        Arms.play(shownSpell.exit, { bones = shownSpell.bones })
    end
    if spell then
        Arms.play(spell.enter, { bones = spell.bones })
        Arms.pose(spell.idle, spell.idle, { bones = spell.bones, blendSeconds = BLEND_SECONDS })
    end
    showLift(spell)
    shownSpell = spell
end

local function show(mode: string)
    local spell = if spellsFit() then SPELL_FOR_MODE[mode] else nil
    showPose(if spell then nil else POSE_FOR_MODE[mode])
    showSpell(spell, mode ~= "away")
end

-- ============================================================
-- 5. The left hand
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
-- While both hands cast, the spell holds the left arm instead.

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

local function showLeftHand(isDown: boolean)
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
    if isDown then
        Arms.pose("leftDown", LEFT_DOWN, { blendSeconds = BLEND_SECONDS })
    else
        Arms.clear("leftDown", { blendSeconds = BLEND_SECONDS })
    end
end

-- ============================================================
-- 6. The beam
-- ============================================================
-- While you hold left click, a thin beam leaves each of your five
-- fingertips, and the five meet a little in front of your palm. One
-- beam runs on from there: to the object once you hold one, and
-- until then out to whatever you're pointing at.
--
-- Each finger's beam is tied to the finger's last knuckle with
-- tieToArms: the game moves that end itself once your arms are posed
-- each frame, so it stays on the finger however the hand moves. (An
-- arms pack's finger bones don't all point along the same axis, so
-- the beam starts at the knuckle, in the fingertip, not past it.)
--
-- The point where the beams meet is tied to the hand the same way.
-- We work it out from Arms.bonePosition, which is where the arms
-- were last frame, and Arms.boneOffset turns it into a spot on the
-- hand. If we placed it in the world instead, it would trail a frame
-- behind every turn of your view.

local FINGER_BEAM: BeamOptions = {
    style = "laser",
    width = 0.0025,
    duration = 3600,
    brightness = 1.2,
    color = { r = 0.35, g = 0.75, b = 1, a = 1 },
}

local BEAM: BeamOptions = {
    style = "laser",
    width = 0.006,
    duration = 3600,
    brightness = 1.5,
    color = { r = 0.35, g = 0.75, b = 1, a = 1 },
}

local FINGERS = { "thumb", "index", "middle", "ring", "pinky" }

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

-- The five beams meet this far past the middle of the fingertips,
-- on the way to the target.
local MEETING_REACH = 0.12

-- Where the fingertips are, and where their beams meet on the way
-- to `target`. Without finger bones, the palm is both.
local PALM_REACH = 0.08

local function palm(): vector?
    local elbow = Arms.bonePosition("lowerarm_r")
    local wrist = Arms.bonePosition("hand_r")
    if not (elbow and wrist) then
        return nil
    end
    return wrist + vector.normalize(wrist - elbow) * PALM_REACH
end

-- The fingers that have tips, and where their beams meet on the
-- way to `target`. Without finger bones, the beam starts at the palm.
local function beamStarts(target: vector): ({ [string]: vector }, vector?)
    local tips: { [string]: vector } = {}
    local middle, count = vector.zero, 0
    for _, finger in FINGERS do
        local tip = fingertip(finger)
        if tip then
            tips[finger] = tip
            middle += tip
            count += 1
        end
    end
    if count == 0 then
        return tips, palm()
    end
    middle /= count
    local toward = target - middle
    local meeting = if vector.magnitude(toward) > MEETING_REACH * 2 then middle + vector.normalize(toward) * MEETING_REACH else middle
    return tips, meeting
end

local HAND = "hand_r"

-- Keeps a beam's end at `meeting`, tied to the hand when there is one.
local function holdAtMeeting(handle: BeamHandle, beamEnd: "from" | "to", meeting: vector)
    local offset = Arms.boneOffset(HAND, meeting)
    if offset then
        handle:tieToArms(beamEnd, HAND, offset)
    elseif beamEnd == "from" then
        handle.from = meeting
    else
        handle.to = meeting
    end
end

local fingerBeams: { [string]: BeamHandle } = {}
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
        -- A ragdoll is held by the bone you aimed at, which the server
        -- names; anything else by its middle.
        local boneName = LocalPlayer:getValue("handHeldBone")
        local bone = if type(boneName) == "string" then held:getBone(boneName) else nil
        return if bone then bone.position else held.position
    end
    local reach = beamReach()
    local hit = Physics.raycast(LocalPlayer.eyePosition, LocalPlayer.lookDirection, {
        range = reach,
        ignore = { LocalPlayer },
    })
    return if hit then hit.point else LocalPlayer.eyePosition + LocalPlayer.lookDirection * reach
end

-- Moves a beam's far end, or starts it if it isn't there.
local function placed(handle: BeamHandle?, from: vector, to: vector, options: BeamOptions): BeamHandle
    if handle and handle:isValid() then
        handle.to = to
        return handle
    end
    return Effects.beam(from, to, options)
end

local function drawBeam()
    local target = beamEnd()
    if not target then
        return
    end
    local tips, meeting = beamStarts(target)
    if not meeting then
        return
    end
    for _, finger in FINGERS do
        local tip, shown = tips[finger], fingerBeams[finger]
        if tip and shown and shown:isValid() then
            holdAtMeeting(shown, "to", meeting)
        elseif tip then
            local made = Effects.beam(tip, meeting, FINGER_BEAM)
            made:tieToArms("from", `{finger}_03_r`)
            holdAtMeeting(made, "to", meeting)
            fingerBeams[finger] = made
        elseif shown then
            shown:stop()
            fingerBeams[finger] = nil
        end
    end
    local shown = placed(beam, meeting, target, BEAM)
    holdAtMeeting(shown, "from", meeting)
    beam = shown
end

local function stopBeam()
    for _, handle in fingerBeams do
        handle:stop()
    end
    table.clear(fingerBeams)
    if beam then
        beam:stop()
        beam = nil
    end
end

-- ============================================================
-- 7. Every frame, while the hand is out
-- ============================================================
-- A shove casts forward with the right hand. Without spells, it
-- plays "hand_push", a clip of the KINEMATION arms' own: a hand
-- pushing a door open.
--
-- Only while you hold the hand: drawing it starts the frames, and the
-- first frame after it's put away (or taken) puts the arms back and
-- stops them, so holding anything else costs nothing here.

local shownMode = "away"
local frameListener: Connection? = nil

local function everyFrame()
    if not LocalPlayer:isValid() then
        return -- Not in the game yet.
    end
    local mode = HandState.currentMode()
    if mode ~= shownMode then
        shownMode = mode
        show(mode)
    end
    local pose = if shownSpell then nil else POSE_FOR_MODE[mode]
    showLeftHand(shownSpell == ONE_HAND or (pose ~= nil and pose.leftDown == true))
    if mode == "pickedUp" or mode == "reaching" then
        drawBeam()
    else
        stopBeam()
    end
    if mode == "away" and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function followHand()
    if HandState.isHoldingHand() and not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
end

Events.ActiveWeaponChanged:connect(function(player)
    if LocalPlayer:isValid() and player.matchId == LocalPlayer.matchId then
        followHand()
    end
end)
Events.LocalPlayerSpawned:connect(followHand)
-- Joining, or this mod reloading, with the hand already out.
followHand()

-- A shove only needs to play once, so instead of checking every
-- frame we wait for the server to change the shove count. Your
-- player only exists once you spawn, so we start listening then.
local function onValueChanged(key: string)
    if key == "handShoves" and canCast then
        Arms.play(SHOVE, { bones = ONE_HAND.bones })
    elseif key == "handShoves" then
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
