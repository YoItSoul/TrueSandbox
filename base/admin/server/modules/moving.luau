--!strict

-- ============================================================
-- Admin: moving, freezing, and cleaning up after people
-- ============================================================
--   bring    puts someone just in front of you
--   goto     puts you just in front of them
--   return   sends someone back to where they were before the
--            last bring or goto moved them
--   freeze   they can't move, and their shots do no harm, until
--            unfrozen (they can still look around and talk)
--   cleanup  removes everything they own: whatever they spawned
--            from the spawn menu or a tool (entity.owner)
--
-- Freezing sets the player's speeds and jump to 0 and puts the
-- game mode's own numbers back afterwards. The server moves
-- players, so a frozen player's game can't walk them anywhere.
-- ============================================================

local Actions = require("./actions")
local AdminLog = require("./admin_log")
local Telling = require("./telling")
local Told = require("../../shared/told")

local BRING_DISTANCE = 1.5
local BODY_ROOM = 0.6
local SIDE_STEP = 1.0
local TIDY_EVERY = 256
type Speeds = {
    read walk: number,
    read run: number,
    read crouch: number,
    read jump: number,
    read swim: number,
}

local STILL: Speeds = table.freeze({ walk = 0, run = 0, crouch = 0, jump = 0, swim = 0 })

local frozenSpeeds: { [string]: Speeds } = {}
local sentFrom: { [string]: vector } = {}
local owned: { [string]: { ServerEntity } } = {}

-- ============================================================
-- 1. Teleports
-- ============================================================

