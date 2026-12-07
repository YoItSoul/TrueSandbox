--!strict

-- ============================================================
-- One zombie's mind
-- ============================================================
-- A zombie climbs out of the ground, then goes for the nearest living
-- person it knows of who isn't a zombie: someone it sees, hears (a
-- gunshot carries far), or another zombie saw. Close enough, it stops
-- and attacks; the hit lands partway through the clip, only if the
-- target is still in reach and in front. With no one to chase it
-- stands, then wanders a little. All of this runs on the server; each
-- player's game only shows what it does.

local Kinds = require("../../shared/kinds")
local Settings = require("./settings")

export type Kind = Kinds.Kind
export type Target = ServerPlayer | Character

export type Zombie = {
    character: Character,
    kind: Kind,
    home: vector,
    busyUntil: number,
    hitAt: number?,
    target: Target?,
    nextAttackAt: number,
    chasing: vector?,
    wanderAt: number,
    flinchUntil: number?,
}

local ATTACK_LAYER = 1
local FLINCH_LAYER = 2
-- How far the target may move before the zombie looks for a new route.
local REROUTE_METERS = 1.0
-- The hit also lands this far past reach, for a target backing away.
local REACH_SLACK = 0.4
-- How far off straight ahead (as a dot product) a target still counts
-- as in front.
local IN_FRONT = 0.3

local durations: { [string]: number } = {}

local function durationOf(character: Character, clip: string): number
    local known = durations[clip]
    if known then
        return known
    end
    for _, each in Animation.clips(character) do
        durations[each.name] = each.duration
    end
    return durations[clip] or 1
end

local function flat(direction: vector): vector
    local level = vector.create(direction.x, 0, direction.z)
    return if vector.magnitude(level) > 0.001 then vector.normalize(level) else vector.zero
end

local function isAlive(target: Target): boolean
    return (target :: any).isAlive == true
end

local function isPrey(zombie: Zombie, target: Target): boolean
    return isAlive(target) and zombie.character:relationTo(target) ~= "friend"
end

local function distanceTo(zombie: Zombie, target: Target): number
    return vector.magnitude(target.position - zombie.character.position)
end

-- The nearest living person it remembers, those in sight first.
local function pickTarget(zombie: Zombie): Target?
    local best: Target? = nil
    local bestScore = math.huge
    for _, target in zombie.character:knownTargets() do
        local memory = zombie.character:memoryOf(target)
        if memory and isPrey(zombie, target) then
            local score = vector.magnitude(memory.position - zombie.character.position)
            score += if memory.isInSight then 0 else 20
            if score < bestScore then
                best, bestScore = target, score
            end
        end
    end
    return best
end

local function attack(zombie: Zombie, target: Target, now: number)
    local rules = Settings.KINDS[zombie.kind]
    local seconds = durationOf(zombie.character, rules.attack)
    zombie.character:stopMoving()
    zombie.chasing = nil
    zombie.character:lookAt(target.position)
    Animation.play(zombie.character, rules.attack, { layer = ATTACK_LAYER, blendSeconds = 0.1 })
    zombie.busyUntil = now + seconds
    zombie.hitAt = now + seconds * Settings.HIT_AT
    zombie.nextAttackAt = now + math.max(seconds, rules.attackSeconds)
end

local function landHit(zombie: Zombie)
    local target = zombie.target
    zombie.hitAt = nil
    if not target or not isAlive(target) then
        return
    end
    local rules = Settings.KINDS[zombie.kind]
    local toward = target.position - zombie.character.position
    local isInReach = vector.magnitude(toward) <= rules.reach + REACH_SLACK
    local isInFront = vector.dot(flat(toward), flat(zombie.character.lookDirection)) >= IN_FRONT
    if isInReach and isInFront then
        Damage.deal(target, rules.damage, { attacker = zombie.character, direction = flat(toward) })
    end
end

local function chase(zombie: Zombie, target: Target)
    local memory = zombie.character:memoryOf(target)
    local goal = if memory and not memory.isInSight then memory.position else target.position
    local last = zombie.chasing
    if last and vector.magnitude(goal - last) < REROUTE_METERS and zombie.character.isMoving then
        return
    end
    zombie.chasing = goal
    zombie.character:lookAt(nil)
    zombie.character:moveTo(goal, { run = true })
