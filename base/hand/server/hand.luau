--!strict

-- ============================================================
-- The hand: how it works
-- ============================================================
-- The hand is a physics gun and a gravity gun in one. Instead of
-- switching modes, it looks at what you're already doing:
--
--   Nothing held:
--     hold left click  -> a beam reaches out and picks up the first
--                         loose object it touches (far away, any weight)
--     right click      -> pull a loose object in (reach depends on weight)
--   Picked up with left click:
--     right click      -> freeze it where it is
--     hold E           -> turn it with the mouse (your view stays put),
--                         in 15° steps while you hold Shift too
--     mouse wheel      -> push it away (up) or pull it closer (down)
--     let go of left   -> drop it
--   Pulled in with right click:
--     left click       -> shove it away hard
--     right click      -> drop it in front of you
--     mouse wheel      -> push it away or pull it closer, the same
--
-- Everything here uses the public modding API, so read it to learn
-- how to make tools of your own. Please don't edit it here, and
-- don't copy it: see README.md for why, and how to change it from
-- a mod of your own.
-- ============================================================

local Hand = require("../shared/hand")
local WheelTurned = require("../shared/wheel")
local SnapTurn = require("../shared/snap")
local Body = require("./modules/body")
local Whose = require("./modules/whose")

-- ============================================================
-- 1. Numbers you can tune
-- ============================================================
-- Distances are in meters, speeds in meters per second, and
-- mass in kilograms.
--
-- A game mode, or any other server mod, changes the first four
-- without touching this file:
--
--   Messages.post("hand:setup", { reach = 10, strength = 120 })
--
-- Any you leave out stay as they were. A number outside its range
-- is left as it was, and one line in the log says so, so one typo
-- can't take away everyone's hand.

local settings = {
    reach = 40, -- How far left click can grab (1 to 200). Right click never reaches further.
    strength = 60, -- How fast a picked-up object can move to keep up (1 to 500).
    heaviestPull = 150, -- Right click won't budge anything heavier (1 to 10000).
    shoveSpeed = 28, -- How hard left click throws a pulled object (1 to 200).
}

local NEAREST_HOLD = 1 -- Never hold something closer than this.
local SNAP_DEGREES = 15 -- Shift while turning snaps the turn to steps this big.

local WHEEL_STEP = 0.5 -- How far one wheel notch moves what you hold, close up.
local WHEEL_STEP_PER_METER = 0.05 -- A longer step the further away it is: a twentieth of the distance.
local WHEEL_STEP_MOST = 2 -- But never longer than this.
local WHEEL_NOTCHES_PER_STEP = 1 -- Notches taken on each physics step, so a fast spin stays smooth.
local WHEEL_QUEUE_MOST = 10 -- Notches kept waiting. A game that sends more doesn't get more.

local PULL_REACH_MOST = 30 -- How far right click reaches for very light things.
local PULL_REACH_LEAST = 4 -- How far it reaches for heavy things.
local PULL_HOLD_DISTANCE = 2 -- Where a pulled object floats in front of you.
local PULL_SPEED_MOST = 35 -- How fast light things fly to you.
local PULL_SPEED_LEAST = 4 -- How fast heavy things crawl to you.

-- The beam is drawn by each player's own game (client/arms.luau), so
-- it needs to know how far the hand reaches. A player value only
-- that player can see tells it, now and whenever the reach changes.
local function shareReach(player: ServerPlayer)
    player:setValue("handReach", settings.reach, { visibleTo = "owner" })
end

-- Messages.takeSettings keeps the settings above up to date from
-- "hand:setup". Each number is taken only if it's a number in its
-- range. Those that aren't are named in one line of the log, so
-- whoever made the game mode can see why nothing changed. Once a
-- message is taken, every player's game is told the new reach.
Messages.takeSettings("hand:setup", settings, {
    ranges = {
        reach = { min = 1, max = 200 },
        strength = { min = 1, max = 500 },
        heaviestPull = { min = 1, max = 10000 },
        shoveSpeed = { min = 1, max = 200 },
    },
    changed = function()
        for _, player in Players.all() do
            shareReach(player)
        end
    end,
})

-- Players here when the hand loads, and those who join later, are
-- told too. Players.each does both, so a hand reloaded mid-game still
-- tells everyone already playing.
Players.each(shareReach)

-- ============================================================
-- 2. Remembering what each hand is doing
-- ============================================================
-- A player's hand is in one of four states. We keep it in a
-- table, keyed by the player's id. "reaching" means left click is
-- held but the beam hasn't touched anything yet.

type Mode = "empty" | "reaching" | "pickedUp" | "pulled"

local modes: { [string]: Mode } = {}

