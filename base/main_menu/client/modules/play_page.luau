--!strict

-- ============================================================
-- The main menu: Play
-- ============================================================
-- One page for the game you'll play next, in three columns:
--
--   GAME MODES   | search maps   Sort Best fit   | picture
--   Sandbox  5   | SANDBOX 5                     | SANDBOX · SKATE PARK
--   Traitor  4   | [map] [map] [map] [map]       | who can play, bots,
--                | TRAITOR 4                     | the mode's settings
--                | [map] [map]                   | PLAY
--
-- Pick a mode on the left, then a map in the middle, and press PLAY
-- (or Start). The menu opens on what you played last time, so most
-- nights that's one press. Maps are in sections by the mode they're
-- made for (map_grid.luau); a map the picked mode can't play on is
-- dimmed with the reason, and picking it picks the mode it's made
-- for too, so a mode and a map always fit.
--
-- Sort: Best fit (the picked mode's maps first, your favorites
-- first in each section), Name, or Last played. Typing in the search
-- keeps the maps whose name or maker has the letters. A right-click
-- or Y on a map makes it a favorite.
-- ============================================================

local Choices = require("./choices")
local GamePanel = require("./game_panel")
local Layout = require("./layout")
local Library = require("./library")
local MapGrid = require("./map_grid")
local Picture = require("./picture")
local SideList = require("./side_list")

local SORTS = { "Best fit", "Name", "Last played" }
local OTHER = "Other"

export type PlayPage = {
    show: () -> (),
    focus: () -> (),
    favoritePointed: () -> (),
    focusSearch: () -> (),
    clearSearch: () -> boolean,
    panel: GamePanel.GamePanel,
}

export type Handlers = {
    play: () -> (),
    changed: () -> (),
}

-- ============================================================
-- 1. Which maps show, in which sections
-- ============================================================

local function mentions(map: MapDescriptor, words: string): boolean
    if words == "" then
        return true
    end
    if string.find(string.lower(map.name), words, 1, true) then
        return true
    end
    for _, author in map.authors do
        if string.find(string.lower(author), words, 1, true) then
            return true
        end
    end
    return false
end

local function ordered(maps: { MapDescriptor }, sort: number, library: Library.Library): { MapDescriptor }
    local copy = table.clone(maps)
    table.sort(copy, function(a, b)
        if sort == 3 then
            local first, second = library.lastPlayed("map", a.id) or 0, library.lastPlayed("map", b.id) or 0
            if first ~= second then
                return first > second
            end
        elseif sort == 1 then
            local first, second = library.isFavorite("map", a.id), library.isFavorite("map", b.id)
            if first ~= second then
                return first
            end
        end
        return string.lower(a.name) < string.lower(b.name)
    end)
    return copy
end

local function tileFor(map: MapDescriptor, choice: Choices.Choice, library: Library.Library): MapGrid.TileShown
    local modeId = choice.gameMode
    local fits = modeId == nil or library.fits(modeId, map.id)
    local look: Picture.Look = {
        picture = map.picture,
        sky = map.sky,
        name = map.name,
        isDimmed = not fits,
        note = if fits or not modeId then nil else library.whyNot(modeId, map.id),
    }
    return { map = map, look = look, isFavorite = library.isFavorite("map", map.id), isPicked = map.id == choice.map }
end

-- The modes in the order their sections show: with Best fit, the
-- picked one first.
local function sectionModes(choice: Choices.Choice, library: Library.Library, sort: number): { GameModeDescriptor }
    local modes = table.clone(library.modes)
    if sort == 1 and choice.gameMode then
        table.sort(modes, function(a, b)
            if (a.id == choice.gameMode) ~= (b.id == choice.gameMode) then
                return a.id == choice.gameMode
            end
            return (table.find(library.modes, a) or 0) < (table.find(library.modes, b) or 0)
        end)
    end
    return modes
end

