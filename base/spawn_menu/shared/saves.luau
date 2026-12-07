--!strict

-- ============================================================
-- The Saves tab's messages
-- ============================================================
-- (server/saves.luau answers them, client/modules/saves_page.luau
-- asks.) A save is the whole map as it is: everything in the world
-- that isn't the map's own, from everyone, with its joints, colors,
-- text, and settings. Saves live on the server, so a save that knows
-- whose each thing is never leaves it, and only those who may change
-- the server (the host, or with Base's admin mod anyone with its map
-- power) see the tab, save, load, or delete. The server checks that
-- every time.
--
-- Loading starts the save's map again for everyone, and puts
-- everything back as the new game starts.
-- ============================================================

-- "What saves are there?", sent as the tab opens.
local AskSaves: NetDescriptor<{}> = Net.define("spawn_menu_ask_saves", {})

-- Every save, newest first, as lists side by side: its id, name, map
-- (id and name), when it was made (os.time), how many things and
-- joints it holds, its card's picture (its biggest things and where
-- they are, as JSON), and the mods its things come from, with ", "
-- between.
export type SavesList = {
    ids: { string },
    names: { string },
    maps: { string },
    mapNames: { string },
    made: { number },
    things: { number },
    joints: { number },
    pictures: { string },
    needs: { string },
}

local SavesList: NetDescriptor<SavesList> = Net.define("spawn_menu_saves", {
    ids = "{string}",
    names = "{string}",
    maps = "{string}",
    mapNames = "{string}",
    made = "{number}",
    things = "{number}",
    joints = "{number}",
    pictures = "{string}",
    needs = "{string}",
})

-- Save the map as it is now, under `name`.
local SaveMap: NetDescriptor<{ name: string }> = Net.define("spawn_menu_save_map", { name = "string" })

-- Load a save: its map starts again, with everything put back.
local LoadSave: NetDescriptor<{ id: string }> = Net.define("spawn_menu_load_save", { id = "string" })

local DeleteSave: NetDescriptor<{ id: string }> = Net.define("spawn_menu_delete_save", { id = "string" })

-- What happened, for the menu's note: "Saved ...", or why not.
local SavesNote: NetDescriptor<{ text: string }> = Net.define("spawn_menu_saves_note", { text = "string" })

return table.freeze({
    AskSaves = AskSaves,
    SavesList = SavesList,
    SaveMap = SaveMap,
    LoadSave = LoadSave,
    DeleteSave = DeleteSave,
    SavesNote = SavesNote,
})
