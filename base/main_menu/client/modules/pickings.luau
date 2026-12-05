--!strict

-- ============================================================
-- The main menu: what each picker lists
-- ============================================================
-- The map picker always knows the mode, so the maps made for it
-- come first, then the ones that work, and the rest say why they
-- don't fit. Each says how it fits in words and a shape, never
-- color alone, so it reads the same in every colour-blind mode:
--
--   ◆ Made for Prop Hide   the map's made_for names the mode, or
--                          the mode names the map
--   ✓ Works with Prop Hide the map offers what the mode needs
--   ✕ No hiding props      it doesn't, so it can't be picked
--
-- The mode picker works the other way round: every mode can be
-- picked, and one that can't play on your map moves you to a map
-- it plays on, which the menu says.
-- ============================================================

local Choices = require("./choices")
local Library = require("./library")
local MenuKeys = require("./menu_keys")
local Picker = require("./picker")
local Picture = require("./picture")
local Words = require("./words")

export type Handlers = {
    pick: (id: string) -> (),
    favorite: (id: string) -> (),
}

-- `mark` is short, for under a tile; `said` is the whole sentence,
-- for the details beside the grid.
local function favoritesEmpty(): string
    local how = MenuKeys.markOn("one")
    return if how then `No favorites yet. {how} to make it a favorite.` else "No favorites yet."
end

type Fit = { group: number, mark: string, said: string, groupName: string }

-- What search looks through: the name, who made it, and a map's tags
-- or a mode's category, so "night" finds Route 9 Motel.
local function searchTextOf(name: string, authors: { string }, words: { string }): string
    return string.lower(`{name} {table.concat(authors, " ")} {table.concat(words, " ")}`)
end

-- "By Little Lamp · Rated 16+": who made it, and its maker's rating.
local function madeBy(authors: { string }, rating: AgeRating?): string
    local makers = Words.makers(authors)
    if not rating then
        return makers
    end
    return if makers == "" then `Rated {rating}` else `{makers} · Rated {rating}`
end

local function played(lastPlayed: number?): string
    return if lastPlayed then `Played {string.lower(Words.ago(lastPlayed))}` else "Not played yet"
end

-- Where a map came from, when it isn't the game's own.
local SOURCE_NAMES: { [MapSource]: string } = {
    installed = "Installed",
    editor = "You made this",
}

-- "By Little Lamp · You made this": who made a map, and where it's from.
local function mapMakers(map: MapDescriptor): string
    local makers = madeBy(map.authors, map.rating)
    local source = SOURCE_NAMES[map.source]
    if not source then
        return makers
    end
    return if makers == "" then source else `{makers} · {source}`
end

-- The size of game a map suits: "Best with 4 to 12", "Best with up
-- to 32", or nothing when it doesn't say.
local function bestWith(map: MapDescriptor): string
    local players = map.players
    if not players then
        return ""
    elseif players.min == players.max then
        return ` · Best with {players.max}`
    elseif players.min <= 1 then
        return ` · Best with up to {players.max}`
    end
    return ` · Best with {players.min} to {players.max}`
end

local function mapFit(
    library: Library.Library,
    modeId: string,
    map: MapDescriptor,
    modeName: string
): Fit
    local kind = library.fit(modeId, map.id).fit
    if kind == "made_for" then
        return {
            group = 1,
            mark = "◆ Made for it",
            said = `◆ Made for {modeName}`,
            groupName = `Made for {modeName}`,
        }
    elseif kind == "works" then
        return {
            group = 2,
            mark = `✓ Fits {modeName}`,
            said = `✓ Works with {modeName}`,
            groupName = "Also works",
        }
    end
    local why = library.whyNot(modeId, map.id)
    return {
        group = 3,
        mark = `✕ {why}`,
        said = `✕ {modeName} can't play here: {string.lower(why)}`,
        groupName = `Doesn't fit {modeName}`,
    }
end

local function mapEntry(
    library: Library.Library,
    choice: Choices.Choice,
    map: MapDescriptor
): Picker.Entry
    local modeId = choice.gameMode or ""
    local mode = library.mode(modeId)
    local modeName = if mode then library.modeName(mode) else modeId
    local fit = mapFit(library, modeId, map, modeName)
    local canPick = fit.group < 3
    local lastPlayed = library.lastPlayed("map", map.id)
    local look: Picture.Look = {
        picture = map.picture,
        sky = map.sky,
        name = map.name,
        isDimmed = not canPick,
    }
    return {
        id = map.id,
        name = map.name,
        look = look,
        mark = fit.mark,
        group = fit.group,
        groupName = fit.groupName,
        canPick = canPick,
        isFavorite = library.isFavorite("map", map.id),
        isChosen = map.id == choice.map,
        authors = map.authors,
        search = searchTextOf(map.name, map.authors, map.tags),
        lastPlayed = lastPlayed,
        details = {
            id = map.id,
            name = map.name,
            look = { picture = map.picture, sky = map.sky, name = map.name } :: Picture.Look,
            makers = mapMakers(map),
            mark = fit.said,
            about = map.description,
            played = `{played(lastPlayed)}{bestWith(map)}`,
            canPick = canPick,
            pickText = if canPick then `Pick {map.name}` else `Doesn't fit {modeName}`,
        },
    }
end

-- How many maps a tab leaves out because they don't fit, and why.
local function hiddenNote(entries: { Picker.Entry }, modeName: string): string?
    local hidden = 0
    for _, entry in entries do
        hidden += if entry.canPick then 0 else 1
    end
    if hidden == 0 then
        return nil
    end
    local word = if hidden == 1 then "doesn't" else "don't"
    return `{Words.count(hidden, "more map", "more maps")} {word} fit {modeName}: see All maps.`
