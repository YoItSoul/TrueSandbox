--!strict

-- ============================================================
-- Sandbox: autosave
-- ============================================================
-- Builds shouldn't vanish when the game stops or crashes. Every two
-- minutes, and as the session ends, Sandbox saves everything players
-- made on this map (Entities.save): every thing someone owns, with
-- its joints, parts, colors, and values. It leaves out the map's own
-- pieces (tagged "map") and anything a mod tags "unsaved".
--
-- Saves go in Sandbox's own folder as autosave/<map>/<time>.dat,
-- packed small (Json.encode, then Text.compress). The last five are
-- kept, so one bad save never loses everything: a save that won't
-- read is skipped for the one before it.
--
-- When a Sandbox game starts on a map with a save, the host is asked
-- on a card (client/bring_back.luau):
--
--   Bring back what was built here?
--   48 things were saved here 3 minutes ago.
--   [Bring back]   Start fresh
--
-- Bringing it back puts everything where it was, each thing with its
-- owner if they're here and with the host if not, in collision groups
-- of their own (freshGroups). Nothing is saved until the host answers,
-- so the saves are safe while the question waits. On a server with no
-- host playing, the first player with the map power (admin:map) is
-- asked instead.
--
-- The host can switch autosave off in Sandbox's settings when the
-- game starts (the "autosave" setting in mod.toml). Servers and other
-- mods can save at once with Messages.post("sandbox:save_now", nil).
--
-- Other mods keep their own part of the world in the same save, like
-- the tool gun's Timeline keeping everyone's shots:
--
--   Messages.ask("sandbox:saving", { parts = {} })
--                    asked right before each save: a mod puts its
--                    part, plain data, in parts[its own id]
--   "sandbox:brought_back"  { parts, matchId }, posted after the
--                    build comes back, with who brought it back
--
-- Things come back as new entities, so a part names them by values
-- it gave them (values come back with the things), never by id.
-- ============================================================

local Shared = require("../shared/autosave")

local EVERY_SECONDS = 120
local KEPT_VERSIONS = 5
local LEFT_OUT_TAGS = { "map", "unsaved" }

type Waiting = { saved: JsonValue, parts: JsonValue, things: number, savedAt: number }

local isOn = Session.modeSettings().autosave ~= false
local mapId: string? = nil
-- True once the host answered, or there was nothing to bring back.
-- Until then nothing is saved, so a waiting save is never written over.
local isSettled = false
local waiting: Waiting? = nil
local asked: ServerPlayer? = nil

-- ============================================================
-- 1. The files
-- ============================================================
-- Each save is named by when it was made, in seconds since 1970 and
-- twelve digits long, so sorting the names sorts them by time.

local function folder(): string
    return `autosave/{mapId}`
end

local function savesNewestFirst(): { FileEntry }
    local saves: { FileEntry } = {}
    for _, entry in Files.all(folder()) do
        if not entry.isFolder and string.match(entry.name, "^%d+%.dat$") then
            table.insert(saves, entry)
        end
    end
    table.sort(saves, function(first: FileEntry, second: FileEntry): boolean
        return first.name > second.name
    end)
    return saves
end

local function prune()
    for index, entry in savesNewestFirst() do
        if index > KEPT_VERSIONS then
            Files.remove(entry.path)
        end
    end
end

-- A save as it was written, or nil when it won't read.
local function read(entry: FileEntry): JsonValue?
    local contents = Files.read(entry.path)
    local packed = contents.text
    if not packed then
        return nil
    end
    local isUnpacked, text = pcall(Text.decompress, buffer.fromstring(packed))
    if not isUnpacked then
        return nil
    end
    local saved = Json.decode(text)
    return saved
end

