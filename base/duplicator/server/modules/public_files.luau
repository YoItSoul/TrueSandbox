--!strict

-- ============================================================
-- The duplicator: the server's public folder
-- ============================================================
-- A server can keep a public folder of duplicator files that anyone
-- on it may open. It's off unless the server's host turns it on
-- (publicFolder in duplicator.toml) or a game mode does
-- ("duplicator:setup").
--
-- Right click one of your files and Share to Public: your game sends
-- it the way it sends a file you open, and the server checks it and
-- keeps it in this mod's Storage on the server. Everyone's panel shows
-- the Public folder. Opening a public file puts it straight in your
-- duplicator, with no file to send, and its values are filtered like
-- any file's.
--
-- Whoever shared a file may delete it, as may anyone with the
-- "duplicator:public_files" permission (admins, to start with).
-- ============================================================

local Copying = require("./copying")
local Shared = require("../../shared/duplicator")

type Copy = Copying.Copy

export type Settings = { isOn: boolean, mostFiles: number, mostEach: number }

type Entry = {
    id: string,
    name: string,
    author: string,
    authorId: string,
    things: number,
    joints: number,
    bytes: number,
    date: string,
}

local INDEX = "public"

local MayDeleteAny = Permissions.define("public_files", {
    description = "Delete anyone's files in the duplicator's public folder",
    default = "admin",
})

local settings: Settings = { isOn = false, mostFiles = 100, mostEach = 10 }
local entries: { Entry } = {}
local made = 0

local function tell(player: ServerPlayer, text: string)
    Toasts.show(text, { to = player, key = "duplicator" })
end

local function load()
    entries = {}
    for _, value in Storage.get(INDEX, {} :: { any }) do
        if type(value) == "table" and type(value.id) == "string" and type(value.name) == "string" then
            table.insert(entries, value)
        end
    end
end

local function find(id: string): (Entry?, number)
    for index, entry in entries do
        if entry.id == id then
            return entry, index
        end
    end
    return nil, 0
end

local function mayDelete(player: ServerPlayer, entry: Entry): boolean
    local account = player.accountId
    return (account ~= nil and account == entry.authorId) or Permissions.has(player, MayDeleteAny)
end

-- ============================================================
-- 1. The list each player sees
-- ============================================================

local function sendTo(player: ServerPlayer)
    local files = {}
    if settings.isOn then
        for _, entry in entries do
            table.insert(files, {
                id = entry.id,
                name = entry.name,
                author = entry.author,
                things = entry.things,
                joints = entry.joints,
                bytes = entry.bytes,
                date = entry.date,
                mayDelete = mayDelete(player, entry),
            })
        end
    end
    Net.sendTo(Shared.PublicList, player, { isOn = settings.isOn, files = files })
end

local function sendToAll()
    for _, player in Players.all() do
        sendTo(player)
    end
end

local function keepIndex()
    local isKept, change = pcall(Storage.set, INDEX, entries :: any)
    if not isKept or change.problem then
        Log.warn("duplicator: the public folder's list couldn't be kept")
    end
    sendToAll()
end

Events.PlayerJoined:connect(sendTo)

-- ============================================================
-- 2. Sharing, opening, and deleting
-- ============================================================

local function countOf(authorId: string): number
    local count = 0
    for _, entry in entries do
        if entry.authorId == authorId then
            count += 1
        end
    end
    return count
end

-- Why a player can't share a file now, or nil.
local function refusal(player: ServerPlayer): string?
    if not settings.isOn then
        return "This server has no public folder."
    elseif #entries >= settings.mostFiles then
        return "The public folder is full."
    elseif countOf(player.accountId or "") >= settings.mostEach then
        return `You've shared {settings.mostEach} files already. Delete one first.`
    end
    return nil
end

local function share(player: ServerPlayer, copy: Copy, text: string)
    local why = refusal(player)
    if why then
        tell(player, why)
        return
    end
    made += 1
    local id = `{os.time()}_{made}`
    local isKept, change = pcall(Storage.set, `file:{id}`, text)
    if not isKept or change.problem then
        tell(player, "The server has no room left for public files.")
        return
    end
    table.insert(entries, 1, {
        id = id,
        name = copy.name,
        author = player.name,
        authorId = player.accountId or "",
        things = copy.things,
        joints = copy.joints,
        bytes = #text,
        date = os.date("%d %b") :: string,
    })
    keepIndex()
    tell(player, `Shared {copy.name} to Public.`)
end

-- The copy in a public file, read with the same checks as any file.
local function open(player: ServerPlayer, id: string, read: (string) -> (Copy?, string?)): Copy?
    local entry = find(id)
    local text = Storage.get(`file:{id}`)
    if not settings.isOn or not entry or type(text) ~= "string" then
        tell(player, "That file isn't in the public folder.")
        return nil
    end
    local copy, why = read(text)
    if not copy then
        tell(player, why or "That file couldn't be opened.")
    end
    return copy
end

local function delete(player: ServerPlayer, id: string)
    local entry, index = find(id)
    if not entry then
        return
    end
    if not mayDelete(player, entry) then
        tell(player, "Only whoever shared it, or an admin, may delete it.")
        return
    end
    table.remove(entries, index)
    Storage.remove(`file:{id}`)
    keepIndex()
    tell(player, `Deleted {entry.name} from Public.`)
end

local function setUp(loaded: Settings)
    settings = loaded
    sendToAll()
end

load()

return table.freeze({ share = share, open = open, delete = delete, setUp = setUp })