-- A spot on the floor in front of someone, short of any wall, with
-- sideways steps so several people brought at once don't stack.
local function spotInFront(player: ServerPlayer, place: number): vector
    local look = player.lookDirection
    local flat = vector.create(look.x, 0, look.z)
    flat = if vector.magnitude(flat) > 0.01 then vector.normalize(flat) else vector.create(0, 0, -1)
    local hit =
        Physics.raycast(player.eyePosition, flat, { range = BRING_DISTANCE, ignore = { player } })
    local distance = if hit then math.max(0, hit.distance - BODY_ROOM) else BRING_DISTANCE
    local side = vector.create(-flat.z, 0, flat.x)
    local step = (if place % 2 == 0 then 1 else -1) * (place // 2) * SIDE_STEP
    return player.position + flat * distance + side * step
end

local function move(target: ServerPlayer, position: vector)
    sentFrom[target.matchId] = target.position
    target:teleport(position)
end

local function bring(actor: ServerPlayer?, targets: { ServerPlayer }): Telling.Said
    if not actor then
        return Told.make("bring puts people in front of you, so it only works in the game.")
    end
    local brought = {}
    for _, target in targets do
        if target ~= actor and not Actions.gate(actor, "teleport", target) then
            move(target, spotInFront(actor, #brought + 1))
            table.insert(brought, target.name)
        end
    end
    if #brought == 0 then
        return Actions.gate(actor, "teleport", targets[1]) or Told.make("Nobody to bring.")
    end
    local names = table.concat(brought, ", ")
    AdminLog.record(`{AdminLog.who(actor)} brought {names}`)
    AdminLog.publish(actor, `brought {names}`)
    Telling.tellStaff(Told.make("{by} brought {names}.", { by = actor.name, names = names }))
    return Told.make("Brought {names}.", { names = names })
end

local function goTo(actor: ServerPlayer?, target: ServerPlayer): Telling.Said
    if not actor then
        return Told.make("goto moves you, so it only works in the game.")
    end
    local problem = Actions.gate(actor, "teleport", nil)
    if problem then
        return problem
    end
    move(actor, spotInFront(target, 0))
    AdminLog.record(`{AdminLog.who(actor)} went to {AdminLog.who(target)}`)
    AdminLog.publish(actor, `went to {target.name}`)
    return Told.make("Went to {name}.", { name = target.name })
end

local function sendBack(actor: ServerPlayer?, target: ServerPlayer): Telling.Said
    local problem = Actions.gate(actor, "teleport", target)
    local from = sentFrom[target.matchId]
    if problem or not from then
        return problem or Told.make("{name} hasn't been moved by an admin.", { name = target.name })
    end
    sentFrom[target.matchId] = nil
    target:teleport(from)
    AdminLog.record(`{AdminLog.who(actor)} sent {AdminLog.who(target)} back`)
    AdminLog.publish(actor, `sent {target.name} back`)
    return Told.make("Sent {name} back.", { name = target.name })
end

-- ============================================================
-- 2. Freezing
-- ============================================================

local function speedsOf(player: ServerPlayer): Speeds
    return {
        walk = player.walkSpeed,
        run = player.runSpeed,
        crouch = player.crouchSpeed,
        jump = player.jumpHeight,
        swim = player.swimSpeed,
    }
end

local function setSpeeds(player: ServerPlayer, speeds: Speeds)
    player.walkSpeed = speeds.walk
    player.runSpeed = speeds.run
    player.crouchSpeed = speeds.crouch
    player.jumpHeight = speeds.jump
    player.swimSpeed = speeds.swim
end

local function freeze(actor: ServerPlayer?, target: ServerPlayer): Telling.Said
    local problem = Actions.gate(actor, "freeze", target)
    if problem or frozenSpeeds[target.matchId] then
        return problem or Told.make("{name} is already frozen.", { name = target.name })
    end
    frozenSpeeds[target.matchId] = speedsOf(target)
    setSpeeds(target, STILL)
    AdminLog.record(`{AdminLog.who(actor)} froze {AdminLog.who(target)}`)
    AdminLog.publish(actor, `froze {target.name}`)
    Telling.announce(Told.make("{by} froze {name}.", { by = Actions.byWho(actor), name = target.name }))
    return Told.answer("Froze {name}.", { name = target.name })
end

local function unfreeze(actor: ServerPlayer?, target: ServerPlayer): Telling.Said
    local problem = Actions.gate(actor, "freeze", target, true)
    local speeds = frozenSpeeds[target.matchId]
    if problem or not speeds then
        return problem or Told.make("{name} isn't frozen.", { name = target.name })
    end
    frozenSpeeds[target.matchId] = nil
    setSpeeds(target, speeds)
    AdminLog.record(`{AdminLog.who(actor)} unfroze {AdminLog.who(target)}`)
    AdminLog.publish(actor, `unfroze {target.name}`)
    Telling.announce(Told.make("{by} unfroze {name}.", { by = Actions.byWho(actor), name = target.name }))
    return Told.answer("Unfroze {name}.", { name = target.name })
end

local function isFrozen(player: ServerPlayer): boolean
    return frozenSpeeds[player.matchId] ~= nil
end

-- A game mode may set speeds again when someone respawns; a frozen
-- player stays frozen.
local function keepFrozen(player: ServerPlayer)
    if isFrozen(player) then
        setSpeeds(player, STILL)
    end
end

-- ============================================================
-- 3. Cleaning up
-- ============================================================

-- Things that were removed since are dropped from the list now and
-- then, so a player who builds and breaks all day doesn't grow it
-- for ever.
local function stillThere(list: { ServerEntity }): { ServerEntity }
    local kept = {}
    for _, entity in list do
        if entity:isValid() then
            table.insert(kept, entity)
        end
    end
    return kept
end

local function noteOwned(entity: ServerEntity)
    local owner = if entity:isValid() then entity.owner else nil
    if not owner then
        return
    end
    local list = owned[owner.matchId] or {}
    table.insert(list, entity)
    if #list % TIDY_EVERY == 0 then
        list = stillThere(list)
    end
    owned[owner.matchId] = list
end

local function cleanup(actor: ServerPlayer?, target: ServerPlayer): Telling.Said
    local problem = Actions.gate(actor, "cleanup", target)
    if problem then
        return problem
    end
    local removed = 0
    for _, entity in owned[target.matchId] or {} do
        if entity:isValid() and entity.owner == target then
            entity:destroy()
            removed += 1
        end
    end
    owned[target.matchId] = nil
    AdminLog.record(`{AdminLog.who(actor)} cleaned up {removed} things of {AdminLog.who(target)}`)
    AdminLog.publish(actor, `cleaned up {removed} of {target.name}'s things`)
    Telling.announce(Told.make("{by} cleaned up {name}'s things.", { by = Actions.byWho(actor), name = target.name }))
    return Told.make("Removed {count} of {name}'s things.", { count = removed, name = target.name })
end

local function forget(player: ServerPlayer)
    frozenSpeeds[player.matchId] = nil
    sentFrom[player.matchId] = nil
    owned[player.matchId] = nil
end

return table.freeze({
    bring = bring,
    goTo = goTo,
    sendBack = sendBack,
    freeze = freeze,
    unfreeze = unfreeze,
    isFrozen = isFrozen,
    keepFrozen = keepFrozen,
    noteOwned = noteOwned,
    cleanup = cleanup,
    forget = forget,
})
