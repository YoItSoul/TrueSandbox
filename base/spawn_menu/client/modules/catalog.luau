--!strict

-- ============================================================
-- The spawn menu: everything you can spawn, and finding it
-- ============================================================
-- Spawnlist.all() lists what every mod added. We add a little to
-- each entry: which mod it came from (the part of its id before
-- ":") and a readable name for that mod, whether it's a prop or a
-- weapon, the model to draw on its tile (the item's `picture`, a
-- prop's own model, a weapon's still `model`, or its `viewModel`
-- when it has none; only a thing with none of these shows its
-- initials), and the tab it goes on
-- (an item's own `tab`, or Weapons, Vehicles, NPCs, or Spawn for
-- everything else).
--
-- Search forgives typos: the letters you type only have to appear
-- in order ("crt" finds "crate"). Start a word with @ to search
-- one mod ("@crates"), or # for a category ("#weapons"). Search
-- looks through every tab at once.
--
-- A server can list thousands of things, so the work done for
-- each one is kept small: its names are made lowercase once, when
-- the entry is made, the search is split into words once per
-- refill, and the side list's counts come from one pass over
-- everything (`countAll`) instead of one pass for each row.
-- ============================================================

local Memory = require("./memory")

export type Kind = "prop" | "weapon"

-- What search compares, made lowercase once.
export type Lowercase = {
    name: string,
    category: string,
    source: string,
    sourceName: string,
}

export type Entry = {
    id: string,
    name: string,
    category: string,
    source: string,
    sourceName: string,
    tab: string,
    kind: Kind,
    model: string?,
    isLocked: boolean,
    item: SpawnItem,
    lower: Lowercase,
}

export type View = {
    section: "recent" | "favorites" | "new" | "category" | "source" | "all",
    value: string?,
}

local function modelFor(item: SpawnItem): string?
    if item.previewModel then
        return item.previewModel
    end
    if item.spawns then
        return item.spawns
    end
    local weapon = if item.gives then Weapons.get(item.gives) else nil
    if not weapon then
        return nil
    end
    return weapon.model or weapon.viewModel
end

-- The tabs the game knows, in order. Tabs mods add come after.
local TAB_ORDER = { "Spawn", "Weapons", "Vehicles", "NPCs" }
local GAME_SOURCE = "game"

local function tabFor(item: SpawnItem): string
    if item.tab then
        return item.tab
    elseif item.gives then
        return "Weapons"
    elseif item.category == "Vehicles" or item.category == "NPCs" then
        return item.category
    end
    return "Spawn"
end

-- A mod's own name, from its mod.toml ("true" is "True Content").
-- Things the game itself adds have no mod, so they say "Game". A
-- mod with a thousand things asks once, not a thousand times.
local sourceNames: { [string]: string } = { [GAME_SOURCE] = "Game" }

local function sourceNameOf(source: string): string
    local known = sourceNames[source]
    if known then
        return known
    end
    local name = Mod.nameOf(source) or source
    sourceNames[source] = name
    return name
end

-- Whether you may use an item can change during a game (a value
-- like a rank can be set later, and you only exist once you've
-- spawned), so the menu asks again each time it redraws. Asking
-- the game (Spawnlist.canUse) takes about 10 µs, which for 2,400
-- things would be 24 ms every refill. Only a restricted item's
-- answer can change, though: anything else is open to everyone
-- who's here, while it's on the list (and `refreshed`, below,
-- keeps the list current). So only restricted items are asked.
local function isLockedFor(item: SpawnItem, isHere: boolean): boolean
    if item.isRestricted then
        return not Spawnlist.canUse(item)
    end
    return not isHere
end

local function entryFor(item: SpawnItem, isHere: boolean): Entry
    local separator = string.find(item.id, ":", 1, true)
    local source = if separator then string.sub(item.id, 1, separator - 1) else GAME_SOURCE
    local sourceName = sourceNameOf(source)
    return {
        id = item.id,
        name = item.name,
        category = item.category,
        source = source,
        sourceName = sourceName,
        tab = tabFor(item),
        kind = if item.gives then "weapon" else "prop",
        model = modelFor(item),
        isLocked = isLockedFor(item, isHere),
        item = item,
        lower = {
            name = string.lower(item.name),
            category = string.lower(item.category),
            source = string.lower(source),
            sourceName = string.lower(sourceName),
        },
    }
