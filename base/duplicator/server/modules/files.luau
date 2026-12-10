--!strict

-- ============================================================
-- The duplicator: files
-- ============================================================
-- Files live on each player's own computer, in this mod's Storage
-- on their game (client/modules/files.luau), never on the server.
--
-- Saving: your game asks, and the server writes the copy as a file
-- (JSON) and sends it back in pieces, a few each tick, since one
-- message holds at most 16 KB of text.
--
-- Opening: your game says how big the file is, then sends it in
-- pieces. The server takes one file a player at a time, none bigger
-- than biggestFile, and none sooner than fileSeconds after the last
-- (so a player can't flood the server). Every field is checked: the
-- server decodes the JSON, checks it's a duplicator file, and each
-- thing is checked again by Entities.restore when it's pasted.
--
-- A file can be made up by anyone, so its values only come back for
-- the tool gun's things and for mods that say theirs are safe to
-- paste: Messages.post("duplicator:safe_values", { prefix = "my_mod:" }).
-- ============================================================

local Copying = require("./copying")
local Shared = require("../../shared/duplicator")

type Copy = Copying.Copy

local FORMAT = "true_sandbox.dupe"
local VERSION = 1
local PIECES_A_TICK = 4
local GIVE_UP_SECONDS = 30 -- an open that stops part way is dropped after this

type Settings = { mostThings: number, biggestFile: number, fileSeconds: number }

type Sending = { player: ServerPlayer, id: number, pieces: { string }, next: number }
type Receiving = { count: number, bytes: number, pieces: { [number]: string }, got: number, started: number, isShare: boolean }

local settings: Settings = { mostThings = 500, biggestFile = 8 * 1024 * 1024, fileSeconds = 2 }
local safeValues: { string } = { "tools_", "tools:" }
local sending: { Sending } = {}
-- Pieces go out on the physics step only while a file is on its way.
local followSending: () -> ()
local receiving: { [ServerPlayer]: Receiving } = {}
local lastAction: { [ServerPlayer]: number } = {}
local files = 0

Messages.listen("duplicator:safe_values", function(data: JsonValue?, _from: string)
    local prefix = if type(data) == "table" then (data :: any).prefix else nil
    if type(prefix) == "string" and prefix ~= "" and not table.find(safeValues, prefix) then
        table.insert(safeValues, prefix)
    end
end)

local function tell(player: ServerPlayer, text: string)
    Toasts.show(text, { to = player, key = "duplicator" })
end

-- Whether a player may start another file action now.
local function mayAct(player: ServerPlayer): boolean
    local now = Timers.now()
    local open = receiving[player]
    if open and now - open.started > GIVE_UP_SECONDS then
        receiving[player] = nil
    end
    if receiving[player] or now - (lastAction[player] or -math.huge) < settings.fileSeconds then
        tell(player, "The duplicator is busy.")
        return false
    end
    lastAction[player] = now
    return true
end

-- ============================================================
-- 1. Saving
-- ============================================================

local function nameFor(): string
    local session = Session.current()
    local map = if session then session.map.name else "Copy"
    return `{map} {os.date("%d %b %H.%M")}`
end

local function save(player: ServerPlayer, copy: Copy)
    if not mayAct(player) then
        return
    end
    local name = if copy.name ~= "" then copy.name else nameFor()
    copy.name = name
    local file: JsonValue = {
        format = FORMAT,
        version = VERSION,
        name = name,
        things = copy.things,
        joints = copy.joints,
        save = copy.saved :: any,
    }
    files += 1
    table.insert(sending, { player = player, id = files, pieces = Shared.piecesOf(Json.encode(file)), next = 1 })
    followSending()
end

local function sendSome(job: Sending): boolean
    if not job.player:isValid() then
        return true
    end
    local count = #job.pieces
    for _ = 1, PIECES_A_TICK do
        if job.next > count then
            break
        end
        Net.sendTo(Shared.FileOut, job.player, { id = job.id, index = job.next, count = count, text = job.pieces[job.next] })
        job.next += 1
    end
    local isDone = job.next > count
    Net.sendTo(Shared.Progress, job.player, { label = "Saving", share = (job.next - 1) / count, done = isDone })
    return isDone
end

local tickListener: Connection? = nil

local function everyTick()
    local job = sending[1]
    if job and sendSome(job) then
        table.remove(sending, 1)
    end
    if #sending == 0 and tickListener then
        tickListener:disconnect()
        tickListener = nil
    end
end

function followSending()
    if not tickListener then
        tickListener = Events.FixedUpdate:connect(everyTick)
    end
end

-- ============================================================
-- 2. Opening
-- ============================================================

-- The copy in a file, or nil and why not.
local function copyFrom(text: string): (Copy?, string?)
    local decoded = Json.decode(text)
    local file = if type(decoded) == "table" then decoded :: any else nil
    if not file or file.format ~= FORMAT or type(file.save) ~= "table" then
        return nil, "That isn't a duplicator file."
    end
    local saved = file.save
    if type(saved.entities) ~= "table" or #saved.entities == 0 then
        return nil, "That file has nothing in it."
    end
    if #saved.entities > settings.mostThings then
        return nil, `That file has more than {settings.mostThings} things.`
    end
    local joints = if type(saved.joints) == "table" then #saved.joints else 0
    local name = if type(file.name) == "string" then string.sub(file.name, 1, 80) else "File"
    return { saved = saved, name = name, things = #saved.entities, joints = joints, fromFile = true }, nil
end

local function startOpening(player: ServerPlayer, bytes: number, count: number, isShare: boolean)
    if bytes > settings.biggestFile then
        tell(player, `That file is too big: this server takes up to {math.floor(settings.biggestFile / 1024 / 1024)} MB.`)
        return
    end
    if count < 1 or count > math.ceil(settings.biggestFile / Shared.PIECE_BYTES) + 1 or not mayAct(player) then
        return
    end
    receiving[player] = { count = count, bytes = bytes, pieces = {}, got = 0, started = Timers.now(), isShare = isShare }
end

-- Gives back the opened copy once the last piece is in, with the
-- file's text and whether it's being shared.
local function takePiece(player: ServerPlayer, index: number, text: string): (Copy?, string, boolean)
    local open = receiving[player]
    if not open or index < 1 or index > open.count or open.pieces[index] then
        return nil, "", false
    end
    open.pieces[index] = text
    open.got += 1
    local label = if open.isShare then "Sharing" else "Opening"
    Net.sendTo(Shared.Progress, player, { label = label, share = open.got / open.count, done = open.got == open.count })
    if open.got < open.count then
        return nil, "", false
    end
    receiving[player] = nil
    local whole = table.concat(open.pieces)
    local copy, why = copyFrom(whole)
    if not copy then
        tell(player, why or "That file couldn't be opened.")
    end
    return copy, whole, open.isShare
end

local function forget(player: ServerPlayer)
    receiving[player] = nil
    lastAction[player] = nil
end

local function setUp(loaded: Settings)
    settings = loaded
end

local function valuesFor(copy: Copy): boolean | { string }
    return if copy.fromFile then table.clone(safeValues) else true
end

return table.freeze({
    copyFrom = copyFrom,
    save = save,
    startOpening = startOpening,
    takePiece = takePiece,
    forget = forget,
    setUp = setUp,
    valuesFor = valuesFor,
})
