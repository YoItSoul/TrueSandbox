--!strict

-- ============================================================
-- Carry: how it works
-- ============================================================
-- A plain pair of hands, for modes where the hand's beam would be too
-- much (like Traitor). It only reaches as far as your arms:
--
--   left click   -> pick up the loose thing or the body you look at,
--                   or put down what you hold
--   right click  -> toss what you hold a little way
--
-- Things can be picked up when they're light enough, loose, and yours
-- (or shared). Bodies can be dragged unless a game mode says not
-- (section 1): the body is tied to an unseen handle
-- (player.bodyAnchor) and every game pulls it along by the part
-- nearest the handle, so it trails behind you.
--
-- Everything here uses the public modding API. Don't edit it here (the
-- game replaces it when it updates): for hands that work differently,
-- make a tool of your own next to this one (the README says how).
-- ============================================================

local Carry = require("../shared/carry")

-- ============================================================
-- 1. Numbers you can tune
-- ============================================================
-- Meters, meters per second, and kilograms.
--
-- A game mode, or any other server mod, changes the first five
-- without touching this file:
--
--   Messages.post("carry:setup", { heaviest = 120, dragBodies = false })
--
-- Any you leave out stay as they were. A value that doesn't fit is
-- left as it was, and one line in the log says so.

local settings = {
    reach = 2.5, -- How far your hands reach for things (0.5 to 10).
    -- Bodies lie on the floor, so they can be a little further off (0.5 to 10).
    bodyReach = 3,
    heaviest = 60, -- Anything heavier stays where it is (1 to 10000).
    tossSpeed = 5, -- How hard right click tosses (0 to 50).
    dragBodies = true, -- Whether bodies can be dragged at all.
}

local HOLD_DISTANCE = 1.5 -- Where things hang in front of you.
local LIGHT_SPEED = 12 -- How fast light things keep up with you...
local HEAVY_SPEED = 3 -- ...and how slowly the heaviest do.
local BODY_SPEED = 4 -- How fast a dragged body keeps up.
local BODY_CONE = math.cos(math.rad(45))
-- A person's position is the middle of their body; a body lies this far below it.
local BODY_BELOW_MIDDLE = 0.75
local HANDLE = "carry:carry_handle"

-- How far the hands reach, in player values only that player can
-- see, for a mod on their game that wants to show what a click would
-- do (see the README). A body reach of 0 means bodies can't be
-- dragged.
local function shareReach(player: ServerPlayer)
    player:setValue("carry:reach", settings.reach, { visibleTo = "owner" })
    local bodyReach = if settings.dragBodies then settings.bodyReach else 0
    player:setValue("carry:bodyReach", bodyReach, { visibleTo = "owner" })
end

-- Messages.takeSettings keeps the settings above up to date from
-- "carry:setup". Each value is taken only if it's the same kind and
-- inside its range. Those that aren't are named in one line of the
-- log, so whoever made the game mode can see why nothing changed. Once
-- a message is taken, every player's game is told the new reach.
Messages.takeSettings("carry:setup", settings, {
    ranges = {
        reach = { min = 0.5, max = 10 },
        bodyReach = { min = 0.5, max = 10 },
        heaviest = { min = 1, max = 10000 },
        tossSpeed = { min = 0, max = 50 },
    },
    changed = function()
        for _, player in Players.all() do
            shareReach(player)
        end
    end,
})

-- Players here when carry loads, and those who join later, are told
-- too. Players.each does both, so carry reloaded mid-game still tells
-- everyone already playing.
Players.each(shareReach)

-- ============================================================
-- 2. What each player is carrying
-- ============================================================
-- Nothing (no entry), a thing (an empty entry), or a body and the
-- handle it hangs from.

type Carried = { body: ServerPlayer?, handle: ServerEntity? }

local carrying: { [string]: Carried } = {}

-- Base shows what you carry on your body (its server/body_clips.luau):
-- both arms held out in front, and an overhand throw for a toss.
type BodyClip = { player: ServerPlayer?, moment: string, on: boolean? }

local BodyClip: MessageDescriptor<BodyClip> = Messages.define("base:body_clip", {
    player = "player?",
    moment = "string",
    on = "boolean?",
})

-- Tells the player's own game whether their hands are full, so it can
-- say what a click does, and Base whether a thing (not a body) is in
-- your arms.
-- Carrying is checked each tick, but only while someone carries
-- (section 6).
local followCarrying: () -> ()

local function setCarried(player: ServerPlayer, carried: Carried?)
    carrying[player.matchId] = carried
    followCarrying()
    player:setValue("carry:holding", carried ~= nil, { visibleTo = "owner" })
    local shown: BodyClip = { player = player, moment = "carry", on = carried ~= nil and carried.body == nil }
    Messages.post(BodyClip, shown)
end

-- ============================================================
-- 3. Finding what the player is looking at
-- ============================================================

-- Where a body lies: at its handle while it's dragged, else on the floor
-- under where its player fell.
local function bodySpot(dead: ServerPlayer): vector
    local handle = dead.bodyAnchor
    return if handle then handle.position else dead.position - vector.create(0, BODY_BELOW_MIDDLE, 0)
end