end

local function byName(first: Entry, second: Entry): boolean
    return first.name < second.name
end

local function all(): { Entry }
    local entries: { Entry } = {}
    local isHere = LocalPlayer:isValid()
    for _, item in Spawnlist.all() do
        table.insert(entries, entryFor(item, isHere))
    end
    table.sort(entries, byName)
    return entries
end

-- ============================================================
-- When the list changes during a game
-- ============================================================
-- The server can take things off the spawn list while you play
-- (Spawnlist.remove reaches every player's game) and put them back
-- (Spawnlist.add again), and a mod can add things, or add one again
-- with a new name or lock. Events.SpawnlistChanged says so, and
-- the menu calls this (spawn_menu.luau, section 6). When the list
-- is the same after all, this gives back nil and nothing changes.
-- When it isn't, it gives back the new entries, reusing each one
-- that's still there unchanged, so only what's new is made.
local function isSameItem(kept: SpawnItem, item: SpawnItem): boolean
    return kept.name == item.name
        and kept.category == item.category
        and kept.tab == item.tab
        and kept.spawns == item.spawns
        and kept.gives == item.gives
        and kept.isRestricted == item.isRestricted
end

local function refreshed(entries: { Entry }): { Entry }?
    local items = Spawnlist.all()
    local byId: { [string]: Entry } = {}
    for _, entry in entries do
        byId[entry.id] = entry
    end
    local isSame = #items == #entries
    for _, item in items do
        if not isSame then
            break
        end
        local kept = byId[item.id]
        isSame = kept ~= nil and isSameItem(kept.item, item)
    end
    if isSame then
        return nil
    end
    local fresh: { Entry } = {}
    local isHere = LocalPlayer:isValid()
    for _, item in items do
        local kept = byId[item.id]
        local entry = if kept and isSameItem(kept.item, item) then kept else entryFor(item, isHere)
        table.insert(fresh, entry)
    end
    table.sort(fresh, byName)
    return fresh
end

local function refreshLocks(entries: { Entry })
    local isHere = LocalPlayer:isValid()
    for _, entry in entries do
        entry.isLocked = isLockedFor(entry.item, isHere)
    end
end

-- ============================================================
-- Search
-- ============================================================

local function appearsInOrder(wanted: string, text: string): boolean
    local position = 1
    for index = 1, #wanted do
        local found = string.find(text, string.sub(wanted, index, index), position, true)
        if not found then
            return false
        end
        position = found + 1
    end
    return true
end

local function matchesWord(entry: Entry, word: string): boolean
    local lower = entry.lower
    local first = string.sub(word, 1, 1)
    local rest = string.sub(word, 2)
    if first == "@" then
        return appearsInOrder(rest, lower.source) or appearsInOrder(rest, lower.sourceName)
    elseif first == "#" then
        return appearsInOrder(rest, lower.category)
    end
    return appearsInOrder(word, lower.name) or appearsInOrder(word, lower.category)
end

-- The search, split into lowercase words once for the whole list.
local function wordsOf(search: string): { string }
    local words = {}
    for word in string.gmatch(string.lower(search), "%S+") do
        table.insert(words, word)
    end
    return words
end

local function matches(entry: Entry, words: { string }): boolean
    for _, word in words do
        if not matchesWord(entry, word) then
            return false
        end
    end
    return true
end

-- ============================================================
-- Views: what the grid shows
-- ============================================================

local function inList(entries: { Entry }, ids: { string }): { Entry }
    local byId: { [string]: Entry } = {}
    for _, entry in entries do
        byId[entry.id] = entry
    end
    local found = {}
    for _, id in ids do
        local entry = byId[id]
        if entry then
            table.insert(found, entry)
        end
    end
    return found
end

local function belongs(entry: Entry, view: View): boolean
    if view.section == "category" then
        return entry.category == view.value
    elseif view.section == "source" then
        return entry.source == view.value
    elseif view.section == "new" then
        return not Memory.hasSeen(entry.id)
    end
    return true
end

local function show(
    entries: { Entry },
    tab: string,
    view: View,
    search: string,
    memory: Memory.Memory
): { Entry }
    local words = wordsOf(search)
    local isSearching = #words > 0
    local pool = if view.section == "recent" then inList(entries, memory.recent)
        elseif view.section == "favorites" then inList(entries, memory.favorites)
        else entries
    local shown = {}
    for _, entry in pool do
        local isHidden = view.section ~= "source" and table.find(memory.hidden, entry.source) ~= nil
        local isOnTab = isSearching or entry.tab == tab
        if isOnTab and not isHidden and belongs(entry, view) and matches(entry, words) then
            table.insert(shown, entry)
        end
    end
    return shown
end

local function namesOf(entries: { Entry }, field: "category" | "source"): { string }
    local names: { string } = {}
    for _, entry in entries do
        local name = if field == "category" then entry.category else entry.source
        if not table.find(names, name) then
            table.insert(names, name)
        end
    end
    table.sort(names)
    return names
end

-- The tabs that have something on them, the game's own first.
local function tabsOf(entries: { Entry }): { string }
    local present: { [string]: boolean } = {}
    for _, entry in entries do
        present[entry.tab] = true
    end
    local tabs = { "Spawn" }
    for _, tab in TAB_ORDER do
        if tab ~= "Spawn" and present[tab] then
            table.insert(tabs, tab)
        end
    end
    local extra = {}
    for tab in present do
        if not table.find(TAB_ORDER, tab) then
            table.insert(extra, tab)
        end
    end
    table.sort(extra)
    for _, tab in extra do
        table.insert(tabs, tab)
    end
    return tabs
end

-- Everything about the entries and what you've saved that changes
-- what the grid shows, as one line of text. The menu only rebuilds
-- the grid when this changes: rebuilding a hundred cards is a
-- visible hitch.
local function stateOf(entries: { Entry }, memory: Memory.Memory): string
    refreshLocks(entries)
    local locked = 0
    for _, entry in entries do
        locked += if entry.isLocked then 1 else 0
    end
    return table.concat({
        tostring(#entries),
        tostring(locked),
        table.concat(memory.favorites, ","),
        table.concat(memory.recent, ","),
        table.concat(memory.hidden, ","),
        tostring(#memory.seen),
    }, "|")
end

-- How many things each side-list row would show on a tab, with
-- no search: what `show` would give for each row's view, all
-- counted in one pass. A hidden source still counts under its own
-- row, so you can see what you'd bring back.
export type Counts = {
    recent: number,
    favorites: number,
    new: number,
    all: number,
    categories: { [string]: number },
    sources: { [string]: number },
}

local function setOf(list: { string }): { [string]: boolean }
    local set = {}
    for _, value in list do
        set[value] = true
    end
    return set
end

local function countAll(entries: { Entry }, tab: string, memory: Memory.Memory): Counts
    local counts: Counts =
        { recent = 0, favorites = 0, new = 0, all = 0, categories = {}, sources = {} }
    local hidden = setOf(memory.hidden)
    local recent = setOf(memory.recent)
    local favorites = setOf(memory.favorites)
    for _, entry in entries do
        if entry.tab ~= tab then
            continue
        end
        counts.sources[entry.source] = (counts.sources[entry.source] or 0) + 1
        if hidden[entry.source] then
            continue
        end
        counts.all += 1
        counts.categories[entry.category] = (counts.categories[entry.category] or 0) + 1
        counts.new += if Memory.hasSeen(entry.id) then 0 else 1
        counts.recent += if recent[entry.id] then 1 else 0
        counts.favorites += if favorites[entry.id] then 1 else 0
    end
    return counts
end

return table.freeze({
    -- Where things the game itself adds come from: no mod.
    GAME_SOURCE = GAME_SOURCE,
    all = all,
    refreshed = refreshed,
    countAll = countAll,
    stateOf = stateOf,
    tabsOf = tabsOf,
    refreshLocks = refreshLocks,
    show = show,
    namesOf = namesOf,
})
