--!strict

-- ============================================================
-- What bodies do when things happen to them
-- ============================================================
-- Everyone sees these on your body, players and characters alike:
--
--   Hit                      -> a flinch where it hit: head, chest,
--                               stomach, or the shoulder on that side
--   A big hit (25 or more)   -> knocked back
--   Using something (E)      -> a hand reaches out
--   Opening a door (doors)   -> a push
--   Throwing a weapon        -> an overhand throw (any weapon tagged
--                               "thrown", like the stun grenade)
--   Picking up (carry)       -> a reach down, then both arms held out
--                               in front while carrying
--   Drinking or eating       -> when a mod asks (below), for health
--                               items and the like
--
-- The clips come from the Universal Animation Library (base mod
-- "ual"), so they fit every humanoid body. A body with a clip of its
-- own by the moment's name (flinch, knockback, interact, push, throw,
-- pickUp, carry, drink, consume) plays that instead. A body that isn't humanoid, or a game without the
-- ual mod, just doesn't move for these.
--
-- Standing, walking, running, crouching, jumping, landing, swimming,
-- sitting, driving, and talking aren't here: every body gets those
-- from the game itself (Animation.setMoveClips, on the client,
-- changes them).
--
-- A game mode changes the clips, or turns them all off, on the
-- server:
--
--   Messages.post("base:body_clips", { on = false })
--   Messages.post("base:body_clips", { throw = "my_mod:Throw", hitHead = "" })
--
-- "" turns one off. Any you leave out stay as they were.
--
-- Other mods ask for a throw, a drink, a bite, or carrying, by
-- message:
--
--   Messages.post("base:body_clip", { player = player, moment = "throw" })
--   Messages.post("base:body_clip", { player = player, moment = "drink" })
--   Messages.post("base:body_clip", { player = player, moment = "consume" })
--   Messages.post("base:body_clip", { player = player, moment = "carry", on = false })
-- ============================================================

local settings = {
    on = true,
    hitHead = "ual:Hit_Head",
    hitChest = "ual:Hit_Chest",
    hitStomach = "ual:Hit_Stomach",
    hitLeftArm = "ual:Hit_Shoulder_L",
    hitRightArm = "ual:Hit_Shoulder_R",
    knockback = "ual:Hit_Knockback",
    interact = "ual:Interact",
    push = "ual:Push_Enter",
    throw = "ual:OverhandThrow",
    pickUp = "ual:PickUp_Table",
    carry = "ual:Walk_Carry_Loop",
    drink = "ual:Drink",
    consume = "ual:Consume",
}

Messages.takeSettings("base:body_clips", settings)

-- Each moment has a layer of its own, over the body's moving clips,
-- the hand's (4), and emotes (5). `bones` keeps each to the upper
-- body, so legs keep walking: Spine brings the back, arms, and head,
-- and the shoulders bring only the arms.
local CARRY_LAYER = 3
local ACTION_LAYER = 6
local FLINCH_LAYER = 7
local FADE = 0.15

local UPPER_BODY = { "Spine" }
local ARMS = { "LeftShoulder", "RightShoulder" }

local FLINCHING: AnimationPlayOptions =
    { layer = FLINCH_LAYER, blendSeconds = 0.05, bones = UPPER_BODY, additive = true }
local REACHING: AnimationPlayOptions = { layer = ACTION_LAYER, blendSeconds = FADE, bones = UPPER_BODY }
local THROWING: AnimationPlayOptions = { layer = ACTION_LAYER, blendSeconds = 0.05, bones = UPPER_BODY }
local CARRYING: AnimationPlayOptions =
    { layer = CARRY_LAYER, looping = true, blendSeconds = FADE, bones = ARMS }

-- A shotgun lands many hits at once; one flinch is enough.
local FLINCH_EVERY = 0.15
-- Health points in one hit that knock a body back instead of a flinch.
local BIG_HIT = 25

-- ============================================================
-- 1. Playing a clip
-- ============================================================

-- Which clip to play: the body's own by the moment's name if it has
-- one, else the chosen clip if this body can play it. Animation.clips
-- lists both: the body's own by plain names, and the animation packs'
-- that fit it by "mod:clip" names. Neither (a game without the ual
-- mod, say) plays nothing, and says nothing.
local function clipFor(person: Person, moment: string, clip: string): string?
    local canPlay = false
    for _, known in Animation.clips(person) do
        if known.name == moment then
            return moment
        end
        canPlay = canPlay or known.name == clip
    end
    return if canPlay then clip else nil
end

type Options = AnimationPlayOptions

local hasWarned = false

-- A body that isn't humanoid (Animation.rigOf says nil) has no back
-- or arms by those names, so it's left alone.
local function play(person: Person, moment: string, clip: string, options: Options): AnimationTrack?
    if not settings.on or clip == "" or not Animation.rigOf(person) then
        return nil
    end
    local chosen = clipFor(person, moment, clip)
    if not chosen then
        return nil
    end
    local ok, track = pcall(Animation.play, person, chosen, options)
    if not ok then
        if not hasWarned then
            hasWarned = true
            Log.warn(`A body clip didn't play: {track}`)
        end
        return nil
    end
    return track
end

-- A clip that doesn't loop holds its last frame until it's stopped,
-- so these stop themselves as they end, unless something else has
-- taken their layer by then.
local function playOnce(person: Person, moment: string, clip: string, options: Options)
    local track = play(person, moment, clip, options)
    if track then
        local playing: AnimationTrack = track
        Timers.after(math.max(0, playing.duration - FADE), function()
            if playing.isPlaying then
                playing:stop(FADE)
            end
        end)
    end