-- The nearest body in reach that the player is looking toward, that
-- nobody is dragging yet.
local function bodyInSight(player: ServerPlayer): ServerPlayer?
    local nearest: ServerPlayer? = nil
    local nearestDistance = settings.bodyReach
    for _, other in Players.all() do
        if other.isAlive or other.bodyAnchor ~= nil then
            continue
        end
        local toward = bodySpot(other) - player.eyePosition
        local distance = vector.magnitude(toward)
        local isAhead = distance > 0 and vector.dot(toward / distance, player.lookDirection) >= BODY_CONE
        if isAhead and distance < nearestDistance then
            nearest, nearestDistance = other, distance
        end
    end
    return nearest
end

-- The loose thing the player looks at, if it can be carried.
-- thing:allows(player) is the game's rule for whose things are
-- whose (Base's server/protection.luau says more): it says no for
-- people and the map, and for other players' things unless they
-- share them.
local function thingInSight(player: ServerPlayer): ServerEntity?
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, {
        range = settings.reach,
        ignore = { player },
    })
    local thing = if hit then hit.entity else nil
    if not thing or thing.model == HANDLE or not thing:allows(player) then
        return nil
    end
    local isTooHeavy = thing.mass > settings.heaviest
    if thing.frozen or isTooHeavy then
        return nil
    end
    return thing
end

-- ============================================================
-- 4. Picking up, putting down, tossing
-- ============================================================

-- Heavier things keep up more slowly.
local function speedFor(mass: number): number
    return math.clamp(LIGHT_SPEED * 5 / math.max(5, mass), HEAVY_SPEED, LIGHT_SPEED)
end

local function pickUpBody(player: ServerPlayer, dead: ServerPlayer)
    local options: EntitySpawnOptions = { tags = { "carry_handle" } }
    local ok, handle = pcall(Entities.spawn, HANDLE, bodySpot(dead) + vector.create(0, 0.1, 0), options)
    if not ok then
        return
    end
    dead.bodyAnchor = handle
    if player:grab(handle, { distance = HOLD_DISTANCE, strength = BODY_SPEED }) then
        setCarried(player, { body = dead, handle = handle })
    else
        dead.bodyAnchor = nil
        handle:destroy()
    end
end

local function pickUp(player: ServerPlayer)
    local thing = thingInSight(player)
    if thing and player:grab(thing, { distance = HOLD_DISTANCE, strength = speedFor(thing.mass) }) then
        setCarried(player, {})
        return
    end
    local dead = if settings.dragBodies then bodyInSight(player) else nil
    if dead then
        pickUpBody(player, dead)
    end
end

-- Lets go of whatever the player carries. A body stays where it was
-- dropped: untying it puts its player there, and the handle goes.
local function putDown(player: ServerPlayer)
    local carried = carrying[player.matchId]
    player:release()
    if carried and carried.body and carried.body:isValid() and not carried.body.isAlive then
        carried.body.bodyAnchor = nil
    end
    if carried and carried.handle and carried.handle:isValid() then
        carried.handle:destroy()
    end
    setCarried(player, nil)
end

-- Things fly a little way, thrown overhand; bodies are only let go of.
local function toss(player: ServerPlayer)
    local carried = carrying[player.matchId]
    if carried and not carried.body then
        player:throw({ speed = settings.tossSpeed })
        local thrown: BodyClip = { player = player, moment = "throw" }
        Messages.post(BodyClip, thrown)
    end
    putDown(player)
end

-- ============================================================
-- 5. Buttons
-- ============================================================
-- "fire" is left click and "aim" right click; isDown is true on press.
-- Only players carry: a character holding the tool does nothing.

Weapons.onAction(Carry, function(person, action, isDown)
    if not isDown or typeof(person) == "Character" then
        return
    end
    local player = person :: ServerPlayer
    local isCarrying = carrying[player.matchId] ~= nil
    if action == "fire" then
        if isCarrying then
            putDown(player)
        else
            pickUp(player)
        end
    elseif action == "aim" and isCarrying then
        toss(player)
    end
end)

-- ============================================================
-- 6. Cleaning up
-- ============================================================
-- Putting the tool away, dying, or leaving lets go. So does losing
-- hold some other way (the thing broke, or the body came back to life).
-- Another mod that hears the news first can take the weapon away
-- before this one does, so weapon:isValid() comes first.

Events.ActiveWeaponChanged:connect(function(player, weapon)
    local isHoldingCarry = weapon ~= nil and weapon:isValid() and weapon.name == Carry.name
    if carrying[player.matchId] and not isHoldingCarry then
        putDown(player)
    end
end)

Events.PlayerDied:connect(function(player)
    if carrying[player.matchId] then
        putDown(player)
    end
end)

Events.PlayerLeft:connect(function(player)
    if carrying[player.matchId] then
        putDown(player)
    end
    carrying[player.matchId] = nil
end)

-- With nobody carrying, nothing runs each tick.
local tickListener: Connection? = nil

local function everyTick()
    for matchId, carried in carrying do
        local player = Players.get(matchId)
        local isBodyBack = carried.body ~= nil and (not carried.body:isValid() or carried.body.isAlive)
        if player and (player.held == nil or isBodyBack) then
            putDown(player :: ServerPlayer)
        end
    end
    if next(carrying) == nil and tickListener then
        tickListener:disconnect()
        tickListener = nil
    end
end

function followCarrying()
    if next(carrying) ~= nil and not tickListener then
        tickListener = Events.FixedUpdate:connect(everyTick)
    end
end
