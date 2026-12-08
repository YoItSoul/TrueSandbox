--!strict

-- ============================================================
-- The duplicator: what both sides need to know
-- ============================================================
-- The duplicator is one tool gun tool. A right click on a build copies
-- it and everything joined or attached to it; a left click pastes the
-- copy where you aim, as often as you like. The copy can be saved to a
-- file on your own computer and opened again later, on any server.
--
-- The tool is defined here, in shared/, so every player's tool gun
-- lists it. Its settings are the paste options; the tool gun keeps
-- them and hands them to the server with each click (Tools.onUse).
-- ============================================================

Tools.define("duplicator", {
    title = "Duplicator",
    category = "Building",
    hint = "Click to paste what you copied. {aim} on a build copies it and everything joined to it. {reload} makes a contraption spawner",
    aims = "anything",
    rightClick = true,
    order = 34,
    settings = {
        { id = "where", title = "Where it was", kind = "switch", default = false, help = "Paste it exactly where it was copied, wherever you aim." },
        { id = "frozen", title = "Frozen after", kind = "choice", default = 1, options = { "As copied", "Frozen", "Unfrozen" } },
        { id = "ghost", title = "Ghost", kind = "number", default = 100, min = 0, max = 100, step = 5, unit = "%", help = "How strongly the copy shows where you aim." },
        { id = "turn", title = "Turn", kind = "number", default = 0, min = -180, max = 180, step = 1, unit = "°", help = "How far the paste turns around its middle." },
        { id = "height", title = "Height", kind = "number", default = 0, min = -5, max = 10, step = 0.25, unit = "m", help = "How far above where you aim the paste goes." },
        { id = "spawnKey", title = "Spawner key", kind = "key", default = "", help = "The key that makes a spawner spawn its copy." },
        { id = "spawnDelay", title = "Spawn delay", kind = "number", default = 0, min = 0, max = 60, step = 0.5, unit = "s", help = "How long after its key a spawner's copy appears." },
        { id = "undoDelay", title = "Undo delay", kind = "number", default = 0, min = 0, max = 600, step = 1, unit = "s", help = "How long a spawned copy stays. 0 keeps it." },
    },
})

-- The full names the tool gun and other mods know it by.
local TOOL = "duplicator:duplicator"
local FROZEN_CHOICES = { "As copied", "Frozen", "Unfrozen" }

-- A file is cut into pieces to cross the network: a text field holds
-- 16 KB, so each piece is a little under that.
local PIECE_BYTES = 12000

-- A file cut into pieces, each cut where a letter starts, so no piece
-- ends halfway through one.
local function piecesOf(text: string): { string }
    local pieces = {}
    local at = 1
    while at <= #text do
        local stop = math.min(at + PIECE_BYTES - 1, #text)
        while stop > at and stop < #text and bit32.band(string.byte(text, stop + 1), 0xC0) == 0x80 do
            stop -= 1
        end
        table.insert(pieces, string.sub(text, at, stop))
        at = stop + 1
    end
    return pieces
end

-- What the copy is made of, for the ghost and the panel: each thing's
-- model, where it is from the copy's origin (the middle of its
-- bottom), and how it's turned. Empty lists mean nothing is copied.
-- things are what was just copied, for your game to outline a moment;
-- empty for a file. origin is where it was copied, for Where it was.
local Copied: NetDescriptor<{ name: string, joints: number, origin: vector, things: { Entity }, models: { string }, offsets: { vector }, rotations: { vector } }> = Net.define("duplicator_copied", {
    name = "string",
    origin = "vector",
    things = "{entity}",
    joints = "number",
    models = "{string}",
    offsets = "{vector}",
    rotations = "{vector}",
})

-- How far a paste, a save, or an open has got: share from 0 to 1, and
-- done once it's finished (or failed).
local Progress: NetDescriptor<{ label: string, share: number, done: boolean }> = Net.define("duplicator_progress", {
    label = "string",
    share = "number",
    done = "boolean",
})

-- Your game says when you take the duplicator out or put it away. While
-- it's out, the mouse wheel raises the paste instead of changing
-- weapons (player.switchesWeapons).
local Holding: NetDescriptor<{ isOut: boolean }> = Net.define("duplicator_holding", {
    isOut = "boolean",
})

-- Your game asks the server to save the copy. The server sends the
-- file back in pieces (FileOut), and your game keeps it.
local SaveAsked: NetDescriptor<{}> = Net.define("duplicator_save_asked", {})

local FileOut: NetDescriptor<{ id: number, index: number, count: number, text: string }> = Net.define("duplicator_file_out", {
    id = "number",
    index = "number",
    count = "number",
    text = "string",
})

-- Opening a file: your game says how big it is, then sends its pieces.
-- The server says no to a file too big, or too soon after the last.
-- Sharing a file to the public folder sends it the same way, with
-- share set.
local OpenStarted: NetDescriptor<{ bytes: number, count: number, share: boolean }> = Net.define("duplicator_open_started", {
    bytes = "number",
    count = "number",
    share = "boolean",
})

-- The server's public folder, when it has one: each file's id, name,
-- who shared it, its size and date, and whether you may delete it.
-- isOn is false on a server without one.
local PublicList: NetDescriptor<{ isOn: boolean, files: { { id: string, name: string, author: string, things: number, joints: number, bytes: number, date: string, mayDelete: boolean } } }> = Net.define("duplicator_public_list", {
    isOn = "boolean",
    files = { { id = "string", name = "string", author = "string", things = "number", joints = "number", bytes = "number", date = "string", mayDelete = "boolean" } },
})

-- Open a public file into your duplicator, or delete one.
local PublicAsked: NetDescriptor<{ id: string, action: string }> = Net.define("duplicator_public_asked", {
    id = "string",
    action = "string",
})

local QUICK: NetOptions = { maxPerSecond = 120 }
local FileIn: NetDescriptor<{ index: number, text: string }> = Net.define("duplicator_file_in", {
    index = "number",
    text = "string",
}, QUICK)

return table.freeze({
    TOOL = TOOL,
    FROZEN_CHOICES = FROZEN_CHOICES,
    PIECE_BYTES = PIECE_BYTES,
    piecesOf = piecesOf,
    Copied = Copied,
    Progress = Progress,
    Holding = Holding,
    SaveAsked = SaveAsked,
    FileOut = FileOut,
    OpenStarted = OpenStarted,
    PublicList = PublicList,
    PublicAsked = PublicAsked,
    FileIn = FileIn,
})