end

-- ============================================================
-- 2. Hits
-- ============================================================
-- Arms and hands flinch at the shoulder on the side they were hit,
-- found from where the hit landed. Legs and feet flinch low, like
-- the stomach. The flinch is added onto whatever the body plays
-- (`additive`), so a running body flinches as it runs.

-- People by matchId, and characters by their entity's id.
local function keyOf(person: Person): string
    if typeof(person) == "Character" then
        return `character {(person :: Character).entity.id}`
    end
    return (person :: ServerPlayer).matchId
end

local flinchedAt: { [string]: number } = {}

local function sideOf(person: Person, point: vector): string
    local right = vector.cross(person.lookDirection, vector.create(0, 1, 0))
    return if vector.dot(point - person.position, right) > 0 then "hitRightArm" else "hitLeftArm"
end

local function flinchClipFor(person: Person, part: BodyPart, point: vector): string
    if part == "head" or part == "neck" then
        return settings.hitHead
    elseif part == "chest" then
        return settings.hitChest
    elseif part == "arm" or part == "hand" then
        return (settings :: any)[sideOf(person, point)]
    end
    return settings.hitStomach
end

local function flinch(person: Person, amount: number, part: BodyPart, point: vector)
    local now = Timers.now()
    local key = keyOf(person)
    local isTooSoon = now - (flinchedAt[key] or -math.huge) < FLINCH_EVERY
    if amount <= 0 or not person.isAlive or isTooSoon then
        return
    end
    flinchedAt[key] = now
    if amount >= BIG_HIT then
        playOnce(person, "knockback", settings.knockback, FLINCHING)
    else
        playOnce(person, "flinch", flinchClipFor(person, part, point), FLINCHING)
    end
end

Events.PlayerDamaged:connect(function(player, amount, hit)
    if hit then
        flinch(player, amount, hit.bodyPart, hit.point)
    end
end)

Events.CharacterDamaged:connect(function(character, amount, hit)
    if hit then
        flinch(character, amount, hit.bodyPart, hit.point)
    end
end)

-- ============================================================
-- 3. Using, throwing, and carrying
-- ============================================================

local function throw(person: Person)
    playOnce(person, "throw", settings.throw, THROWING)
end

local carrying: { [string]: boolean } = {}

local function carry(player: ServerPlayer, isCarrying: boolean)
    local isShown = carrying[player.matchId] == true
    if isCarrying and not isShown then
        playOnce(player, "pickUp", settings.pickUp, REACHING)
        carrying[player.matchId] = play(player, "carry", settings.carry, CARRYING) ~= nil or nil
    elseif not isCarrying and isShown then
        carrying[player.matchId] = nil
        Animation.stop(player, { layer = CARRY_LAYER, blendSeconds = FADE })
    end
end

-- Pressing use on something: a button, a crate. Getting into a seat
-- this way isn't a reach. A door the doors mod opens is a push
-- instead: its "doors:opened" may come before or after this, in the
-- same tick, so whichever is second knows from pushedAt.
local pushedAt: { [string]: number } = {}

Events.PlayerUsed:connect(function(player, entity)
    local isPushing = pushedAt[player.matchId] == Timers.now()
    if entity and player.isAlive and player.seat == nil and not isPushing then
        playOnce(player, "interact", settings.interact, REACHING)
    end
end)

type DoorOpened = { door: ServerEntity?, player: ServerPlayer? }

local DoorOpened: MessageDescriptor<DoorOpened> = Messages.define("doors:opened", {
    door = "entity",
    player = "player?",
})

Messages.listen(DoorOpened, function(data: DoorOpened)
    local player = data.player
    if player and player.isAlive and player.seat == nil then
        pushedAt[player.matchId] = Timers.now()
        playOnce(player, "push", settings.push, REACHING)
    end
end)

local function isThrown(weapon: ServerWeapon): boolean
    return table.find(weapon.tags, "thrown") ~= nil
end

Events.WeaponFired:connect(function(player, weapon)
    if isThrown(weapon) then
        throw(player)
    end
end)

Events.CharacterFired:connect(function(character, weapon)
    if isThrown(weapon) then
        throw(character)
    end
end)

type BodyClip = { player: ServerPlayer?, moment: string, on: boolean? }

local BodyClip: MessageDescriptor<BodyClip> = Messages.define("base:body_clip", {
    player = "player?",
    moment = "string",
    on = "boolean?",
})

Messages.listen(BodyClip, function(data: BodyClip)
    local player = data.player
    if not player then
        return
    end
    if data.moment == "throw" then
        throw(player)
    elseif data.moment == "drink" or data.moment == "consume" then
        playOnce(player, data.moment, (settings :: any)[data.moment], REACHING)
    elseif data.moment == "carry" then
        carry(player, data.on ~= false)
    end
end)

-- ============================================================
-- 4. Cleaning up
-- ============================================================

Events.PlayerDied:connect(function(player)
    carrying[player.matchId] = nil
end)

Events.PlayerLeft:connect(function(player)
    carrying[player.matchId] = nil
    flinchedAt[player.matchId] = nil
    pushedAt[player.matchId] = nil
end)

Events.CharacterDied:connect(function(character)
    flinchedAt[keyOf(character)] = nil
end)
