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
--
-- Your game turns keys into requests (client/modules/timeline_view.luau),
-- and the server checks each one and shows the result to everyone on
-- the next tick:
--
--   scrub          show a time
--   + Shift        drag the keys at the playhead along with it
--   + Alt          drag copies of them, leaving the keys where they were
--   remove         take the keys at the playhead off
--   ease           change how they ease into the next key: smooth,
--                  straight, or hold
--
-- An edit works on the keys at the playhead of the thing you aim at,
-- if it's on your timeline, or of every thing on it if not.
--
-- What a key holds and how things blend between keys are in
-- server/modules/timeline_keys.luau.
--
-- You can have up to 8 shots, each a timeline of its own (section 6),
-- and they're kept with Sandbox's autosave (section 7, and
-- server/modules/timeline_saving.luau).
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
local Keys = require("./timeline_keys")
local Saving = require("./timeline_saving")

type Key = Keys.Key
type Thing = Keys.Thing
type Freezing = Keys.Freezing

local MOST_THINGS = 24
local MOST_KEYS = 64 -- for each thing
local MOST_SECONDS = 600 -- how far along the timeline a key may be
local SAME_KEY = 1 / 120 -- seconds: a key this near the playhead is replaced
local MOST_TEXT = 80 -- letters the undo list keeps of an entry's text
local MOST_SHOTS = 8
-- Whose saved shots these are when the player has no accountId: the
-- host of a game nobody else can join yet, whose shots go back to
-- whoever brings the build back.
local HOST = "host"
local PICK_REACH = 300 -- meters, for the thing an edit works on
local DRAG_GAP = 0.5 -- seconds without a step before a drag is over
-- Things with onion skin at once when your game shows them all: two
-- ghosts each, and a mod has 32 previews, which Paste's ghost shares.
local MOST_ONION = 12

-- A drag in progress: the keys it carries, where the playhead was
-- left, and when the last step came (Timers.now).
type Picked = { thing: Thing, key: Key }
type Drag = { picked: { Picked }, isCopy: boolean, at: number, when: number }

-- `isDue` says the things should be shown at the playhead on the
-- next tick, after a seek or an edit.
-- `focus` is the thing you last keyed or aimed an edit at.
type Timeline = { things: { Thing }, playhead: number, isPlaying: boolean, isDue: boolean, drag: Drag?, focus: Thing? }

-- Each player's shots, and which one is out. Only that one plays and
-- takes edits.
type Shots = { list: { Timeline }, current: number }

local shotsByPlayer: { [ServerPlayer]: Shots } = {}

local function newTimeline(): Timeline
    return { things = {}, playhead = 0, isPlaying = false, isDue = false, drag = nil, focus = nil }
end

local function shotsOf(player: ServerPlayer): Shots
    local shots = shotsByPlayer[player]
    if not shots then
        local made: Shots = { list = { newTimeline() }, current = 1 }
        shotsByPlayer[player] = made
        return made
    end
    return shots
end

local function timelineOf(player: ServerPlayer): Timeline
    local shots = shotsOf(player)
    return shots.list[shots.current]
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
-- Values only you can see: "timeline" when its things or keys change
-- or it starts or stops, "timelinePlayhead" on each tick it moves,
-- and "timelineOnion", the keys either side of the playhead, for the
-- onion skin (client/modules/timeline_onion.luau), with the thing you
-- last keyed or aimed an edit at marked as in focus. Your game draws
-- from them.
--
-- A place goes as six numbers: where it is, then how it's turned.

local function numbersOf(place: Keys.Place): JsonValue
    local position, rotation = place.position, place.rotation
    local numbers: { JsonValue } = { position.x, position.y, position.z, rotation.x, rotation.y, rotation.z }
    return numbers
end

local function keyShown(key: Key?): JsonValue?
    if not key then
        return nil
    end
    local bones: { [string]: JsonValue } = {}
    for name, place in key.bones do
        bones[name] = numbersOf(place)
    end
    return { place = numbersOf(key.place), bones = bones }
end