-- The newest save that reads, or nil. A save holds the world and
-- other mods' parts; one from before parts is the world alone.
local function newest(): Waiting?
    for _, entry in savesNewestFirst() do
        local file: any = read(entry)
        local saved = if type(file) == "table" and type(file.world) == "table" then file.world else file
        if type(saved) == "table" and type(saved.entities) == "table" then
            local savedAt = tonumber(string.match(entry.name, "^(%d+)")) or 0
            local parts = if type(file.parts) == "table" then file.parts else {}
            return { saved = saved, parts = parts, things = #saved.entities, savedAt = savedAt }
        end
    end
    return nil
end

-- ============================================================
-- 2. Saving
-- ============================================================

local function isKept(entity: ServerEntity): boolean
    if entity.owner == nil then
        return false
    end
    for _, tag in LEFT_OUT_TAGS do
        if entity:hasTag(tag) then
            return false
        end
    end
    return true
end

local function save()
    if not isOn or not isSettled or not mapId then
        return
    end
    local things = {}
    for _, entity in Entities.all() do
        if isKept(entity) then
            table.insert(things, entity)
        end
    end
    if #things == 0 then
        return
    end
    local saved = Entities.save(things, { origin = vector.zero, owners = true })
    local asked = Messages.ask("sandbox:saving", { parts = {} })
    local parts = if asked and type(asked.parts) == "table" then asked.parts else {}
    local file: JsonValue = { world = saved :: any, parts = parts }
    local packed = Text.compress(Json.encode(file))
    local change = Files.write(`{folder()}/{string.format("%012d", os.time())}.dat`, buffer.tostring(packed))
    if change.problem then
        Log.warn(`Sandbox couldn't autosave: {change.problem}`)
        return
    end
    prune()
end

-- ============================================================
-- 3. Asking the host
-- ============================================================

local function mayAnswer(player: ServerPlayer): boolean
    if player.isHost then
        return true
    end
    local known, has = pcall(Permissions.has, player, "admin:map", nil)
    return known and has == true
end

local function askSomeone()
    local save = waiting
    if not save or (asked and asked:isValid()) then
        return
    end
    asked = nil
    for _, player in Players.all() do
        if not player.isBot and mayAnswer(player) then
            asked = player
            Net.sendTo(Shared.Ask, player, { things = save.things, secondsAgo = math.max(0, os.time() - save.savedAt) })
            return
        end
    end
end

-- Everything back where it was. Things whose owner is here go back
-- to them; the rest go to whoever said to bring them back.
local function bringBack(player: ServerPlayer, save: Waiting)
    local result = Entities.restore(save.saved, { owners = true, freshGroups = true, skipMissing = true })
    if result.problem then
        Messages.post("chat:tell", { matchId = player.matchId, text = `The build couldn't come back: {result.problem}` })
        return
    end
    for _, entity in result.entities do
        if entity:isValid() and entity.owner == nil then
            entity.owner = player
        end
    end
    Messages.post("sandbox:brought_back", { parts = save.parts, matchId = player.matchId })
    local missing = if result.skipped > 0 then ` {result.skipped} were left out, since their mods aren't here.` else ""
    Messages.post("chat:tell", { matchId = player.matchId, text = `Brought back {#result.entities} things.{missing}` })
end

Net.listen(Shared.Answer, function(player, answer)
    local save = waiting
    if not save or player ~= asked then
        return
    end
    waiting = nil
    asked = nil
    isSettled = true
    if answer.bring then
        bringBack(player, save)
    end
end)

-- ============================================================
-- 4. When it happens
-- ============================================================

Events.SessionStarted:connect(function()
    local session = Session.current()
    if not isOn or not session then
        return
    end
    mapId = session.map.id
    waiting = newest()
    isSettled = waiting == nil
    askSomeone()
end)

Events.PlayerJoined:connect(function()
    askSomeone()
end)

Events.PlayerLeft:connect(function(player)
    if player == asked then
        asked = nil
        Timers.after(0, askSomeone)
    end
end)

Timers.every(EVERY_SECONDS, save)
Events.SessionEnding:connect(save)
Messages.listen("sandbox:save_now", function()
    save()
end)