local function groupsFor(choice: Choices.Choice, library: Library.Library, words: string, sort: number): { MapGrid.MapGroup }
    local kept: { MapDescriptor } = {}
    for _, map in library.maps do
        if mentions(map, words) then
            table.insert(kept, map)
        end
    end
    kept = ordered(kept, sort, library)
    -- The maps in each section first, which is quick; then tiles for
    -- only as many as the grid shows, since a tile asks how the map
    -- fits the mode.
    type Section = { name: string, modeId: string?, maps: { MapDescriptor } }
    local sections: { Section } = {}
    local placed: { [string]: boolean } = {}
    for _, mode in sectionModes(choice, library, sort) do
        local maps: { MapDescriptor } = {}
        for _, map in kept do
            if table.find(map.madeFor, mode.id) then
                table.insert(maps, map)
                placed[map.id] = true
            end
        end
        local section: Section = { name = library.modeName(mode), modeId = mode.id, maps = maps }
        table.insert(sections, section)
    end
    local others: { MapDescriptor } = {}
    for _, map in kept do
        if not placed[map.id] then
            table.insert(others, map)
        end
    end
    local other: Section = { name = OTHER, modeId = nil, maps = others }
    table.insert(sections, other)
    local groups: { MapGrid.MapGroup } = {}
    local budget = MapGrid.MOST_TILES
    for _, section in sections do
        if #section.maps > 0 then
            local tiles: { MapGrid.TileShown } = {}
            for place = 1, math.min(#section.maps, budget) do
                table.insert(tiles, tileFor(section.maps[place], choice, library))
            end
            budget -= #tiles
            local group: MapGrid.MapGroup = { name = section.name, modeId = section.modeId, total = #section.maps, tiles = tiles }
            table.insert(groups, group)
        end
    end
    return groups
end

-- How many maps are made for each mode.
local function madeForCounts(library: Library.Library): { [string]: number }
    local counts: { [string]: number } = {}
    for _, map in library.maps do
        for _, modeId in map.madeFor do
            counts[modeId] = (counts[modeId] or 0) + 1
        end
    end
    return counts
end

-- ============================================================
-- 2. The page
-- ============================================================

type Tools = { search: UITextField, sort: UIButton }

local function buildTools(middle: UIPanel): Tools
    local row = UI.panel({ parent = middle, layout = "row", box = "panel", gap = 0, height = Layout.TOOL_ROW })
    local search = UI.textField({
        parent = row,
        placeholder = "search maps",
        width = math.floor(Layout.MIDDLE_WIDTH * 0.4),
        height = Layout.TOOL_ROW,
    })
    local sort = UI.button({
        parent = row,
        text = `Sort: {SORTS[1]}`,
        style = "quiet",
        height = Layout.TOOL_ROW,
        width = UI.measure("Sort: Last played", { textSize = UI.getTheme().sizes.bodyText }) + 2 * Layout.TEXT_EDGE,
    })
    Layout.onRefresh(function()
        search.width = math.floor(Layout.MIDDLE_WIDTH * 0.4)
    end)
    return { search = search, sort = sort }
end

local function build(body: UIPanel, choice: Choices.Choice, library: Library.Library, handlers: Handlers): PlayPage
    local left = SideList.build(body)
    local modes = SideList.group(left, "Game modes")
    local middle = UI.panel({ parent = body, gap = Layout.LINE, width = Layout.MIDDLE_WIDTH })
    local tools = buildTools(middle)
    local scroll = UI.scroll({ parent = middle, width = Layout.MIDDLE_WIDTH, height = Layout.LIST_HEIGHT, gap = 0 })
    local sort = 1
    -- What's typed in the search, from its changed event.
    local searched = ""
    local show: () -> ()
    local grid = MapGrid.build(scroll, {
        pick = function(map, sectionMode)
            local modeId = choice.gameMode
            if not modeId or not library.fits(modeId, map.id) then
                local made = sectionMode or map.madeFor[1]
                if made and library.mode(made) then
                    Choices.pickMode(choice, library, made)
                end
            end
            Choices.pickMap(choice, library, map.id)
            show()
            handlers.changed()
        end,
        point = function() end,
        favorite = function(map)
            library.toggleFavorite("map", map.id)
            show()
        end,
    })
    local panel = GamePanel.build(body, choice, library, handlers.changed)
    panel.play.pressed:connect(handlers.play)
    grid.leadRightTo(panel.first)

    show = function()
        local counts = madeForCounts(library)
        for index, mode in library.modes do
            modes.show(index, {
                text = library.modeName(mode),
                value = tostring(counts[mode.id] or 0),
                isPicked = mode.id == choice.gameMode,
                press = function()
                    Choices.pickMode(choice, library, mode.id)
                    show()
                    handlers.changed()
                end,
            })
        end
        modes.hideFrom(#library.modes + 1)
        grid.show(groupsFor(choice, library, string.lower(searched), sort))
        panel.show()
    end

    tools.search.changed:connect(function(text)
        searched = text
        grid.show(groupsFor(choice, library, string.lower(searched), sort))
    end)
    tools.sort.pressed:connect(function()
        sort = sort % #SORTS + 1
        tools.sort.text = `Sort: {SORTS[sort]}`
        show()
    end)
    Layout.onRefresh(function()
        middle.width = Layout.MIDDLE_WIDTH
        scroll.width = Layout.MIDDLE_WIDTH
        scroll.height = Layout.LIST_HEIGHT
    end)
    show()

    return {
        show = show,
        focus = function()
            if not grid.focusPicked() then
                panel.play:focus()
            end
        end,
        favoritePointed = function()
            local map = grid.pointed()
            if map then
                library.toggleFavorite("map", map.id)
                show()
            end
        end,
        focusSearch = function()
            tools.search:focus()
        end,
        -- Escape clears a search first.
        clearSearch = function()
            if searched == "" then
                return false
            end
            tools.search.text = ""
            searched = ""
            show()
            return true
        end,
        panel = panel,
    }
end

return table.freeze({ build = build })
