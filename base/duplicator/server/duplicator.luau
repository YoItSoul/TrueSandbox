--!strict

-- ============================================================
-- The duplicator, on the server
-- ============================================================
-- The server decides everything: what a copy takes, where a paste goes
-- and what may be pasted, and what a file holds. Your game only shows
-- the ghost and keeps your files.
--
--   Right click (the tool gun)  copy a build: modules/copying.luau
--   Duplicate (C and G menus)   the same, then hands you the duplicator
--   Left click                  paste: modules/pasting.luau
--   Save, Open                  files: modules/files.luau
--   Reload                      a contraption spawner: modules/spawners.luau
--   Share to Public             the public folder: modules/public_files.luau
--
-- The tool is defined in shared/duplicator.luau with Tools.define, so
-- the tool gun runs it with Tools.use: a game mode can say no with
-- Tools.onCheck, as for any tool.
-- ============================================================

local Shared = require("../shared/duplicator")
local Copying = require("./modules/copying")
local Pasting = require("./modules/pasting")
local Files = require("./modules/files")
local Spawners = require("./modules/spawners")
local PublicFiles = require("./modules/public_files")

type Copy = Copying.Copy

-- ============================================================
-- 1. The server's settings
-- ============================================================
-- A server's host changes these in duplicator.toml, in the server
-- folder. The game writes the file the first time, every line
-- commented out.

local TEMPLATE = [[
# The duplicator. Take the # off a line to change it.

# The most things one copy or paste may have.
# mostThings = 500

# How many things a paste puts down each tick, shared by everyone pasting.
# pasteSpeed = 20

# The biggest file a player may open here, in megabytes.
# biggestFileMB = 8

# Seconds a player waits between saving or opening files.
# fileSeconds = 2

# How many contraption spawners each player may have.
# mostSpawners = 5

# The most things a contraption spawner's copy may have.
# spawnerThings = 50

# A public folder of files anyone here may open, which players share to.
# publicFolder = false

# The most files in the public folder, and the most each player may share.
# publicFiles = 100
# publicEach = 10
]]

local function numberIn(values: { [string]: JsonValue }, key: string, default: number, low: number, high: number): number
    local value = values[key]
    return if type(value) == "number" then math.clamp(value, low, high) else default
end

local mostThings = 500

-- Reads every setting from `values`, the file's or a game mode's.
local function apply(values: { [string]: JsonValue })
    mostThings = numberIn(values, "mostThings", 500, 1, 5000)
    Pasting.setSpeed(numberIn(values, "pasteSpeed", 20, 1, 500))
    Spawners.setUp({
        mostSpawners = numberIn(values, "mostSpawners", 5, 0, 100),
        spawnerThings = numberIn(values, "spawnerThings", 50, 1, 500),
    })
    Files.setUp({
        mostThings = mostThings,
        biggestFile = numberIn(values, "biggestFileMB", 8, 0.1, 64) * 1024 * 1024,
        fileSeconds = numberIn(values, "fileSeconds", 2, 0, 60),
    })
    PublicFiles.setUp({
        isOn = values.publicFolder == true,
        mostFiles = numberIn(values, "publicFiles", 100, 1, 1000),
        mostEach = numberIn(values, "publicEach", 10, 1, 100),
    })
end

local loaded = Config.load(TEMPLATE)
if loaded.problem then
    Log.warn(`duplicator.toml: {loaded.problem}`)
end
local values: { [string]: JsonValue } = table.clone(loaded.values or {})
apply(values)

-- A game mode can change any of them too, with the same names:
--   Messages.post("duplicator:setup", { publicFolder = true, mostSpawners = 2 })
-- What it doesn't name keeps its value.
Messages.listen("duplicator:setup", function(data: JsonValue?, _from: string)
    if type(data) ~= "table" then
        return
    end
    for key, value in data :: { [string]: JsonValue } do
        values[key] = value
    end
    apply(values)
end)

-- ============================================================
-- 2. Copying
-- ============================================================

local copies: { [ServerPlayer]: Copy } = {}

local function sendCopy(player: ServerPlayer, copy: Copy, things: { ServerEntity }?)
    local models, offsets, rotations = Copying.ghostOf(copy)
    local outlined: { Entity } = if things then things :: any else {}
    Net.sendTo(Shared.Copied, player, { name = copy.name, joints = copy.joints, origin = Copying.vectorOf(copy.saved.origin), things = outlined, models = models, offsets = offsets, rotations = rotations })
end

local function copyFrom(player: ServerPlayer, start: { ServerEntity })
    local things, leftOut, isCut = Copying.gather(player, start, mostThings)
    if #things == 0 then
        Toasts.show("There's nothing here you may copy.", { to = player, key = "duplicator" })
        return
    end
    local copy = Copying.make(things)
    copies[player] = copy
    sendCopy(player, copy, things)
    local note = if leftOut == 1 then " 1 thing joined on isn't yours, so it was left out."
        elseif leftOut > 1 then ` {leftOut} things joined on aren't yours, so they were left out.`
        else ""
    if isCut then
        note ..= ` Only the first {mostThings} were copied.`
    end
    Toasts.show(`Copied {Copying.describe(copy.things, copy.joints)}.{note}`, { to = player, key = "duplicator" })