-- The ragdoll bone each player holds, if they hold a ragdoll.
local heldBones: { [string]: ServerEntityBone } = {}

-- Wheel notches the player's game has sent that haven't moved
-- anything yet (section 6).
local waitingNotches: { [string]: number } = {}

-- Changing the mode also tells the player's own game, through
-- player values only they can see, so client/arms.luau can pose
-- their arms and draw the beam to whatever they hold.
local function setMode(player: ServerPlayer, mode: Mode)
    if mode ~= "pickedUp" then
        heldBones[player.matchId] = nil
    end
    modes[player.matchId] = mode
    waitingNotches[player.matchId] = nil
    local bone = heldBones[player.matchId]
    player:setValue("handMode", mode, { visibleTo = "owner" })
    player:setValue("handHeld", player.held, { visibleTo = "owner" })
    -- A ragdoll is held by a bone, so the beam ends there, not at the
    -- ragdoll's own position (its first bone, the hips).
    player:setValue("handHeldBone", if bone then bone.name else nil, { visibleTo = "owner" })
    Body.show(player, mode)
end

-- If the object got away some other way (it was destroyed, or
-- someone took it), player.held becomes nil, so the hand is
-- empty again.
local function modeOf(player: ServerPlayer): Mode
    local mode = modes[player.matchId] or "empty"
    local needsSomethingHeld = mode == "pickedUp" or mode == "pulled"
    if needsSomethingHeld and not player.held then
        mode = "empty"
        setMode(player, mode)
    end
    return mode
end

-- ============================================================
-- 3. Finding what the player is looking at
-- ============================================================
-- Cast a ray from the player's eye along where they look, and
-- skip the player themselves. We only want what the player may
-- change, and entity:allows is the game's rule for that: it says
-- no for people, pieces of the map, and other players' things
-- unless they share them. A game mode can open everything up with
-- Messages.post("base:protection", { on = false }) (Base's
-- server/protection.luau), and the hand follows without knowing.

local function objectInSight(player: ServerPlayer, reach: number): (ServerEntity?, number)
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, {
        range = reach,
        ignore = { player },
    })
    if not hit or not hit.entity then
        return nil, 0
    end
    if not hit.entity:allows(player) then
        return nil, 0
    end
    return hit.entity, hit.distance
end

-- When the first press of a grab finds something the player may not
-- change, chat says why ("That's Alex's."), once: the beam keeps
-- trying while the button is held, and that stays quiet. The map is
-- left out, since a grab that misses lands on the floor.
local function sayWhyNot(player: ServerPlayer)
    if player.held then
        return
    end
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, {
        range = settings.reach,
        ignore = { player },
    })
    local refused = if hit and hit.entity and not hit.entity:hasTag("map") then Whose.whyNot(player, hit.entity) else nil
    if refused then
        Messages.post("chat:tell", { matchId = player.matchId, text = refused })
    end
end

-- A ragdoll is held by one bone: the game takes the bone nearest
-- the line you look along (player:grab). We find the same bone, so
-- the hand frees and freezes just that bone, the way you pin a
-- ragdoll's limbs one at a time to pose it.
local function boneInSight(player: ServerPlayer, object: ServerEntity): ServerEntityBone?
    local nearest: ServerEntityBone? = nil
    local nearestGap = math.huge
    local eye, look = player.eyePosition, player.lookDirection
    for _, bone in object.bones do
        local along = math.max(vector.dot(bone.position - eye, look), 0)
        local gap = vector.magnitude(bone.position - (eye + look * along))
        if gap < nearestGap then
            nearest, nearestGap = bone, gap
        end
    end
    return nearest
end

-- Heavier objects can only be pulled from closer, and come slower.
-- math.clamp keeps each answer between the least and the most.
local function pullReach(mass: number): number
    return math.clamp(32 - mass * 0.5, PULL_REACH_LEAST, PULL_REACH_MOST)
end

local function pullSpeed(mass: number): number
    return math.clamp(PULL_SPEED_MOST * 10 / math.max(10, mass), PULL_SPEED_LEAST, PULL_SPEED_MOST)
end

-- ============================================================
-- 4. What the hand can do
-- ============================================================