end

local function maps(
    library: Library.Library,
    choice: Choices.Choice,
    handlers: Handlers
): Picker.Request
    local entries: { Picker.Entry } = {}
    for _, map in library.maps do
        table.insert(entries, mapEntry(library, choice, map))
    end
    local mode = if choice.gameMode then library.mode(choice.gameMode) else nil
    local modeName = if mode then library.modeName(mode) else "this mode"
    return {
        title = `Pick a map for {modeName}`,
        plural = "maps",
        entries = entries,
        chosen = choice.map,
        tabs = {
            {
                name = `Fits {modeName}`,
                includes = function(entry)
                    return entry.canPick
                end,
                note = hiddenNote(entries, modeName),
            },
            {
                name = "Favorites",
                includes = function(entry)
                    return entry.isFavorite
                end,
                empty = favoritesEmpty,
            },
            {
                name = "Played before",
                includes = function(entry)
                    return entry.lastPlayed ~= nil
                end,
                empty = "Nothing played yet. Maps you play show up here.",
            },
            {
                name = "All maps",
                includes = function()
                    return true
                end,
            },
        },
        pick = function(entry)
            handlers.pick(entry.id)
        end,
        favorite = function(entry)
            handlers.favorite(entry.id)
        end,
    }
end

-- ============================================================
-- Game modes
-- ============================================================

local function modeFit(library: Library.Library, mode: GameModeDescriptor, map: MapDescriptor?): Fit
    local fitting = `Plays on {Words.count(#mode.maps, "map", "maps")}`
    if not map then
        return { group = 2, mark = fitting, said = fitting, groupName = "Game modes" }
    end
    local kind = library.fit(mode.id, map.id).fit
    if kind == "made_for" then
        return {
            group = 1,
            mark = "◆ Made for it",
            said = `◆ Made for {map.name}`,
            groupName = `Made for {map.name}`,
        }
    elseif kind == "works" then
        return {
            group = 2,
            mark = "✓ Plays there",
            said = `✓ Plays on {map.name}`,
            groupName = `Plays on {map.name}`,
        }
    end
    local why = string.lower(library.whyNot(mode.id, map.id))
    return {
        group = 3,
        mark = "✕ Not there",
        said = `✕ Can't play on {map.name}: {why}. Picking it moves you to a map it plays on.`,
        groupName = `Doesn't play on {map.name}`,
    }
end

local function modeLook(mode: GameModeDescriptor): Picture.Look
    return { picture = mode.picture, name = mode.name, isMode = true }
end

local function modeEntry(
    library: Library.Library,
    choice: Choices.Choice,
    mode: GameModeDescriptor
): Picker.Entry
    local map = if choice.map then library.map(choice.map) else nil
    local fit = modeFit(library, mode, map)
    local name = library.modeName(mode)
    local lastPlayed = library.lastPlayed("mode", mode.id)
    return {
        id = mode.id,
        name = name,
        look = modeLook(mode),
        mark = fit.mark,
        group = fit.group,
        groupName = fit.groupName,
        canPick = true,
        isFavorite = library.isFavorite("mode", mode.id),
        isChosen = mode.id == choice.gameMode,
        authors = mode.authors,
        search = searchTextOf(name, mode.authors, { mode.category or "" }),
        lastPlayed = lastPlayed,
        details = {
            id = mode.id,
            name = name,
            look = modeLook(mode),
            makers = madeBy(mode.authors, mode.rating),
            mark = fit.said,
            about = mode.description,
            played = `{played(lastPlayed)} · Plays on {Words.count(#mode.maps, "map", "maps")}`,
            canPick = true,
            pickText = `Pick {name}`,
        },
    }
end

local function modes(
    library: Library.Library,
    choice: Choices.Choice,
    handlers: Handlers
): Picker.Request
    local entries: { Picker.Entry } = {}
    for _, mode in library.modes do
        table.insert(entries, modeEntry(library, choice, mode))
    end
    local map = if choice.map then library.map(choice.map) else nil
    local mapName = if map then map.name else "your map"
    return {
        title = "Pick a game mode",
        plural = "game modes",
        entries = entries,
        chosen = choice.gameMode,
        tabs = {
            {
                name = "All modes",
                includes = function()
                    return true
                end,
            },
            {
                name = `Play on {mapName}`,
                includes = function(entry)
                    return entry.group < 3
                end,
            },
            {
                name = "Played before",
                includes = function(entry)
                    return entry.lastPlayed ~= nil
                end,
                empty = "Nothing played yet. Game modes you play show up here.",
            },
            {
                name = "Favorites",
                includes = function(entry)
                    return entry.isFavorite
                end,
                empty = favoritesEmpty,
            },
        },
        pick = function(entry)
            handlers.pick(entry.id)
        end,
        favorite = function(entry)
            handlers.favorite(entry.id)
        end,
    }
end

-- What the menu says when picking a mode moved you to another map:
-- "Training Yard doesn't fit Prop Hide, so the map is now Grandma's House."
local function movedNote(library: Library.Library, choice: Choices.Choice, movedTo: string?): string
    if not movedTo then
        return ""
    end
    local mode = if choice.gameMode then library.mode(choice.gameMode) else nil
    local map = library.map(movedTo)
    if not mode or not map then
        return ""
    end
    return `The map you had doesn't fit {library.modeName(mode)}, so it's now {map.name}.`
end

return table.freeze({ maps = maps, modes = modes, movedNote = movedNote })