end

Tools.onRightUse("duplicator", function(player, catch)
    local thing = catch.entity
    if thing then
        copyFrom(player, { thing })
    end
end)

-- Duplicate in the context menu (C) runs once for each thing picked,
-- all in the same tick, so each run adds its thing to that tick's
-- copy, and a timer makes the copy from all of them together. Then the
-- tool gun picks the duplicator ("tools:give"), ready to paste.
type Gathering = { tick: number, things: { ServerEntity } }

local gathering: { [ServerPlayer]: Gathering } = {}
local DUPLICATE_REACH = 6

local function finishGathering(player: ServerPlayer)
    local batch = gathering[player]
    gathering[player] = nil
    if batch and player:isValid() then
        copyFrom(player, batch.things)
        Messages.post("tools:give", { player = player.matchId, tool = Shared.TOOL })
    end
end

Interactions.add("duplicate", {
    text = "Duplicate",
    group = "Building",
    order = 40,
    range = DUPLICATE_REACH,
    run = function(player: ServerPlayer, target: ServerEntity)
        local now = Timers.ticks()
        local batch = gathering[player]
        if not batch or batch.tick ~= now then
            batch = { tick = now, things = {} }
            gathering[player] = batch
            Timers.after(0, function()
                finishGathering(player)
            end)
        end
        table.insert(batch.things, target)
    end,
})

-- ============================================================
-- 3. Pasting
-- ============================================================

local function numberSetting(settings: { read [string]: number | boolean | string }, id: string, default: number): number
    local value = settings[id]
    return if type(value) == "number" then value else default
end

Tools.onUse("duplicator", function(player, catches, settings)
    local copy = copies[player]
    if not copy then
        Toasts.show("Right click a build to copy it first.", { to = player, key = "duplicator" })
        return
    end
    if Pasting.isPasting(player) then
        Toasts.show("The duplicator is busy.", { to = player, key = "duplicator" })
        return
    end
    local whereItWas = settings.where == true
    local origin = Copying.vectorOf(copy.saved.origin)
    local height = numberSetting(settings, "height", 0)
    Pasting.start({
        player = player,
        copy = copy,
        position = if whereItWas then origin else catches[1].point + vector.create(0, height, 0),
        rotation = if whereItWas then vector.zero else vector.create(0, numberSetting(settings, "turn", 0), 0),
        frozen = numberSetting(settings, "frozen", 1),
        values = Files.valuesFor(copy),
    })
end)

-- ============================================================
-- 4. Files
-- ============================================================

Net.listen(Shared.Holding, function(player, holding)
    player.switchesWeapons = not holding.isOut
end)

-- Reload with the duplicator picked makes a contraption spawner. The
-- tool gun hands us Reload, with the player's settings for the tool,
-- instead of moving to the next tool.
Messages.post("tools:own_reload", { tool = Shared.TOOL })

Messages.listen("tools:reloaded", function(data: JsonValue?, _from: string)
    local asked = if type(data) == "table" then data :: any else nil
    local player = if asked and asked.tool == Shared.TOOL and type(asked.player) == "string" then Players.get(asked.player) else nil
    if not player or type(asked.settings) ~= "table" then
        return
    end
    local settings = asked.settings
    local key = if type(settings.spawnKey) == "string" then settings.spawnKey else ""
    local delay = if type(settings.spawnDelay) == "number" then settings.spawnDelay else 0
    local undo = if type(settings.undoDelay) == "number" then settings.undoDelay else 0
    Spawners.place(player, copies[player], key, delay, undo)
end)

Net.listen(Shared.SaveAsked, function(player)
    local copy = copies[player]
    if not copy then
        Toasts.show("Copy something first.", { to = player, key = "duplicator" })
        return
    end
    Files.save(player, copy)
    sendCopy(player, copy)
end)

Net.listen(Shared.OpenStarted, function(player, asked)
    Files.startOpening(player, asked.bytes, asked.count, asked.share)
end)

local function opened(player: ServerPlayer, copy: Copy)
    copies[player] = copy
    sendCopy(player, copy)
    Toasts.show(`Opened {copy.name}: {Copying.describe(copy.things, copy.joints)}.`, { to = player, key = "duplicator" })
end

Net.listen(Shared.FileIn, function(player, piece)
    local copy, text, isShare = Files.takePiece(player, piece.index, piece.text)
    if copy and isShare then
        PublicFiles.share(player, copy, text)
    elseif copy then
        opened(player, copy)
    end
end)

Net.listen(Shared.PublicAsked, function(player, asked)
    if asked.action == "delete" then
        PublicFiles.delete(player, asked.id)
        return
    end
    local copy = PublicFiles.open(player, asked.id, Files.copyFrom)
    if copy then
        opened(player, copy)
    end
end)

Events.PlayerLeft:connect(function(player)
    copies[player] = nil
    gathering[player] = nil
    Files.forget(player)
end)

return {}
