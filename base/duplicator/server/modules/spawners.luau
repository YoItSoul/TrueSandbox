--!strict

-- ============================================================
-- The duplicator: contraption spawners
-- ============================================================
-- With a copy in the duplicator, Reload makes a contraption spawner
-- where you aim: a steel block holding the copy. Its key (the
-- Spawner key setting) spawns a fresh copy on its pad, turned the
-- way the spawner is, as yours. Spawn delay waits that long after the
-- key first, and Undo delay takes each spawned copy away again after
-- that long (0 keeps it). A spawner spawns one copy at a time.
--
-- It's a kind of entity (Entities.define), so its copy and settings
-- are values, and it comes back from a save or a paste made in the
-- game. A paste from a file leaves those values out (anyone can write
-- a file), so a spawner from a file holds nothing until you make it
-- again.
--
-- Its key works like the tool gun's thrusters: the tool gun binds it
-- to its owner's key ("tools:bind_key"), so a Button presses it too,
-- and tells us when it goes down ("tools:key_changed").
--
-- Each player may have a few (mostSpawners), and only small copies go
-- in one (spawnerThings), since a key can spawn them over and over.
-- ============================================================

local Copying = require("./copying")
local Pasting = require("./pasting")

type Copy = Copying.Copy
type Settings = { mostSpawners: number, spawnerThings: number }

local REACH = 40 -- meters, the tool gun's reach to start with
local PAD_TOP = 0.22 -- meters, where the copy stands (source/make_spawner.py)
local MOST_KEY_LETTERS = 32

local KEY = "duplicator_key"
local DELAY = "duplicator_delay"
local UNDO = "duplicator_undo"
local DUPE = "duplicator_dupe"
local NAME = "duplicator_name"

local settings: Settings = { mostSpawners = 5, spawnerThings = 50 }
local busy: { [number]: boolean } = {} -- spawners waiting or spawning, by id
local copies: { [number]: { text: string, copy: Copy? } } = {} -- each spawner's copy, read once

local function tell(player: ServerPlayer, text: string)
    Toasts.show(text, { to = player, key = "duplicator" })
end

-- ============================================================
-- 1. A spawner's copy
-- ============================================================
-- The copy is kept as JSON in a value, and read the first time the
-- spawner spawns.

local function copyOf(spawner: ServerEntity): Copy?
    local text = spawner:getValue(DUPE, "")
    local known = copies[spawner.id]
    if known and known.text == text then
        return known.copy
    end
    local decoded = Json.decode(text)
    local saved = if type(decoded) == "table" then decoded :: any else nil
    local isFine = saved and type(saved.entities) == "table" and #saved.entities > 0 and #saved.entities <= settings.spawnerThings
    local copy: Copy? = if isFine then { saved = saved, name = spawner:getValue(NAME, ""), things = #saved.entities, joints = 0, fromFile = false } else nil
    copies[spawner.id] = { text = text, copy = copy }
    return copy
end

-- ============================================================
-- 2. Spawning
-- ============================================================

local function takeAwayLater(made: { ServerEntity }, seconds: number)
    if seconds <= 0 then
        return
    end
    Timers.after(seconds, function()
        for _, thing in made do
            if thing:isValid() then
                thing:destroy()
            end
        end
    end)
end

local function spawnFrom(spawner: ServerEntity)
    local owner = spawner.owner
    local copy = copyOf(spawner)
    if not spawner:isValid() or not owner or not copy then
        busy[spawner.id] = nil
        return
    end
    Pasting.start({
        player = owner,
        copy = copy,
        position = spawner:toWorld(vector.create(0, PAD_TOP, 0)),
        rotation = spawner.rotation,
        frozen = 1,
        values = true,
        quiet = true,
        onDone = function(made)
            busy[spawner.id] = nil
            takeAwayLater(made, spawner:getValue(UNDO, 0))
        end,
    })
end

local function pressed(spawner: ServerEntity)
    if busy[spawner.id] then
        return
    end
    busy[spawner.id] = true
    local delay = spawner:getValue(DELAY, 0)
    if delay <= 0 then
        spawnFrom(spawner)
        return
    end
    Timers.after(delay, function()
        spawnFrom(spawner)
    end)
end

-- ============================================================
-- 3. The kind, and its key
-- ============================================================

local function bindKey(spawner: ServerEntity)
    Messages.post("tools:bind_key", { thing = spawner.id, key = spawner:getValue(KEY, ""), toggles = false })
end

local Spawner = Entities.define("spawner", {
    model = "spawner",
    values = { [KEY] = "", [DELAY] = 0, [UNDO] = 0, [DUPE] = "", [NAME] = "" },
    onSpawned = bindKey,
    onRemoved = function(spawner)
        busy[spawner.id] = nil
        copies[spawner.id] = nil
    end,
})

Messages.listen("tools:key_changed", function(data: JsonValue?, _from: string)
    local change = if type(data) == "table" then data :: any else nil
    local spawner = if change and type(change.thing) == "number" then Entities.get(change.thing) else nil
    if spawner and spawner.kind == Spawner.name and change.active == true then
        pressed(spawner)
    end
end)

-- ============================================================
-- 4. Making one
-- ============================================================

local function spawnersOf(player: ServerPlayer): number
    local count = 0
    for _, spawner in Spawner:all() do
        if spawner.owner == player then
            count += 1
        end
    end
    return count
end

local function aimOf(player: ServerPlayer): RaycastHit?
    return Physics.raycast(player.eyePosition, player.lookDirection, { range = REACH, ignore = { player } })
end

-- Whether a copy may go in a spawner, and why not.
local function refusal(player: ServerPlayer, copy: Copy?): string?
    if not copy then
        return "Copy something first."
    elseif copy.things > settings.spawnerThings then
        return `A spawner holds up to {settings.spawnerThings} things.`
    elseif spawnersOf(player) >= settings.mostSpawners then
        return `You have {settings.mostSpawners} spawners already. Remove one first.`
    end
    return nil
end

local function place(player: ServerPlayer, copy: Copy?, key: string, delay: number, undo: number)
    local why = refusal(player, copy)
    local hit = aimOf(player)
    if why or not hit or not copy then
        tell(player, why or "Aim at where the spawner should go.")
        return
    end
    local look = player.lookDirection
    local facing = math.deg(math.atan2(-look.x, -look.z))
    local spawner = Spawner:spawn(hit.point, { rotation = vector.create(0, facing, 0), frozen = true })
    spawner.owner = player
    spawner:setValue(DELAY, math.clamp(delay, 0, 60))
    spawner:setValue(UNDO, math.clamp(undo, 0, 600))
    spawner:setValue(DUPE, Json.encode(copy.saved :: any))
    spawner:setValue(NAME, copy.name)
    spawner:setValue(KEY, if #key <= MOST_KEY_LETTERS then key else "")
    bindKey(spawner)
    Undo.add(player, {
        text = "Contraption spawner",
        entities = { spawner },
        undo = function()
            if spawner:isValid() then
                spawner:destroy()
            end
        end,
    })
    local keyWords = if key ~= "" then ` Press {key} to spawn it.` else " Give it a Spawner key to use it."
    tell(player, `Made a contraption spawner of {Copying.describe(copy.things, copy.joints)}.{keyWords}`)
end

local function setUp(loaded: Settings)
    settings = loaded
end

return table.freeze({ place = place, setUp = setUp })
