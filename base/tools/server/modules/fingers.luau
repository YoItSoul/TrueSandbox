--!strict

-- ============================================================
-- The tool gun: Finger
-- ============================================================
-- Poses a ragdoll's fingers, one hand at a time:
--
--   Left click a ragdoll   -> pick the hand nearer where you aim
--   Up / Down              -> curl the picked finger in, or out
--   Left / Right           -> spread it, or bring it in
--   Page Up / Page Down    -> pick the finger before or after:
--                             thumb, index, middle, ring, pinky, or
--                             all five at once
--   Home                   -> the next hand shape: relaxed, fist,
--                             point, grip, open, peace
--   Right click            -> mirror this hand onto the other one
--
-- A hand is a curl and a spread for each finger
-- (shared/finger_presets.luau). We keep both hands' numbers on the
-- ragdoll in a value, "tools:fingers", so picking it again shows
-- them and a save keeps them, and turn them into turns of the
-- finger bones with ragdoll:setPose. Finger bones aren't physics
-- bones: they're drawn turned, so posing them never moves the body.
--
-- Every change goes on your undo list (server/modules/pose_undo.luau
-- keeps the pose and the numbers), and your game
-- (client/modules/finger_view.luau) turns keys into requests that
-- this file checks: you only ever pose what you may change.
-- ============================================================

local Shared = require("../../shared/tools")
local Presets = require("../../shared/finger_presets")
local PoseUndo = require("./pose_undo")
local FingerAxes = require("./bone_axes")

type Finger = Presets.Finger
type Hand = Presets.Hand
type Side = "l" | "r"
type Hands = { [Side]: Hand }

local VALUE = "tools:fingers"
local CURL_STEP = 10 -- degrees a press curls
local SPREAD_STEP = 4 -- degrees a press spreads
local ALL = #Presets.FINGERS + 1 -- the "finger" that is all five

-- How each finger bends. Its bones turn around their own axes: `curl`
-- toward the palm and `spread` sideways, and `shares` says how much
-- of the curl each of its three bones takes, from the knuckle out.
-- `fan` is which way plus spreads it: away from the middle finger.
-- The axes here are what the mannequin's rest gives, checked by eye
-- (a finger curls around its own -z, the thumb around its own -y,
-- site/examples/entities/pointing_hand). They're used only for a
-- model whose rest doesn't say: the axes normally come from each
-- model's own rest (server/modules/bone_axes.luau).
type Bend = { curl: vector, spread: vector, shares: { number }, fan: number }
local BENDS: { [Finger]: Bend } = {
    thumb = { curl = vector.create(0, -1, 0), spread = vector.create(0, 0, 1), shares = { 0.35, 0.6, 0.8 }, fan = 1 },
    index = { curl = vector.create(0, 0, -1), spread = vector.create(0, 1, 0), shares = { 0.9, 1, 0.75 }, fan = 1 },
    middle = { curl = vector.create(0, 0, -1), spread = vector.create(0, 1, 0), shares = { 0.9, 1, 0.75 }, fan = 1 },
    ring = { curl = vector.create(0, 0, -1), spread = vector.create(0, 1, 0), shares = { 0.9, 1, 0.75 }, fan = -1 },
    pinky = { curl = vector.create(0, 0, -1), spread = vector.create(0, 1, 0), shares = { 0.9, 1, 0.75 }, fan = -1 },
}

type Held = { ragdoll: ServerEntity, side: Side, finger: number, preset: number }

local heldByPlayer: { [string]: Held } = {}

-- ============================================================
-- 1. Hands and their bones
-- ============================================================

local function handsOf(ragdoll: ServerEntity): Hands
    local kept = ragdoll:getValue(VALUE) :: any
    return {
        l = Presets.handFrom(if type(kept) == "table" then kept.l else nil),
        r = Presets.handFrom(if type(kept) == "table" then kept.r else nil),
    }
end

local function handData(hand: Hand): JsonValue
    local data: { [string]: JsonValue } = {}
    for _, finger in Presets.FINGERS do
        data[finger] = { curl = hand[finger].curl, spread = hand[finger].spread }
    end
    return data
end