-- Left click with nothing held: pick up the object you look at.
-- It works even on frozen objects, so we unfreeze it first: all of
-- it, or on a ragdoll only the bone you take, so the bones you
-- pinned before stay pinned.
-- keepFacing makes it keep the angle it had when you grabbed it,
-- which is also what lets E turn it. switchesWeapons = false keeps
-- the mouse wheel from changing your weapon, because the wheel now
-- moves what you hold (section 6).
local function pickUp(player: ServerPlayer)
    local object, distance = objectInSight(player, settings.reach)
    if not object then
        return
    end
    local bone = if #object.bones > 0 then boneInSight(player, object) else nil
    if bone then
        bone.frozen = false
    else
        object.frozen = false
    end
    heldBones[player.matchId] = bone
    local grabbed = player:grab(object, {
        distance = math.max(NEAREST_HOLD, distance),
        strength = settings.strength,
        keepFacing = true,
        switchesWeapons = false,
    })
    if grabbed then
        setMode(player, "pickedUp")
    end
end

-- Pressing left click with nothing held starts the beam. While
-- it's held, we try to pick something up on every physics step
-- (section 6), so sweeping the beam across an object grabs it.
local function startReaching(player: ServerPlayer)
    setMode(player, "reaching")
    pickUp(player)
    sayWhyNot(player)
end

-- Right click with nothing held: pull a loose object in.
-- Frozen objects stay put, and heavy ones need you to be close.
-- A hand set to reach less far than a pull would reaches only that
-- far for pulls too.
local function pullIn(player: ServerPlayer)
    local mostReach = math.min(PULL_REACH_MOST, settings.reach)
    local object, distance = objectInSight(player, mostReach)
    if not object or object.frozen or object.mass > settings.heaviestPull then
        return
    end
    if distance > math.min(pullReach(object.mass), mostReach) then
        return
    end
    local grabbed = player:grab(object, {
        distance = PULL_HOLD_DISTANCE,
        strength = pullSpeed(object.mass),
        switchesWeapons = false,
    })
    if grabbed then
        setMode(player, "pulled")
    end
end

-- Who is holding Shift, which snaps a turn (shared/snap.luau).
local snapping: { [string]: boolean } = {}

-- Turning on or off. While player.turningHeld is true, the game
-- turns the held object with the mouse instead of your view, in
-- steps of player.turnStep degrees when that's set. We also tell
-- the player's own game, so their left hand can show it.
local function setTurning(player: ServerPlayer, isTurning: boolean)
    player.turningHeld = isTurning
    player.turnStep = if isTurning and snapping[player.matchId] then SNAP_DEGREES else nil
    player:setValue("handTurning", isTurning, { visibleTo = "owner" })
end

-- Right click while holding a picked-up object: freeze it in place,
-- or on a ragdoll the bone you hold. It's one step on your undo
-- list, which lets it go again.
local function freeze(player: ServerPlayer)
    local bone = heldBones[player.matchId]
    local object = player:release()
    if object then
        local function setFrozen(isFrozen: boolean)
            if bone and bone:isValid() then
                bone.frozen = isFrozen
            elseif not bone and object:isValid() then
                object.frozen = isFrozen
            end
        end
        setFrozen(true)
        Undo.add(player, {
            text = if bone then "Freeze bone" else "Freeze",
            entities = { object },
            undo = function()
                setFrozen(false)
            end,
        })
    end
    setTurning(player, false)
    setMode(player, "empty")
end

-- Left click while holding a pulled object: shove it away.
-- player:throw also marks you as the thrower, so if it hurts
-- someone, the hit counts as yours. We count shoves in a player
-- value so the player's arms can play a push.
local function shove(player: ServerPlayer)
    player:throw({ speed = settings.shoveSpeed })
    player:setValue("handShoves", player:getValue("handShoves", 0) + 1, { visibleTo = "owner" })
    setMode(player, "empty")
    Body.shove(player, function()
        return modes[player.matchId] or "empty"
    end)
end

-- Let go of whatever is held.
local function drop(player: ServerPlayer)
    player:release()
    setTurning(player, false)
    setMode(player, "empty")
end

-- Holding E while holding a picked-up object turns it with the
-- mouse.
local function turn(player: ServerPlayer, isDown: boolean)
    setTurning(player, isDown and modeOf(player) == "pickedUp")
end

-- ============================================================
-- 5. Connecting buttons to actions
-- ============================================================
-- Weapons.onAction calls us every time someone holding the hand
-- presses or lets go of a button: a player, or a character a mod
-- gave the hand to. `action` is "fire" (left click), "aim" (right
-- click), "use" (E), or "reload". `isDown` is true when it's
-- pressed and false when it's let go.
--
-- This table reads like the list at the top of the file: for
-- each state, which press does what.

local ON_PRESS: { [Mode]: { [string]: (ServerPlayer) -> () } } = {
    empty = { fire = startReaching, aim = pullIn },
    reaching = {},
    pickedUp = { aim = freeze },
    pulled = { fire = shove, aim = drop },
}

