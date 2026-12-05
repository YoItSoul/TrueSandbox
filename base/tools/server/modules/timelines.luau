--!strict

-- ============================================================
-- The tool gun: Timeline
-- ============================================================
-- Animate things by keys, like stop motion: put a thing on your
-- timeline, pose it, key it, move the playhead along, pose it
-- again, key it again, and play. The server moves it between its
-- keys on every tick, so everyone sees the same thing, and a replay
-- records it like any moving thing.
--
--   Left click     -> puts the thing under your crosshair on your
--                     timeline and keys it at the playhead: where it
--                     is and how it's turned, and for a ragdoll where
--                     every bone is and how each is turned. A thing
--                     already on it gets a new key there instead.
--   Right click    -> play, or pause. At the end it plays from the
--                     start again.
--   Your game asks the server to show a time while you scrub
--   (client/modules/timeline_view.luau), and the server checks the
--   time and shows it to everyone on the next tick.
--
-- Between two keys a thing moves smoothly: it starts slowly, speeds
-- up, and slows down into the next key (ease in and out). It turns
-- by Rotation.blend, the shortest way between the two rotations, so
-- it never spins the long way round as blending three angles would.
--
-- Things on your timeline are frozen once it plays or shows a time,
-- so physics doesn't fight it. They stay frozen where it left them;
-- undoing the step that put a thing on gives it back the freezing it
-- had. You can only put on what the tool gun may change (the same
-- rules as every tool), and a thing you may no longer change is
-- left alone.
--
-- Adding a thing and each key are steps on your undo list.
--
-- Another server mod can work a player's timeline, like a cinematic
-- that sets up its shot, with
--
--   Messages.post("tools:timeline", { matchId = player.matchId, action = "play" })
--
-- where action is "play", "pause", "seek" with `seconds`, or "key"
-- with a thing's `id` (and `seconds` to key it there): a key as a
-- click on it would make, checked the same way and on the player's
-- undo list.
-- ============================================================

local Shared = require("../../shared/tools")

local MOST_THINGS = 24
local MOST_KEYS = 64 -- for each thing
local MOST_SECONDS = 600 -- how far along the timeline a key may be
local SAME_KEY = 1 / 120 -- seconds: a key this near the playhead is replaced
local MOST_TEXT = 80 -- letters the undo list keeps of an entry's text

-- Where a thing (or one of its bones) is, and how it's turned.
type Place = { position: vector, rotation: vector }

-- A key: the thing at that moment, and its bones by name if it's a
-- ragdoll.
type Key = { seconds: number, place: Place, bones: { [string]: Place } }

-- How a thing was frozen before it went on the timeline.
type Freezing = { frozen: boolean, bones: { [string]: boolean } }

type Thing = { entity: ServerEntity, keys: { Key }, freezing: Freezing }

-- `isDue` says the things should be shown at the playhead on the
-- next tick, after a seek or a new key.
type Timeline = { things: { Thing }, playhead: number, isPlaying: boolean, isDue: boolean }

local timelines: { [ServerPlayer]: Timeline } = {}

local function timelineOf(player: ServerPlayer): Timeline
    local timeline = timelines[player]
    if not timeline then
        timeline = { things = {}, playhead = 0, isPlaying = false, isDue = false }
        timelines[player] = timeline
    end
    return timeline
end

local function shortName(entity: ServerEntity): string
    local model = entity.model
    return string.match(model, ":(.+)$") or model
end

local function thingFor(timeline: Timeline, entity: ServerEntity): Thing?
    for _, thing in timeline.things do
        if thing.entity == entity then
            return thing
        end
    end
    return nil
end