-- Each finger bone's turn for one hand, by the bone's name. The axes
-- come from the model's own rest (server/modules/bone_axes.luau),
-- so a curl closes the hand on any body; BENDS is for a model whose
-- rest doesn't say.
local function poseOf(model: string, side: Side, hand: Hand): Pose
    local axes = FingerAxes.axesOf(model, side)
    local pose: Pose = {}
    for _, finger in Presets.FINGERS do
        local bend, shape = BENDS[finger], hand[finger]
        for joint = 1, 3 do
            local name = `{finger}_0{joint}_{side}`
            local own = if axes then axes[name] else nil
            local curlAxis = if own then own.curl else bend.curl
            local turn = FingerAxes.turnAround(curlAxis, shape.curl * bend.shares[joint])
            if joint == 1 then
                local spreadAxis = if own then own.spread else bend.spread
                turn = Rotation.combine(turn, FingerAxes.turnAround(spreadAxis, shape.spread * bend.fan))
            end
            pose[name] = turn
        end
    end
    return pose
end

-- A hand is there when its wrist is a physics bone. Its finger bones
-- are drawn, not physics bones, so they aren't in ragdoll.bones; a
-- ragdoll with wrists but no finger bones refuses the pose, and the
-- change does nothing.
local function hasHand(ragdoll: ServerEntity, side: Side): boolean
    return ragdoll:getBone(`hand_{side}`) ~= nil
end

-- Puts both hands' numbers on the ragdoll, and its finger bones to them.
local function putOn(ragdoll: ServerEntity, hands: Hands)
    local pose: Pose = {}
    for _, side: Side in { "l", "r" } do
        if hasHand(ragdoll, side) then
            for bone, turn in poseOf(ragdoll.model, side, hands[side]) do
                pose[bone] = turn
            end
        end
    end
    ragdoll:setPose(pose)
    ragdoll:setValue(VALUE, { l = handData(hands.l), r = handData(hands.r) })
end

-- The same, as one step on the player's undo list.
local function setHands(player: ServerPlayer, ragdoll: ServerEntity, hands: Hands, text: string)
    PoseUndo.undoable(player, ragdoll, text, function()
        putOn(ragdoll, hands)
    end, "Finger")
end

-- ============================================================
-- 2. Picking a hand
-- ============================================================

local function share(player: ServerPlayer)
    local held = heldByPlayer[player.matchId]
    if not held then
        player:removeValue("fingerPicked")
        return
    end
    local picked: JsonValue = { side = held.side, finger = held.finger, preset = held.preset }
    player:setValue("fingerPicked", picked, { visibleTo = "owner" })
    player:setValue("fingerRagdoll", held.ragdoll, { visibleTo = "owner" })
end

-- The hand whose wrist is nearer `point`.
local function sideNear(ragdoll: ServerEntity, point: vector): Side?
    local left, right = ragdoll:getBone("hand_l"), ragdoll:getBone("hand_r")
    if not (left and right and hasHand(ragdoll, "l") and hasHand(ragdoll, "r")) then
        return nil
    end
    return if vector.magnitude(left.position - point) <= vector.magnitude(right.position - point) then "l" else "r"
end

-- A left click. Says it did something, so the tool gun waits a
-- moment before the next.
local function use(player: ServerPlayer, reach: number): boolean
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, { range = reach, ignore = { player } })
    local ragdoll = if hit then hit.entity else nil
    if not hit or not ragdoll or not ragdoll:allows(player) then
        return false
    end
    local side = sideNear(ragdoll, hit.point)
    if not side then
        Messages.post("chat:tell", { matchId = player.matchId, text = "Finger works on ragdolls with hands." })
        return false
    end
    local was = heldByPlayer[player.matchId]
    heldByPlayer[player.matchId] = {
        ragdoll = ragdoll,
        side = side,
        finger = if was then was.finger else ALL,
        preset = if was then was.preset else 0,
    }
    share(player)
    return true
end

local function letGo(player: ServerPlayer)
    heldByPlayer[player.matchId] = nil
    share(player)
end

-- ============================================================
-- 3. Changing the hand
-- ============================================================

