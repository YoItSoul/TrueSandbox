--!strict

-- ============================================================
-- The duplicator: your files, on your own computer
-- ============================================================
-- Files are kept in this mod's Storage on your game, so they're yours
-- on any server. mod.toml asks for the file_storage permission, which
-- gives a mod 64 MB instead of 1 MB.
--
-- Two kinds of keys:
--
--   "files"        the list: each file's id, name, folder, size,
--                  date, and how many things and joints it has
--   "file:<id>"    the file itself, as the server wrote it (JSON)
--
-- Saving: the server sends the file in pieces (Shared.FileOut), and
-- once they're all in, it's kept here. Opening: we tell the server how
-- big the file is, then send it a piece at a time.
-- ============================================================

local Shared = require("../../shared/duplicator")

export type Public = {
    id: string,
    name: string,
    author: string,
    things: number,
    joints: number,
    bytes: number,
    date: string,
    mayDelete: boolean,
}

export type Entry = {
    id: string,
    name: string,
    folder: string,
    things: number,
    joints: number,
    bytes: number,
    date: string,
}

type Arriving = { count: number, pieces: { [number]: string }, got: number }

local INDEX = "files"
local MOST_NAME = 60 -- letters
local PIECES_A_SECOND = 100

local entries: { Entry } = {}
local arriving: { [number]: Arriving } = {}
local outgoing: { string } = {}
local sendWait = 0
local changed: { () -> () } = {}
local made = 0
local publicOn = false
local publicFiles: { Public } = {}

local function tellChanged()
    for _, listener in changed do
        listener()
    end
end

local function onChanged(listener: () -> ())
    table.insert(changed, listener)
end

-- Storage past 64 MB is an error, so each write is tried.
local function keep(key: string, value: JsonValue?): boolean
    local isKept, change = pcall(Storage.set, key, value)
    if not isKept or change.problem then
        Toasts.show("There's no room left for duplicator files. Delete some first.")
        return false
    end
    return true
end

local function keepIndex()
    keep(INDEX, entries :: any)
    tellChanged()
end

-- ============================================================
-- 1. The list
-- ============================================================

local function isEntry(value: any): boolean
    return type(value) == "table" and type(value.id) == "string" and type(value.name) == "string"
end

local function load()
    entries = {}
    for _, value in Storage.get(INDEX, {} :: { any }) do
        if isEntry(value) then
            table.insert(entries, value)
        end
    end
end

local function all(): { Entry }
    return entries
end

local function find(id: string): Entry?
    for _, entry in entries do
        if entry.id == id then
            return entry
        end
    end
    return nil
end

local function textOf(id: string): string?
    local text = Storage.get(`file:{id}`)
    return if type(text) == "string" then text else nil
end

local function cleaned(name: string): string
    local trimmed = string.match(name, "^%s*(.-)%s*$") or ""
    if utf8.len(trimmed) and (utf8.len(trimmed) :: number) > MOST_NAME then
        trimmed = string.sub(trimmed, 1, (utf8.offset(trimmed, MOST_NAME + 1) :: number) - 1)
    end
    return trimmed
end

local function rename(id: string, name: string)
    local entry = find(id)
    local fresh = cleaned(name)
    if entry and fresh ~= "" then
        entry.name = fresh
        keepIndex()
    end
end

local function move(id: string, folder: string)
    local entry = find(id)
    if entry then
        entry.folder = cleaned(folder)
        keepIndex()
    end
end

local function delete(id: string)
    for index, entry in entries do
        if entry.id == id then
            table.remove(entries, index)
            Storage.remove(`file:{id}`)
            keepIndex()
            return
        end
    end
end

-- ============================================================
-- 2. Saving: pieces from the server
-- ============================================================

local function keepFile(text: string)
    local decoded = Json.decode(text)
    local file = if type(decoded) == "table" then decoded :: any else {}
    made += 1
    local id = `{os.time()}_{made}`
    if not keep(`file:{id}`, text) then
        return
    end
    table.insert(entries, 1, {
        id = id,
        name = if type(file.name) == "string" then cleaned(file.name) else "Copy",
        folder = "",
        things = if type(file.things) == "number" then file.things else 0,
        joints = if type(file.joints) == "number" then file.joints else 0,
        bytes = #text,
        date = os.date("%d %b") :: string,
    })
    keepIndex()
    Toasts.show(`Saved {entries[1].name}.`)
