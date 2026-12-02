--!strict

-- ============================================================
-- The spawn menu: right-clicking a tile
-- ============================================================
-- A pop-up menu (UI.menu) with everything you can do to one
-- thing: spawn it, favorite it, hide the mod it came from, copy
-- its name, or see how it's made. The items are rebuilt each time
-- it opens, so they always say what will happen ("Remove from
-- favorites" when it already is one).
--
-- "Change how this works" opens the game's Mods window at the mod
-- the thing came from (UI.openMods, which only works right after a
-- press, like choosing a line here): its guide, its files, and how
-- to change it with a mod of your own. That's the "wait, I can
-- change this?" moment, from the thing in front of you. Things the
-- game itself adds have no mod, so they don't get the line.
--
-- Bodies (in Ragdolls) also get "Wear as your body": Base dresses
-- you in it, if the game mode lets you pick (see spawn_menu.luau).
-- ============================================================

local Catalog = require("./catalog")
local MenuKeys = require("./menu_keys")
local Memory = require("./memory")

export type Actions = {
    spawn: (Catalog.Entry) -> (),
    wear: (Catalog.Entry) -> (),
    changed: () -> (),
    say: (text: string) -> (),
}

export type TileMenu = {
    open: (entry: Catalog.Entry) -> (),
}

-- A body you can walk around in: a rig the list spawns as a ragdoll,
-- that's humanoid (it walks with the game's own clips when it has none)
-- or has walking clips of its own. One without either would only slide along.
local function isWearable(entry: Catalog.Entry): boolean
    local spawns = entry.item.spawns
    local model = if entry.item.ragdoll and spawns then Models.get(spawns) else nil
    if model == nil or spawns == nil then
        return false
    end
    if Animation.rigOf(spawns) ~= nil then
        return true
    end
    for _, clip in model.clips do
        if clip.name == "walk_fwd" then
            return true
        end
    end
    return false
end

local function build(actions: Actions): TileMenu
    local menu = UI.menu({ items = {} })
    local menuFor: Catalog.Entry? = nil
    local menuLines: { string } = {}

    local function hide(entry: Catalog.Entry)
        Memory.toggleHidden(entry.source)
        local more = MenuKeys.marked().more
        local tip = if not Accessibility.current().hints
            then ""
            elseif Input.lastDevice() == "controller" and more
            then ` Press {more} on it under Sources to bring it back.`
            else " Right-click it under Sources to bring it back."
        actions.say(`Everything from {UI.escape(entry.sourceName)} is hidden now.{tip}`)
        actions.changed()
    end

    local function open(entry: Catalog.Entry)
        menuFor = entry
        local isFavorite = table.find(Memory.current().favorites, entry.id) ~= nil
        -- What each line does, in order; "-" is the divider.
        local lines: { { text: string, does: string } } = {
            { text = "Spawn", does = "spawn" },
            {
                text = if isFavorite then "Remove from favorites" else "Add to favorites",
                does = "favorite",
            },
            { text = "-", does = "" },
            { text = `Hide everything from {entry.sourceName}`, does = "hide" },
            { text = "Copy name", does = "copy" },
        }
        if isWearable(entry) then
            table.insert(lines, 2, { text = "Wear as your body", does = "wear" })
        end
        if entry.source ~= Catalog.GAME_SOURCE then
            table.insert(lines, { text = "Change how this works", does = "mods" })
        end
        local items = {}
        menuLines = {}
        for _, line in lines do
            table.insert(items, line.text)
            table.insert(menuLines, line.does)
        end
        menu.items = items
        menu:open()
    end

    menu.chosen:connect(function(item)
        local entry = menuFor
        if not entry then
            return
        end
        local does = menuLines[item]
        if does == "spawn" then
            actions.spawn(entry)
        elseif does == "wear" then
            actions.wear(entry)
        elseif does == "favorite" then
            Memory.toggleFavorite(entry.id)
            actions.changed()
        elseif does == "hide" then
            hide(entry)
        elseif does == "copy" then
            UI.copy(entry.name)
        elseif does == "mods" then
            UI.openMods(entry.source)
        end
    end)

    return { open = open }
end

return table.freeze({ build = build })