end

local function wander(zombie: Zombie, now: number)
    if now < zombie.wanderAt then
        return
    end
    local wait = Settings.WANDER_EVERY
    zombie.wanderAt = now + wait[1] + math.random() * (wait[2] - wait[1])
    local angle = math.random() * math.pi * 2
    local away = vector.create(math.cos(angle), 0, math.sin(angle)) * (math.random() * Settings.WANDER_RADIUS)
    zombie.chasing = nil
    zombie.character:moveTo(zombie.home + away)
end

local function endAttack(zombie: Zombie)
    Animation.stop(zombie.character, { layer = ATTACK_LAYER, blendSeconds = 0.2 })
    zombie.busyUntil = 0
end

local function think(zombie: Zombie, now: number)
    if zombie.flinchUntil and now >= zombie.flinchUntil then
        zombie.flinchUntil = nil
        Animation.stop(zombie.character, { layer = FLINCH_LAYER, blendSeconds = 0.15 })
    end
    if zombie.hitAt and now >= zombie.hitAt then
        landHit(zombie)
    end
    if now < zombie.busyUntil then
        return
    end
    if zombie.busyUntil > 0 then
        endAttack(zombie)
    end
    local target = pickTarget(zombie)
    zombie.target = target
    if not target then
        wander(zombie, now)
        return
    end
    local memory = zombie.character:memoryOf(target)
    local isClose = distanceTo(zombie, target) <= Settings.KINDS[zombie.kind].reach
    if isClose and memory and memory.isInSight and now >= zombie.nextAttackAt then
        attack(zombie, target, now)
    elseif not isClose then
        chase(zombie, target)
    else
        zombie.character:lookAt(target.position)
    end
end

-- A new zombie: its body, senses and moves, then the climb out of the
-- ground, during which it does nothing else. One coming back from a
-- save (`isRisen`) is up already.
local function spawn(position: vector, kind: Kind, body: string?, now: number, isRisen: boolean?): Zombie
    local rules = Settings.KINDS[kind]
    local character = Characters.spawn(position, {
        name = "Zombie",
        health = rules.health,
        model = body,
        simple = Settings.SIMPLE,
    })
    character.side = Settings.SIDE
    character.squad = Settings.SIDE
    character.notices = "everyone"
    character.sightRange = Settings.SIGHT_RANGE
    character.viewAngle = Settings.VIEW_ANGLE
    character.hearingRange = Settings.HEARING_RANGE
    character.memorySeconds = Settings.MEMORY_SECONDS
    character.turnSpeed = Settings.TURN_SPEED
    character.walkSpeed = rules.walkSpeed
    character.runSpeed = rules.runSpeed
    character.entity:addTag("zombie")
    Animation.setMoves(character, Kinds.MOVES[kind])
    local rising = if isRisen then 0 else durationOf(character, Settings.RISE_CLIP)
    if not isRisen then
        Animation.play(character, Settings.RISE_CLIP, { layer = ATTACK_LAYER, blendSeconds = 0 })
    end
    return {
        character = character,
        kind = kind,
        home = position,
        busyUntil = now + rising,
        hitAt = nil,
        target = nil,
        nextAttackAt = now + rising,
        chasing = nil,
        wanderAt = now + rising + Settings.WANDER_EVERY[1],
        flinchUntil = nil,
    }
end

-- A hit flinches the top half for a moment; it keeps coming.
local function flinch(zombie: Zombie, now: number)
    local clips = Settings.FLINCH_CLIPS
    local clip = clips[math.random(1, #clips)]
    Animation.play(zombie.character, clip, {
        layer = FLINCH_LAYER,
        bones = Settings.FLINCH_BONES,
        blendSeconds = 0.05,
        looping = false,
    })
    zombie.flinchUntil = now + durationOf(zombie.character, clip)
end

return table.freeze({
    spawn = spawn,
    think = think,
    flinch = flinch,
})