-- The nearest key before the playhead and after it, not at it.
local function keysBeside(thing: Thing, playhead: number): (Key?, Key?)
    local before: Key? = nil
    for _, key in thing.keys do
        if key.seconds > playhead + SAME_KEY then
            return before, key
        elseif key.seconds < playhead - SAME_KEY then
            before = key
        end
    end
    return before, nil
end

local function shareOnion(player: ServerPlayer, timeline: Timeline)
    local ghosts: { JsonValue } = {}
    for index, thing in timeline.things do
        if index > MOST_ONION and thing ~= timeline.focus then
            continue
        end
        local before, after = keysBeside(thing, timeline.playhead)
        local row: JsonValue = {
            model = thing.entity.model,
            focus = thing == timeline.focus,
            before = keyShown(before),
            after = keyShown(after),
        }
        table.insert(ghosts, row)
    end
    player:setValue("timelineOnion", ghosts, { visibleTo = "owner" })
end

local function share(player: ServerPlayer)
    local timeline = timelineOf(player)
    local things: { JsonValue } = {}
    for _, thing in timeline.things do
        local seconds: { JsonValue } = {}
        local eases: { JsonValue } = {}
        for _, key in thing.keys do
            table.insert(seconds, key.seconds)
            table.insert(eases, key.ease)
        end
        local row: JsonValue = { name = shortName(thing.entity), keys = seconds, eases = eases }
        table.insert(things, row)
    end
    local shots = shotsOf(player)
    local shown: JsonValue = {
        things = things,
        length = lengthOf(timeline),
        playing = timeline.isPlaying,
        shot = shots.current,
        shots = #shots.list,
    }
    player:setValue("timeline", shown, { visibleTo = "owner" })
    player:setValue("timelinePlayhead", timeline.playhead, { visibleTo = "owner" })
    shareOnion(player, timeline)
end

-- ============================================================
-- 2. Freezing
-- ============================================================
-- Things are frozen while the timeline shows them, and taking one
-- off gives it back the freezing it had.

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

-- ============================================================
-- 3. Clicks, and the undo list
-- ============================================================

