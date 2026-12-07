--!strict

-- ============================================================
-- The Saves tab's messages
-- ============================================================
-- (server/saves.luau answers them, client/modules/saves_page.luau
-- asks.) A save is kept on the player's own computer, so it goes
-- from the server to the player when it's made, and back when it's
-- loaded. One message carries at most 16 KB of text, and a big
-- build is more, so a save travels as its JSON cut into PART_BYTES
-- pieces, each numbered, with the count, under one `ask` number the
-- player's game picked.
--
-- The player's game only asks. "Save what's mine" names nothing:
-- the server saves what that player owns. A load sends a save, and
-- the server checks every field of it (Entities.restore) and puts
-- each thing down as the player's, through the spawn rules.
-- ============================================================

-- Room for each piece, under Net's 16 KB a text.
local PART_BYTES = 15000

-- "Save what's mine": `ask` numbers the answer.
local SaveMine: NetDescriptor<{ ask: number }> = Net.define("spawn_menu_save_mine", { ask = "number" })

-- What the save holds, sent before its pieces: how many things and
-- joints, the mods its things come from, the model of its biggest
-- thing (its card's picture), and the number of pieces. `problem`
-- says why nothing was saved ("" when something was).
export type SaveMade = {
    ask: number,
    things: number,
    joints: number,
    needs: { string },
    picture: string,
    parts: number,
    problem: string,
}

local SaveMade: NetDescriptor<SaveMade> = Net.define("spawn_menu_save_made", {
    ask = "number",
    things = "number",
    joints = "number",
    needs = "{string}",
    picture = "string",
    parts = "number",
    problem = "string",
})

-- One piece of a save, either way: piece `part` of `parts`.
export type SavePart = { ask: number, part: number, parts: number, text: string }

local SavePart: NetDescriptor<SavePart> = Net.define("spawn_menu_save_part", {
    ask = "number",
    part = "number",
    parts = "number",
    text = "string",
})

local LoadPart: NetDescriptor<SavePart> = Net.define("spawn_menu_load_part", {
    ask = "number",
    part = "number",
    parts = "number",
    text = "string",
})

-- After its pieces: load the save where it was, or where the player
-- is aiming. `name` is what the player's undo list calls it.
export type Load = { ask: number, atCrosshair: boolean, name: string }

local Load: NetDescriptor<Load> = Net.define("spawn_menu_load", {
    ask = "number",
    atCrosshair = "boolean",
    name = "string",
})

-- What a load put down, and how many things were left out (models
-- the server doesn't have, or things its rules refused). `problem`
-- says why nothing was put down ("" when something was).
export type Loaded = { ask: number, things: number, skipped: number, problem: string }

local Loaded: NetDescriptor<Loaded> = Net.define("spawn_menu_loaded", {
    ask = "number",
    things = "number",
    skipped = "number",
    problem = "string",
})

-- Cuts `text` into pieces of at most PART_BYTES bytes, never inside
-- a letter that takes more than one byte.
local function cut(text: string): { string }
    local pieces = {}
    local from = 1
    while from <= #text do
        local to = math.min(from + PART_BYTES - 1, #text)
        while to < #text and to > from do
            local nextByte = string.byte(text, to + 1)
            if nextByte < 0x80 or nextByte >= 0xC0 then
                break
            end
            to -= 1
        end
        table.insert(pieces, string.sub(text, from, to))
        from = to + 1
    end
    return pieces
end

return table.freeze({
    PART_BYTES = PART_BYTES,
    SaveMine = SaveMine,
    SaveMade = SaveMade,
    SavePart = SavePart,
    LoadPart = LoadPart,
    Load = Load,
    Loaded = Loaded,
    cut = cut,
})