local function stillHeld(player: ServerPlayer): Held?
    local held = heldByPlayer[player.matchId]
    if held and held.ragdoll:isValid() and held.ragdoll:allows(player) then
        return held
    end
    if held then
        letGo(player)
    end
    return nil
end

-- The fingers a change works on: the picked one, or all five.
local function picked(held: Held): { Finger }
    return if held.finger == ALL then Presets.FINGERS else { Presets.FINGERS[held.finger] }
end

local function bend(player: ServerPlayer, held: Held, what: "curl" | "spread", steps: number)
    local hands = handsOf(held.ragdoll)
    local hand = table.clone(hands[held.side]) :: any
    for _, finger in picked(held) do
        local shape = table.clone(hand[finger])
        local step = if what == "curl" then CURL_STEP else SPREAD_STEP
        shape[what] += steps * step
        hand[finger] = shape
    end
    hands[held.side] = Presets.handFrom(hand)
    setHands(player, held.ragdoll, hands, what)
end

local function nextPreset(player: ServerPlayer, held: Held)
    held.preset = held.preset % #Presets.PRESETS + 1
    local preset = Presets.PRESETS[held.preset]
    local hands = handsOf(held.ragdoll)
    hands[held.side] = preset.hand
    setHands(player, held.ragdoll, hands, string.lower(preset.name))
    share(player)
end

-- A right click: the other hand takes this one's numbers.
local function mirror(player: ServerPlayer)
    local held = stillHeld(player)
    if not held then
        return
    end
    local hands = handsOf(held.ragdoll)
    local other: Side = if held.side == "l" then "r" else "l"
    hands[other] = hands[held.side]
    setHands(player, held.ragdoll, hands, "mirror")
end

Net.listen(Shared.FingerAct, function(player, request)
    local held = stillHeld(player)
    local steps = math.clamp(math.round(request.steps), -1, 1)
    if not held or steps ~= steps then
        return
    end
    if request.action == "curl" or request.action == "spread" then
        bend(player, held, request.action, steps)
    elseif request.action == "finger" then
        held.finger = (held.finger - 1 + steps) % ALL + 1
        share(player)
    elseif request.action == "preset" then
        nextPreset(player, held)
    end
end)

-- Another server mod can put a hand shape on a ragdoll by its name,
-- like a scene setting up its actors:
--
--   Messages.post("tools:fingers", { id = ragdoll.id, preset = "Fist", side = "r" })
--
-- `side` is "l", "r", or left out for both hands. It's the mod's own
-- doing, so it goes on nobody's undo list.
local function presetNamed(name: unknown): Presets.Preset?
    for _, preset in Presets.PRESETS do
        if preset.name == name then
            return preset
        end
    end
    return nil
end

Messages.listen("tools:fingers", function(data: any)
    local ragdoll = if type(data) == "table" and type(data.id) == "number" then Entities.get(data.id) else nil
    local preset = if type(data) == "table" then presetNamed(data.preset) else nil
    if not (ragdoll and preset and #ragdoll.bones > 0) then
        return
    end
    local hands = handsOf(ragdoll)
    for _, side: Side in { "l", "r" } do
        if data.side == nil or data.side == side then
            hands[side] = preset.hand
        end
    end
    pcall(putOn, ragdoll, hands)
end)

Events.PlayerLeft:connect(function(player)
    heldByPlayer[player.matchId] = nil
end)

-- A hand code is the picked hand's numbers (shared/finger_presets.luau),
-- put on the picked hand, either side.
local function codeOf(player: ServerPlayer): JsonValue?
    local held = stillHeld(player)
    if not held then
        return nil
    end
    return { hand = handData(handsOf(held.ragdoll)[held.side]) }
end

local function putCode(player: ServerPlayer, data: any): string?
    local held = stillHeld(player)
    if not held then
        return "Pick a hand with Finger first."
    end
    local hands = handsOf(held.ragdoll)
    hands[held.side] = Presets.handFrom(data.hand)
    setHands(player, held.ragdoll, hands, "pasted hand")
    return nil
end

return table.freeze({
    use = use,
    letGo = letGo,
    mirror = mirror,
    VALUE = VALUE,
    codeOf = codeOf,
    putCode = putCode,
})