Weapons.onAction(Hand, function(person, action, isDown)
    -- Everything above works on a player's beam and grip, so a
    -- character holding the hand does nothing.
    if typeof(person) == "Character" then
        return
    end
    local player = person :: ServerPlayer
    if action == "use" then
        turn(player, isDown)
        return
    end
    local mode = modeOf(player)
    if not isDown then
        -- Letting go of left click drops a picked-up object, or
        -- stops the beam if it never touched anything.
        if action == "fire" and (mode == "pickedUp" or mode == "reaching") then
            drop(player)
        end
        return
    end
    local doThis = ON_PRESS[mode][action]
    if doThis then
        doThis(player)
    end
end)

-- Shift goes down or up on the player's game. It only snaps while
-- they're turning something; the rest of the time it's just noted.
Net.listen(SnapTurn, function(player: ServerPlayer, sent: { snapping: boolean })
    snapping[player.matchId] = sent.snapping or nil
    if player.turningHeld then
        setTurning(player, true)
    end
end)

-- ============================================================
-- 6. The mouse wheel
-- ============================================================
-- Each player's game says how many notches the wheel turned
-- (shared/wheel.luau). We don't trust the number: we only keep it
-- if the player really is holding something, cap how many wait,
-- and then take them one physics step at a time, so a hard spin of
-- the wheel moves the object smoothly instead of jumping.
--
-- One notch moves it a short step, a little longer the further
-- away it already is. It never comes closer than NEAREST_HOLD, so
-- it can't end up inside you, and never goes further than the
-- hand's reach.

local function wheelStep(distance: number): number
    return math.clamp(distance * WHEEL_STEP_PER_METER, WHEEL_STEP, WHEEL_STEP_MOST)
end

local function moveHeld(player: ServerPlayer, notches: number)
    local distance = player.holdDistance
    if not distance then
        return
    end
    local direction = if notches > 0 then 1 else -1
    local moved = distance + direction * wheelStep(distance)
    player.holdDistance = math.clamp(moved, NEAREST_HOLD, settings.reach)
end

Net.listen(WheelTurned, function(player: ServerPlayer, turned: { notches: number })
    local mode = modeOf(player)
    local isHolding = mode == "pickedUp" or mode == "pulled"
    -- A number that isn't equal to itself is nan; neither it nor
    -- infinity is a real turn of the wheel.
    local notches = turned.notches
    if not isHolding or notches ~= notches or math.abs(notches) == math.huge then
        return
    end
    local waiting = waitingNotches[player.matchId] or 0
    waitingNotches[player.matchId] = math.clamp(
        waiting + math.clamp(math.round(notches), -WHEEL_QUEUE_MOST, WHEEL_QUEUE_MOST),
        -WHEEL_QUEUE_MOST,
        WHEEL_QUEUE_MOST
    )
end)

local function takeWheelNotches()
    for matchId, waiting in waitingNotches do
        local player = Players.get(matchId)
        if not player or waiting == 0 then
            waitingNotches[matchId] = nil
            continue
        end
        local taken = math.clamp(waiting, -WHEEL_NOTCHES_PER_STEP, WHEEL_NOTCHES_PER_STEP)
        waitingNotches[matchId] = waiting - taken
        moveHeld(player :: ServerPlayer, taken)
    end
end

-- ============================================================
-- 7. Cleaning up
-- ============================================================
-- Switching to another weapon drops whatever the hand held, and
-- we forget players who leave.
--
-- The weapon in this news is one the player still carries: one
-- given and taken away again in the same moment (Traitor does that
-- at the start of every round) is never heard of at all. Another
-- mod that hears the news first can still take it away, though, so
-- weapon:isValid() comes first: reading anything else from a
-- weapon that's gone is an error.

Events.ActiveWeaponChanged:connect(function(player, weapon)
    local isHoldingHand = weapon ~= nil and weapon:isValid() and weapon.name == Hand.name
    if not isHoldingHand and modeOf(player) ~= "empty" then
        drop(player)
    end
    if not isHoldingHand then
        Body.show(player, "empty")
    end
end)

Events.PlayerLeft:connect(function(player)
    Body.forget(player)
    modes[player.matchId] = nil
    waitingNotches[player.matchId] = nil
    snapping[player.matchId] = nil
    heldBones[player.matchId] = nil
end)

-- While left click is held and nothing is caught yet, keep trying.
-- pickUp switches the mode to "pickedUp" once it catches something.
Events.FixedUpdate:connect(function()
    takeWheelNotches()
    for matchId, mode in modes do
        local player = Players.get(matchId)
        if mode == "reaching" and player then
            pickUp(player :: ServerPlayer)
        end
        if player then
            Body.show(player :: ServerPlayer, modes[matchId] or "empty")
        end
    end
end)
