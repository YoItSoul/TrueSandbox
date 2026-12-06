--!strict

-- ============================================================
-- The spawn menu: what it remembers
-- ============================================================
-- Favorites, recently spawned things, sources you've hidden, items
-- you've already seen (so "New" means new to you), and your
-- options. It all lives in one Storage value on your own game, so
-- it's there next time you play.
--
-- A server can list thousands of things, and the menu asks "seen
-- it?" about each of them for every count in the side list. So
-- besides the saved list, seen things are kept as a set: asking
-- is one lookup instead of a walk down a list of thousands.
--
-- The saved list can't grow forever: a mod's Storage holds 1 MB,
-- and ids from server after server would fill it (about 33,000
-- of them would). So it keeps the things you saw last, at most
-- MOST_SEEN of them and SEEN_LETTERS letters of ids in all, since
-- some ids are long. When it's full, the things you saw longest
-- ago are forgotten first, and what's on the list now is kept
-- before anything else, so nothing here turns "New" again. A
-- forgotten thing only counts as new if you meet it again.
-- ============================================================

local STORAGE_KEY = "spawn_menu"
local MOST_RECENT = 24
local MOST_SEEN = 10000
local SEEN_LETTERS = 400000
-- Saves from before the sharp look have an older default, which most
-- players never picked, so they move to "sharp" once.
local LOOK_VERSION = 3
local STYLES: { UIStyle } = { "sharp", "soft", "dark", "light", "glass" }

export type Options = {
    style: UIStyle,
    accent: number,
    scale: number,
    holdToOpen: boolean,
    lookVersion: number,
}

export type Memory = {
    favorites: { string },
    recent: { string },
    hidden: { string },
    seen: { string },
    options: Options,
}

local function defaults(): Memory
    return {
        favorites = {},
        recent = {},
        hidden = {},
        seen = {},
        options = { style = "sharp", accent = 1, scale = 1, holdToOpen = true, lookVersion = LOOK_VERSION },
    }
end

-- Whatever was saved is checked piece by piece, so an old or
-- hand-edited save can't break the menu. Only the pieces below are
-- read: anything else in an old save (like the hotbar the menu
-- used to have) is left behind, and the next save drops it.
local function listOfText(value: any): { string }
    local list = {}
    if type(value) == "table" then
        for _, entry in value do
            if type(entry) == "string" then
                table.insert(list, entry)
            end
        end
    end
    return list
end

local function load(): Memory
    local memory = defaults()
    local saved = Storage.get(STORAGE_KEY, {} :: { [string]: any })
    memory.favorites = listOfText(saved.favorites)
    memory.recent = listOfText(saved.recent)
    memory.hidden = listOfText(saved.hidden)
    memory.seen = listOfText(saved.seen)
    local options = saved.options
    if type(options) == "table" then
        local style = table.find(STYLES, options.style)
        local isOldLook = options.lookVersion ~= LOOK_VERSION
        memory.options.style = if style and not isOldLook then STYLES[style] else "sharp"
        memory.options.accent = if type(options.accent) == "number" then options.accent else 1
        memory.options.scale = if type(options.scale) == "number" then math.clamp(options.scale, 0.8, 1.6) else 1
        memory.options.holdToOpen = options.holdToOpen ~= false
    end
    return memory
end

local memory = load()
local seenSet: { [string]: boolean } = {}
for _, id in memory.seen do
    seenSet[id] = true
end

local function save()
    Storage.set(STORAGE_KEY, memory :: any)
end

-- ============================================================
-- Changing it
-- ============================================================

local function toggle(list: { string }, id: string)
    local at = table.find(list, id)
    if at then
        table.remove(list, at)
    else
        table.insert(list, id)
    end
    save()
end

local function noteSpawned(id: string)
    local at = table.find(memory.recent, id)
    if at then
        table.remove(memory.recent, at)
    end
    table.insert(memory.recent, 1, id)
    while #memory.recent > MOST_RECENT do
        table.remove(memory.recent)
    end
    save()
end

local function fitsInSave(seen: { string }): boolean
    if #seen > MOST_SEEN then
        return false
    end
    local letters = 0
    for _, id in seen do
        letters += #id
    end
    return letters <= SEEN_LETTERS
end

-- The same ids, with the ones on the list now moved to the end,
-- where the newest are.
local function withShownLast(seen: { string }, shown: { string }): { string }
    local isShown: { [string]: boolean } = {}
    for _, id in shown do
        isShown[id] = true
    end
    local ordered: { string } = {}
    for _, id in seen do
        if not isShown[id] then
            table.insert(ordered, id)
        end
    end
    return table.move(shown, 1, #shown, #ordered + 1, ordered)
end

-- As many of the newest ids, from the end, as fit both limits.
local function newestThatFit(seen: { string }): { string }
    local letters = 0
    local first = #seen + 1
    while first > 1 and #seen - first + 1 < MOST_SEEN do
        local length = #seen[first - 1]
        if letters + length > SEEN_LETTERS then
            break
        end
        letters += length
        first -= 1
    end
    local newest: { string } = {}
    return table.move(seen, first, #seen, 1, newest)
end

local function keepNewestSeen(shown: { string })
    memory.seen = newestThatFit(withShownLast(memory.seen, shown))
    table.clear(seenSet)
    for _, id in memory.seen do
        seenSet[id] = true
    end
end

-- `ids` is everything on the list now. Only saves when something
-- was new, so closing the menu again and again doesn't write the
-- same list each time.
local function markSeen(ids: { string })
    local isChanged = false
    for _, id in ids do
        if not seenSet[id] then
            seenSet[id] = true
            table.insert(memory.seen, id)
            isChanged = true
        end
    end
    if not isChanged then
        return
    end
    if not fitsInSave(memory.seen) then
        keepNewestSeen(ids)
    end
    save()
end

local function hasSeen(id: string): boolean
    return seenSet[id] == true
end

return table.freeze({
    current = function(): Memory
        return memory
    end,
    save = save,
    toggleFavorite = function(id: string)
        toggle(memory.favorites, id)
    end,
    toggleHidden = function(source: string)
        toggle(memory.hidden, source)
    end,
    noteSpawned = noteSpawned,
    markSeen = markSeen,
    hasSeen = hasSeen,
})
