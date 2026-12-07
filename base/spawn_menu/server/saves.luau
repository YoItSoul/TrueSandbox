--!strict

-- ============================================================
-- The Saves tab: saving what's yours, and loading it back
-- ============================================================
-- "Save what's mine" saves everything the player owns in the world
-- (Entities.ownedBy, so never anyone else's), with its joints,
-- colors, text, and values (Entities.save), and sends it to the
-- player's game, which keeps it on their computer
-- (client/modules/saves_store.luau). People aren't saved.
--
-- Loading is the other way: the player's game sends the save back,
-- in pieces (shared/saves.luau), and we put it down as theirs
-- (Entities.restore with `owner`), where it was or where they aim.
-- That's the same as a paste, so the server's spawn rules
-- (Events.SpawnRequested) hear about each thing and may leave some
-- out, like past a prop limit. Things whose mods this server doesn't
-- have are left out too, and the player is told how many. A load is
-- one step on the player's undo list.
--
-- A save comes from the player's computer, so nothing in it is
-- trusted: Entities.restore checks every field, the pieces are
-- counted and capped, and a player loads at most one save every
-- LOAD_SECONDS.
-- ============================================================

local Shared = require("../shared/saves")

-- A save at most this many pieces (about 9 MB), and the least time
-- between two saves or two loads from one player.
local MOST_PARTS = 600
local SAVE_SECONDS = 1
local LOAD_SECONDS = 1
-- How far "Load at crosshair" looks for a spot.
local AIM_RANGE = 60

local NOTHING_YOURS = "You have nothing in the world to save."
local NOT_WHOLE = "The save didn't all arrive. Try again."
local NOT_A_SAVE = "That save can't be read."
local SPECTATING = "You can't load a save while you're watching."
local TOO_SOON = "Wait a moment, then try again."

local lastSaved: { [string]: number } = {}
local lastLoaded: { [string]: number } = {}

-- ============================================================
-- 1. Saving
-- ============================================================

local function isThing(entity: ServerEntity): boolean
    return entity:isValid() and Entities.personOf(entity) == nil
end

local function thingsOf(player: ServerPlayer): { ServerEntity }
    local things = {}
    for _, entity in Entities.ownedBy(player) do
        if isThing(entity) then
            table.insert(things, entity)
        end
    end
    return things
end

-- The mods a save's things come from, by id, A to Z.
local function modsOf(saved: SavedEntities): { string }
    local seen: { [string]: boolean } = {}
    local mods = {}
    for _, thing in saved.entities do
        local mod = string.match(thing.model, "^([^:]+):")
        if mod and not seen[mod] then
            seen[mod] = true
            table.insert(mods, mod)
        end
    end
    table.sort(mods)
    return mods
end

-- The biggest thing's model, for the save's picture.
local function biggestModel(things: { ServerEntity }): string
    local biggest, most = "", -1
    for _, thing in things do
        local size = thing.bounds.size
        local volume = size.x * size.y * size.z
        if volume > most then
            biggest, most = thing.model, volume
        end
    end
    return biggest
end

local function refuse(player: ServerPlayer, ask: number, problem: string)
    Net.sendTo(Shared.SaveMade, player, {
        ask = ask,
        things = 0,
        joints = 0,
        needs = {} :: { string },
        picture = "",
        parts = 0,
        problem = problem,
    })
end

Net.listen(Shared.SaveMine, function(player, asked)
    local now = Timers.now()
    if now - (lastSaved[player.matchId] or -math.huge) < SAVE_SECONDS then
        refuse(player, asked.ask, TOO_SOON)
        return
    end
    lastSaved[player.matchId] = now
    local things = thingsOf(player)
    if #things == 0 then
        refuse(player, asked.ask, NOTHING_YOURS)
        return
    end
    local saved = Entities.save(things)
    local pieces = Shared.cut(Json.encode(saved :: any))
    if #pieces > MOST_PARTS then
        refuse(player, asked.ask, "That's too much to save at once. Remove some things first.")
        return
    end
    Net.sendTo(Shared.SaveMade, player, {
        ask = asked.ask,
        things = #saved.entities,
        joints = if saved.joints then #saved.joints else 0,
        needs = modsOf(saved),
        picture = biggestModel(things),
        parts = #pieces,
        problem = "",
    })
    for part, text in pieces do
        Net.sendTo(Shared.SavePart, player, { ask = asked.ask, part = part, parts = #pieces, text = text })
    end
end)

-- ============================================================
-- 2. Loading
-- ============================================================
-- Each player has one load arriving at a time: pieces under a new
-- `ask` start it again.

type Arriving = { ask: number, parts: number, pieces: { [number]: string }, count: number }
local arriving: { [string]: Arriving } = {}

Net.listen(Shared.LoadPart, function(player, piece)
    if piece.parts < 1 or piece.parts > MOST_PARTS or piece.part < 1 or piece.part > piece.parts then
        return
    end
    local load = arriving[player.matchId]
    if not load or load.ask ~= piece.ask or load.parts ~= piece.parts then
        load = { ask = piece.ask, parts = piece.parts, pieces = {}, count = 0 }
        arriving[player.matchId] = load
    end
    local part = math.floor(piece.part)
    if load.pieces[part] == nil then
        load.count += 1
    end
    load.pieces[part] = piece.text
end)

local function answer(player: ServerPlayer, ask: number, things: number, skipped: number, problem: string)
    Net.sendTo(Shared.Loaded, player, { ask = ask, things = things, skipped = skipped, problem = problem })
end

local function aimedAt(player: ServerPlayer): vector?
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, { range = AIM_RANGE, ignore = { player } })
    return if hit then hit.point else nil
end

local function isWhole(load: Arriving?, ask: number): boolean
    return load ~= nil and load.ask == ask and load.count == load.parts
end

local function joined(load: Arriving): string
    local pieces = {}
    for part = 1, load.parts do
        table.insert(pieces, load.pieces[part])
    end
    return table.concat(pieces)
end

local function putDown(player: ServerPlayer, made: { ServerEntity }, name: string)
    Undo.add(player, {
        text = if name ~= "" then `Load {name}` else "Load",
        entities = made,
        undo = function()
            for _, thing in made do
                if thing:isValid() and thing:allows(player) then
                    thing:destroy()
                end
            end
        end,
    })
end

Net.listen(Shared.Load, function(player, asked)
    local load = arriving[player.matchId]
    arriving[player.matchId] = nil
    if player.isSpectating then
        answer(player, asked.ask, 0, 0, SPECTATING)
        return
    end
    local now = Timers.now()
    if now - (lastLoaded[player.matchId] or -math.huge) < LOAD_SECONDS then
        answer(player, asked.ask, 0, 0, TOO_SOON)
        return
    end
    lastLoaded[player.matchId] = now
    if not load or not isWhole(load, asked.ask) then
        answer(player, asked.ask, 0, 0, NOT_WHOLE)
        return
    end
    local saved = Json.decode(joined(load))
    if saved == nil then
        answer(player, asked.ask, 0, 0, NOT_A_SAVE)
        return
    end
    local position = if asked.atCrosshair then aimedAt(player) else nil
    if asked.atCrosshair and not position then
        answer(player, asked.ask, 0, 0, "Aim at the ground or something solid to load it there.")
        return
    end
    local result = Entities.restore(saved, {
        owner = player,
        position = position,
        skipMissing = true,
        freshGroups = true,
    })
    if result.problem then
        answer(player, asked.ask, 0, result.skipped, result.problem)
        return
    end
    if #result.entities > 0 then
        putDown(player, result.entities, string.sub(asked.name, 1, 40))
    end
    answer(player, asked.ask, #result.entities, result.skipped, "")
end)

Events.PlayerLeft:connect(function(player)
    arriving[player.matchId] = nil
    lastSaved[player.matchId] = nil
    lastLoaded[player.matchId] = nil
end)