end

Net.listen(Shared.FileOut, function(piece)
    local file = arriving[piece.id] or { count = piece.count, pieces = {}, got = 0 }
    arriving[piece.id] = file
    if file.pieces[piece.index] then
        return
    end
    file.pieces[piece.index] = piece.text
    file.got += 1
    if file.got >= file.count then
        arriving[piece.id] = nil
        keepFile(table.concat(file.pieces))
    end
end)

-- ============================================================
-- 3. Opening: pieces to the server
-- ============================================================

-- Opening sends the file to the server, to put it in your duplicator.
-- Sharing sends it the same way, for the server's public folder.
local startSending: () -> ()

local function send(id: string, isShare: boolean)
    local text = textOf(id)
    if not text then
        Toasts.show("That file is missing.")
        return
    end
    if #outgoing > 0 then
        Toasts.show("The duplicator is busy.")
        return
    end
    outgoing = Shared.piecesOf(text)
    Net.send(Shared.OpenStarted, { bytes = #text, count = #outgoing, share = isShare })
    sendWait = 0
    startSending()
end

-- The pieces go a few a frame, under the server's limit of 120 a
-- second, and the frames stop once the last one has gone.
local sent = 0
local frameListener: Connection? = nil

local function sendSome(delta: number)
    sendWait += delta * PIECES_A_SECOND
    while sendWait >= 1 and sent < #outgoing do
        sendWait -= 1
        sent += 1
        Net.send(Shared.FileIn, { index = sent, text = outgoing[sent] })
    end
    if sent >= #outgoing then
        outgoing = {}
        sent = 0
        if frameListener then
            frameListener:disconnect()
            frameListener = nil
        end
    end
end

function startSending()
    if not frameListener then
        frameListener = Events.Update:connect(sendSome)
    end
end

local function open(id: string)
    send(id, false)
end

local function share(id: string)
    send(id, true)
end

-- ============================================================
-- 4. The server's public folder
-- ============================================================
-- Its files stay on the server: we only hear their names and sizes.

Net.listen(Shared.PublicList, function(list)
    publicOn = list.isOn
    publicFiles = list.files
    tellChanged()
end)

local function isPublicOn(): boolean
    return publicOn
end

local function public(): { Public }
    return publicFiles
end

local function findPublic(id: string): Public?
    for _, file in publicFiles do
        if file.id == id then
            return file
        end
    end
    return nil
end

local function openPublic(id: string)
    Net.send(Shared.PublicAsked, { id = id, action = "open" })
end

local function deletePublic(id: string)
    Net.send(Shared.PublicAsked, { id = id, action = "delete" })
end

-- What a file's ghost or picture is made of: each thing's model,
-- place, and turn.
local function partsOf(id: string): { ModelPreviewPart }
    local decoded = Json.decode(textOf(id) or "")
    local file = if type(decoded) == "table" then decoded :: any else {}
    local parts: { ModelPreviewPart } = {}
    local things = if type(file.save) == "table" and type(file.save.entities) == "table" then file.save.entities else {}
    for _, record in things do
        local at = if type(record.position) == "table" then record.position else { 0, 0, 0 }
        local turn = if type(record.rotation) == "table" then record.rotation else { 0, 0, 0 }
        if type(record.model) == "string" then
            table.insert(parts, { model = record.model, offset = vector.create(at[1] or 0, at[2] or 0, at[3] or 0), rotation = vector.create(turn[1] or 0, turn[2] or 0, turn[3] or 0) })
        end
    end
    return parts
end

load()

return table.freeze({
    all = all,
    find = find,
    rename = rename,
    move = move,
    delete = delete,
    open = open,
    share = share,
    isPublicOn = isPublicOn,
    public = public,
    findPublic = findPublic,
    openPublic = openPublic,
    deletePublic = deletePublic,
    partsOf = partsOf,
    onChanged = onChanged,
})