-- The last key's time: the timeline plays up to there.
local function lengthOf(timeline: Timeline): number
    local length = 0
    for _, thing in timeline.things do
        local last = thing.keys[#thing.keys]
        if last then
            length = math.max(length, last.seconds)
        end
    end
    return length
end

-- ============================================================
-- 1. Telling your game
-- ============================================================
-- Two values only you can see: "timeline" when its things or keys
-- change or it starts or stops, and "timelinePlayhead" on each tick
-- it moves. Your game draws the strip from them.

local function share(player: ServerPlayer)
    local timeline = timelineOf(player)
    local things: { JsonValue } = {}
    for _, thing in timeline.things do
        local seconds: { JsonValue } = {}
        for _, key in thing.keys do
            table.insert(seconds, key.seconds)
        end
        local row: JsonValue = { name = shortName(thing.entity), keys = seconds }
        table.insert(things, row)
    end
    player:setValue("timeline", { things = things, length = lengthOf(timeline), playing = timeline.isPlaying }, { visibleTo = "owner" })
    player:setValue("timelinePlayhead", timeline.playhead, { visibleTo = "owner" })
end

-- ============================================================
-- 2. Keys, and what's between them
-- ============================================================

local function keyNow(entity: ServerEntity, seconds: number): Key
    local bones: { [string]: Place } = {}
    for _, bone in entity.bones do
        bones[bone.name] = { position = bone.position, rotation = bone.rotation }
    end
    return { seconds = seconds, place = { position = entity.position, rotation = entity.rotation }, bones = bones }
end

local function freezingOf(entity: ServerEntity): Freezing
    local bones: { [string]: boolean } = {}
    for _, bone in entity.bones do
        bones[bone.name] = bone.frozen
    end
    return { frozen = entity.frozen, bones = bones }
end

local function unfreeze(entity: ServerEntity, freezing: Freezing)
    entity.frozen = freezing.frozen
    for _, bone in entity.bones do
        bone.frozen = freezing.bones[bone.name] == true
    end
end

-- Slow out of a key, fast in the middle, slow into the next.
local function eased(share: number): number
    return share * share * (3 - 2 * share)
end

local function between(from: Place, to: Place, share: number): Place
    return {
        position = vector.lerp(from.position, to.position, share),
        rotation = Rotation.blend(from.rotation, to.rotation, share),
    }
end

-- The two keys either side of `seconds`, and how far along from the
-- first to the second (eased). Before the first key or after the
-- last, both are that key.
local function keysAround(keys: { Key }, seconds: number): (Key, Key, number)
    if seconds <= keys[1].seconds then
        return keys[1], keys[1], 0
    end
    for index = 2, #keys do
        local before, after = keys[index - 1], keys[index]
        if seconds <= after.seconds then
            return before, after, eased((seconds - before.seconds) / (after.seconds - before.seconds))
        end
    end
    local last = keys[#keys]
    return last, last, 0
end

-- Puts the thing where its keys say it is at `seconds`, frozen.
local function show(thing: Thing, seconds: number)
    if #thing.keys == 0 then
        return
    end
    local before, after, share = keysAround(thing.keys, seconds)
    local entity = thing.entity
    local place = between(before.place, after.place, share)
    entity.frozen = true
    entity.position = place.position
    entity.rotation = place.rotation
    for _, bone in entity.bones do
        local from, to = before.bones[bone.name], after.bones[bone.name]
        if from and to then
            local bonePlace = between(from, to, share)
            bone.frozen = true
            bone.position = bonePlace.position
            bone.rotation = bonePlace.rotation
        end
    end
end

-- ============================================================
-- 3. Clicks, and the undo list
-- ============================================================

local function undoable(player: ServerPlayer, entity: ServerEntity, text: string, undo: () -> ())
    Undo.add(player, {
        text = string.sub(text, 1, MOST_TEXT),
        entities = { entity },
        undo = function()
            if player:isValid() then
                undo()
                share(player)
            end
        end,
    })
end

-- "2 s", "1.5 s", "0.25 s".
local function secondsText(seconds: number): string
    local text = string.gsub(string.format("%.2f", seconds), "%.?0+$", "")
    return `{text} s`
end

-- A new thing goes on with its first key at the playhead.
local function addThing(player: ServerPlayer, timeline: Timeline, entity: ServerEntity)
    local thing = { entity = entity, keys = { keyNow(entity, timeline.playhead) }, freezing = freezingOf(entity) }
    table.insert(timeline.things, thing)
    undoable(player, entity, `Timeline: add {shortName(entity)}`, function()
        local index = table.find(timeline.things, thing)
        if index then
            table.remove(timeline.things, index)
            if entity:isValid() then
                unfreeze(entity, thing.freezing)
            end
        end
    end)
end

-- A key at the playhead, replacing one already there.
local function addKey(player: ServerPlayer, timeline: Timeline, thing: Thing): boolean
    local keys = table.clone(thing.keys)
    local key = keyNow(thing.entity, timeline.playhead)
    for index = #keys, 1, -1 do
        if math.abs(keys[index].seconds - key.seconds) <= SAME_KEY then
            table.remove(keys, index)
        end
    end
    if #keys >= MOST_KEYS then
        Messages.post("chat:tell", { matchId = player.matchId, text = `A thing has at most {MOST_KEYS} keys.` })
        return false
    end
    table.insert(keys, key)
    table.sort(keys, function(a: Key, b: Key): boolean
        return a.seconds < b.seconds
    end)
    local before = thing.keys
    thing.keys = keys
    undoable(player, thing.entity, `Timeline: key {shortName(thing.entity)} at {secondsText(key.seconds)}`, function()
        thing.keys = before
        timeline.isDue = true
    end)
    return true
end

-- Puts a thing on the timeline with a key, or keys it again.
local function keyThing(player: ServerPlayer, entity: ServerEntity): boolean
    local timeline = timelineOf(player)
    local thing = thingFor(timeline, entity)
    if thing then
        if not addKey(player, timeline, thing) then
            return false
        end
    elseif #timeline.things >= MOST_THINGS then
        Messages.post("chat:tell", { matchId = player.matchId, text = `A timeline has at most {MOST_THINGS} things.` })
        return false
    else
        addThing(player, timeline, entity)
    end
    share(player)
    return true
end

-- A left click. Says it did something, so the tool gun waits a
-- moment before the next.
local function use(player: ServerPlayer, reach: number): boolean
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, { range = reach, ignore = { player } })
    local entity = if hit then hit.entity else nil
    if not entity or not entity:allows(player) then
        return false
    end
    return keyThing(player, entity)
end

local function letGo(_player: ServerPlayer) end

-- ============================================================
-- 4. Playing, pausing, and showing a time
-- ============================================================

local function setPlaying(player: ServerPlayer, isPlaying: boolean)
    local timeline = timelineOf(player)
    if isPlaying and timeline.playhead >= lengthOf(timeline) then
        timeline.playhead = 0
    end
    timeline.isPlaying = isPlaying
    timeline.isDue = true
    share(player)
end

-- A right click.
local function play(player: ServerPlayer)
    setPlaying(player, not timelineOf(player).isPlaying)
end

local function seek(player: ServerPlayer, seconds: number)
    local timeline = timelineOf(player)
    timeline.playhead = math.clamp(seconds, 0, MOST_SECONDS)
    timeline.isDue = true
    player:setValue("timelinePlayhead", timeline.playhead, { visibleTo = "owner" })
end

local function isTime(seconds: unknown): boolean
    return type(seconds) == "number" and seconds == seconds
end

-- What your game may ask, and what another mod may post. A time has
-- to be a real number; anything else does nothing.
local function act(player: ServerPlayer, action: unknown, seconds: unknown)
    if action == "play" or action == "pause" then
        setPlaying(player, action == "play")
    elseif action == "seek" and isTime(seconds) then
        seek(player, seconds :: number)
    end
end

Net.listen(Shared.TimelineAct, function(player, request)
    act(player, request.action, request.seconds)
end)

Messages.listen("tools:timeline", function(data: any)
    local player = if type(data) == "table" and type(data.matchId) == "string" then Players.get(data.matchId) else nil
    if not player then
        return
    elseif data.action ~= "key" then
        act(player, data.action, data.seconds)
        return
    end
    -- Only another mod keys by id: a player's own game has to aim.
    local entity = if type(data.id) == "number" then Entities.get(data.id) else nil
    if entity and entity:allows(player) then
        if isTime(data.seconds) then
            seek(player, data.seconds)
        end
        keyThing(player, entity)
    end
end)

-- Things that are gone, or that you may no longer change, come off
-- the timeline.
local function dropLost(player: ServerPlayer, timeline: Timeline): boolean
    local dropped = false
    for index = #timeline.things, 1, -1 do
        local entity = timeline.things[index].entity
        if not entity:isValid() or not entity:allows(player) then
            table.remove(timeline.things, index)
            dropped = true
        end
    end
    return dropped
end

-- Every tick, on the game's fixed clock: a playing timeline moves on
-- by the tick's seconds and stops at its last key.
Events.FixedUpdate:connect(function(seconds)
    for player, timeline in timelines do
        if not player:isValid() then
            continue
        end
        if dropLost(player, timeline) then
            share(player)
        end
        if not timeline.isPlaying and not timeline.isDue then
            continue
        end
        if timeline.isPlaying then
            local length = lengthOf(timeline)
            timeline.playhead = math.min(timeline.playhead + seconds, length)
            if timeline.playhead >= length then
                timeline.isPlaying = false
                share(player)
            end
            player:setValue("timelinePlayhead", timeline.playhead, { visibleTo = "owner" })
        end
        timeline.isDue = false
        for _, thing in timeline.things do
            show(thing, timeline.playhead)
        end
    end
end)

Events.PlayerLeft:connect(function(player)
    timelines[player] = nil
end)

return table.freeze({
    use = use,
    letGo = letGo,
    play = play,
})