local function undoable(player: ServerPlayer, entities: { ServerEntity }, text: string, undo: () -> ())
    Undo.add(player, {
        text = string.sub(text, 1, MOST_TEXT),
        entities = entities,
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
    local thing = { entity = entity, keys = { Keys.keyNow(entity, timeline.playhead) }, freezing = freezingOf(entity) }
    Saving.markOf(entity)
    table.insert(timeline.things, thing)
    timeline.focus = thing
    undoable(player, { entity }, `Timeline: add {shortName(entity)}`, function()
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
    local key = Keys.keyNow(thing.entity, timeline.playhead)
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
    Keys.sortKeys(keys)
    local before = thing.keys
    thing.keys = keys
    undoable(player, { thing.entity }, `Timeline: key {shortName(thing.entity)} at {secondsText(key.seconds)}`, function()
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
        timeline.focus = thing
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
    shareOnion(player, timeline)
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

-- ============================================================
-- 5. Editing keys
-- ============================================================
-- Each edit takes a snapshot of the timeline first, and its undo
-- puts the snapshot back, so Z takes back a removal, a change of
-- easing, or a whole drag alike.

type Snapshot = { things: { Thing }, keys: { [Thing]: { Key } } }

local function snapshotOf(timeline: Timeline): Snapshot
    local keys: { [Thing]: { Key } } = {}
    for _, thing in timeline.things do
        local copies = {}
        for _, key in thing.keys do
            table.insert(copies, table.clone(key))
        end
        keys[thing] = copies
    end
    return { things = table.clone(timeline.things), keys = keys }
end

local function putBack(timeline: Timeline, snapshot: Snapshot)
    timeline.things = snapshot.things
    for thing, keys in snapshot.keys do
        thing.keys = keys
    end
    timeline.drag = nil
    timeline.isDue = true
end

-- "1 key", "3 keys".
local function keysText(count: number): string
    return if count == 1 then "1 key" else `{count} keys`
end

-- The thing you aim at, if it's on your timeline, or every thing.
local function thingsInScope(player: ServerPlayer, timeline: Timeline): { Thing }
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, { range = PICK_REACH, ignore = { player } })
    local aimed = if hit and hit.entity then thingFor(timeline, hit.entity) else nil
    if aimed then
        timeline.focus = aimed
        return { aimed }
    end
    return timeline.things
end

local function keysAtPlayhead(player: ServerPlayer, timeline: Timeline): { Picked }
    local picked: { Picked } = {}
    for _, thing in thingsInScope(player, timeline) do
        for _, key in thing.keys do
            if math.abs(key.seconds - timeline.playhead) <= SAME_KEY then
                table.insert(picked, { thing = thing, key = key })
            end
        end
    end
    return picked
end

local function edited(player: ServerPlayer, timeline: Timeline, picked: { Picked }, text: string, snapshot: Snapshot)
    local entities: { ServerEntity } = {}
    for _, pick in picked do
        if not table.find(entities, pick.thing.entity) then
            table.insert(entities, pick.thing.entity)
        end
    end
    undoable(player, entities, text, function()
        putBack(timeline, snapshot)
    end)
    timeline.isDue = true
    share(player)
end

-- A thing with no keys left comes off the timeline.
local function dropEmpty(timeline: Timeline)
    for index = #timeline.things, 1, -1 do
        local thing = timeline.things[index]
        if #thing.keys == 0 then
            table.remove(timeline.things, index)
            unfreeze(thing.entity, thing.freezing)
        end
    end
end

local function removeKeys(player: ServerPlayer, timeline: Timeline)
    local picked = keysAtPlayhead(player, timeline)
    if #picked == 0 then
        return
    end
    local snapshot = snapshotOf(timeline)
    for _, pick in picked do
        local index = table.find(pick.thing.keys, pick.key)
        if index then
            table.remove(pick.thing.keys, index)
        end
    end
    dropEmpty(timeline)
    edited(player, timeline, picked, `Timeline: remove {keysText(#picked)}`, snapshot)
end

-- Every key at the playhead takes the easing after the first one's.
local function easeKeys(player: ServerPlayer, timeline: Timeline)
    local picked = keysAtPlayhead(player, timeline)
    if #picked == 0 then
        return
    end
    local snapshot = snapshotOf(timeline)
    local ease = Keys.nextEase(picked[1].key.ease)
    for _, pick in picked do
        pick.key.ease = ease
    end
    edited(player, timeline, picked, `Timeline: ease {ease}`, snapshot)
end

-- Would a copy of each picked key take a thing past its most keys?
-- A thing with two picked keys gets two copies.
local function isAnyFull(picked: { Picked }): boolean
    local adding: { [Thing]: number } = {}
    for _, pick in picked do
        adding[pick.thing] = (adding[pick.thing] or 0) + 1
    end
    for thing, count in adding do
        if #thing.keys + count > MOST_KEYS then
            return true
        end
    end
    return false
end

-- The first step of a drag picks the keys at the playhead (copying
-- them first for a copy) and is one step on the undo list for the
-- whole drag.
local function startDrag(player: ServerPlayer, timeline: Timeline, isCopy: boolean): Drag?
    local picked = keysAtPlayhead(player, timeline)
    if #picked == 0 then
        return nil
    end
    -- Every thing is checked before any copy goes in, so a full one
    -- leaves the others as they were.
    if isCopy and isAnyFull(picked) then
        Messages.post("chat:tell", { matchId = player.matchId, text = `A thing has at most {MOST_KEYS} keys.` })
        return nil
    end
    local snapshot = snapshotOf(timeline)
    if isCopy then
        for _, pick in picked do
            pick.key = table.clone(pick.key)
            table.insert(pick.thing.keys, pick.key)
        end
    end
    local verb = if isCopy then "copy" else "move"
    edited(player, timeline, picked, `Timeline: {verb} {keysText(#picked)}`, snapshot)
    return { picked = picked, isCopy = isCopy, at = timeline.playhead, when = Timers.now() }
end

-- A scrub step with Shift (move) or Alt (copy) held. Steps that
-- follow each other closely, from where the last one left the
-- playhead, are one drag. With no keys at the playhead it's a scrub.
local function dragKeys(player: ServerPlayer, timeline: Timeline, target: number, isCopy: boolean)
    target = math.clamp(target, 0, MOST_SECONDS)
    local drag = timeline.drag
    local isGoingOn = drag ~= nil and drag.isCopy == isCopy and drag.at == timeline.playhead and Timers.now() - drag.when <= DRAG_GAP
    if not isGoingOn then
        drag = startDrag(player, timeline, isCopy)
    end
    if drag then
        for _, pick in drag.picked do
            pick.key.seconds = target
            Keys.sortKeys(pick.thing.keys)
        end
        drag.at, drag.when = target, Timers.now()
    end
    timeline.drag = drag
    seek(player, target)
    share(player)
end

-- ============================================================
-- 6. Shots
-- ============================================================
-- A player can have up to MOST_SHOTS timelines, each with its own
-- things, keys and playhead, and works on one at a time. Switching
-- stops the one you leave and shows the new one at its playhead. A
-- shot with nothing on it goes away when you switch off it, so a new
-- shot you never used leaves nothing behind.

local function switchTo(player: ServerPlayer, shots: Shots, target: Timeline)
    local leaving = shots.list[shots.current]
    leaving.isPlaying = false
    leaving.drag = nil
    if #leaving.things == 0 and leaving ~= target then
        table.remove(shots.list, shots.current)
    end
    shots.current = table.find(shots.list, target) or 1
    target.isDue = true
    share(player)
end

local function stepShot(player: ServerPlayer, direction: number)
    local shots = shotsOf(player)
    local index = (shots.current - 1 + direction) % #shots.list + 1
    if index ~= shots.current then
        switchTo(player, shots, shots.list[index])
    end
end

-- A new empty shot after the others. Its undo takes it away and goes
-- back to the shot you were on.
local function newShot(player: ServerPlayer)
    local shots = shotsOf(player)
    local was = shots.list[shots.current]
    if #was.things == 0 then
        return
    elseif #shots.list >= MOST_SHOTS then
        Messages.post("chat:tell", { matchId = player.matchId, text = `You can have at most {MOST_SHOTS} shots.` })
        return
    end
    local shot = newTimeline()
    table.insert(shots.list, shot)
    switchTo(player, shots, shot)
    undoable(player, {}, "Timeline: new shot", function()
        local index = table.find(shots.list, shot)
        if not index then
            return
        end
        local isOut = shots.list[shots.current] == shot
        table.remove(shots.list, index)
        local back = if table.find(shots.list, was) then was else shots.list[1]
        if isOut and back then
            shots.current = table.find(shots.list, back) or 1
            back.isDue = true
        elseif not back then
            table.insert(shots.list, newTimeline())
            shots.current = 1
        else
            shots.current = math.min(shots.current, #shots.list)
        end
    end)
end

-- What only your own game asks, besides playing and showing a time:
-- the edits, which work on what you aim at.
Net.listen(Shared.TimelineAct, function(player, request)
    local timeline = timelineOf(player)
    if request.action == "remove" then
        removeKeys(player, timeline)
    elseif request.action == "ease" then
        easeKeys(player, timeline)
    elseif (request.action == "move" or request.action == "copy") and isTime(request.seconds) then
        dragKeys(player, timeline, request.seconds, request.action == "copy")
    elseif request.action == "previousShot" or request.action == "nextShot" then
        stepShot(player, if request.action == "nextShot" then 1 else -1)
    elseif request.action == "newShot" then
        newShot(player)
    else
        act(player, request.action, request.seconds)
    end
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
-- Every shot's, not just the one that's out, so a shot you switch to
-- or save never names a thing that's gone.
local function dropLost(player: ServerPlayer, shots: Shots): boolean
    local dropped = false
    for _, timeline in shots.list do
        for index = #timeline.things, 1, -1 do
            local entity = timeline.things[index].entity
            if not entity:isValid() or not entity:allows(player) then
                table.remove(timeline.things, index)
                dropped = true
            end
        end
    end
    return dropped
end

-- Every tick, on the game's fixed clock: a playing timeline moves on
-- by the tick's seconds and stops at its last key.
Events.FixedUpdate:connect(function(seconds)
    for player, shots in shotsByPlayer do
        local timeline = shots.list[shots.current]
        if not player:isValid() then
            continue
        end
        if dropLost(player, shots) then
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
            Keys.show(thing, timeline.playhead)
        end
    end
end)

-- ============================================================
-- 7. Kept with the world
-- ============================================================
-- Sandbox's autosave asks for our part and hands it back when the
-- build is brought back (server/modules/timeline_saving.luau). Shots
-- are kept by the player's accountId, so they come back to the same
-- player; the shots of a player who left this session are kept the
-- same way until they're saved or the player comes back.

local waiting: { [string]: JsonValue } = {}

local function saveKeyOf(player: ServerPlayer): string?
    return player.accountId or (if player.isHost then HOST else nil)
end

-- A player's shots as plain data, or nil when nothing's on them.
local function shotsData(shots: Shots): JsonValue?
    local saved: { JsonValue } = {}
    for _, timeline in shots.list do
        if #timeline.things > 0 then
            table.insert(saved, Saving.shotData(timeline.playhead, timeline.things))
        end
    end
    return if #saved > 0 then { shots = saved } else nil
end

-- Saved shots back on `player`'s timeline, after any of theirs with
-- something on them, up to MOST_SHOTS.
local function restoreShots(player: ServerPlayer, data: any)
    if type(data) ~= "table" or type(data.shots) ~= "table" then
        return
    end
    local shots = shotsOf(player)
    dropLost(player, shots)
    local kept: { Timeline } = {}
    for _, timeline in shots.list do
        if #timeline.things > 0 then
            table.insert(kept, timeline)
        end
    end
    shots.list = kept
    for _, value in data.shots do
        local saved = if #shots.list < MOST_SHOTS then Saving.shotFrom(player, value, MOST_THINGS, MOST_KEYS) else nil
        if saved and #saved.things > 0 then
            local timeline = newTimeline()
            timeline.playhead = saved.playhead
            for _, found in saved.things do
                table.insert(timeline.things, { entity = found.entity, keys = found.keys, freezing = freezingOf(found.entity) })
            end
            table.insert(shots.list, timeline)
        end
    end
    if #shots.list == 0 then
        table.insert(shots.list, newTimeline())
    end
    shots.current = 1
    shots.list[1].isDue = true
    share(player)
end

local function playerWithKey(key: string): ServerPlayer?
    for _, player in Players.all() do
        if player.accountId == key then
            return player
        end
    end
    return nil
end

Messages.listen("sandbox:saving", function(data: any)
    if type(data) ~= "table" or type(data.parts) ~= "table" then
        return
    end
    local byPlayer: { [string]: JsonValue } = table.clone(waiting)
    for player, shots in shotsByPlayer do
        local key = saveKeyOf(player)
        local saved = if key then shotsData(shots) else nil
        if key and saved then
            byPlayer[key] = saved
        end
    end
    if next(byPlayer) then
        data.parts.tools = { timelines = byPlayer }
    end
end)

Messages.listen("sandbox:brought_back", function(data: any)
    local part = if type(data) == "table" and type(data.parts) == "table" then data.parts.tools else nil
    local saved = if type(part) == "table" then part.timelines else nil
    if type(saved) ~= "table" then
        return
    end
    local bringer = if type(data.matchId) == "string" then Players.get(data.matchId) else nil
    for key, value in saved do
        local player = if key == HOST then bringer elseif type(key) == "string" then playerWithKey(key) else nil
        if player then
            restoreShots(player, value)
        elseif type(key) == "string" and key ~= HOST then
            waiting[key] = value
        end
    end
end)

Events.PlayerJoined:connect(function(player)
    local key = player.accountId
    local saved = if key then waiting[key] else nil
    if key and saved then
        waiting[key] = nil
        restoreShots(player, saved)
    end
end)

Events.PlayerLeft:connect(function(player)
    local shots = shotsByPlayer[player]
    local key = player.accountId
    local saved = if shots and key then shotsData(shots) else nil
    if key and saved then
        waiting[key] = saved
    end
    shotsByPlayer[player] = nil
end)

return table.freeze({
    use = use,
    letGo = letGo,
    play = play,
})
