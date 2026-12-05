--!strict

-- ============================================================
-- The spawn menu
-- ============================================================
-- Hold Q. Tabs along the top for kinds of things (Spawn, Weapons,
-- Vehicles, NPCs, and any tab a mod adds with an item's `tab`),
-- things to spawn in the middle, and tools always on the right,
-- with the picked tool's settings open right under it. The things
-- players install addons to get are built in:
--
--   * One search for everything, across every tab. Letters only
--     have to appear in order, so typos are forgiven. @mod and
--     #category narrow it.
--   * Recent, Favorites, and New, and browsing by category or by
--     the mod things came from, in sections that fold away. Each
--     row says how many things it holds.
--   * Rest the pointer on a tile, or move onto it with the arrow
--     keys or the d-pad, for a card that says what it is and what
--     you can do. F favorites it, and right-click opens a menu
--     of everything else. On a controller it's A, X, and Y, LB and
--     RB change tabs, and the tips name the controller's buttons.
--   * Z undoes the last thing you spawned or made, and the menu
--     shows what Z will take back next (server/undo.luau).
--   * Any number of things: the grid shows a page of 100 at a
--     time, and a thing the server takes off the list leaves the
--     menu at once, even while it's open. When the server says no
--     to a spawn, a note says why.
--   * Right-click a body in Ragdolls to wear it yourself.
--   * Options: soft, dark, light, or glass; highlight color; text
--     size; hold or tap Q.
--   * With hints off in the game's settings, the menu drops its
--     tips and key help and keeps only what names things.
--
-- It uses the game's shared look ("soft"): one window panel, a
-- round search box, pill tabs, big text (nothing under 22 pixels),
-- and the theme's spacing (modules/layout.luau). It asks the theme
-- for parts of the look with `role`, `box`, and `look` instead of
-- picking its own colors, so it follows whatever look the player
-- picks in Options.
--
-- Everything is built from the public API, and every part is a
-- small file in client/modules. Game modes include this addon
-- (`includes = ["spawn_menu"]`). Don't edit it here (the game
-- replaces it when it updates): the README says what your own mod
-- can add to it, and how a game mode of yours can play another.
-- ============================================================

local Catalog = require("./modules/catalog")
local HoverCard = require("./modules/hover_card")
local KeyHints = require("./modules/key_hints")
local Layout = require("./modules/layout")
local Memory = require("./modules/memory")
local MenuKeys = require("./modules/menu_keys")
local Note = require("./modules/note")
local OptionsPanel = require("./modules/options_panel")
local Pacing = require("./modules/pacing")
local Pager = require("./modules/pager")
local ServerOptions = require("./modules/server_options")
local Sidebar = require("./modules/sidebar")
local TileMenu = require("./modules/tile_menu")
local Tiles = require("./modules/tiles")
local ToolsColumn = require("./modules/tools_column")
local UndoLine = require("./modules/undo_line")
local UndoList = require("./modules/undo_list")
local Window = require("./modules/window")

local NOTHING_FOUND = 'Nothing matches. Letters only need to come in order: "smll crt" finds '
    .. "Small crate."
local REFUSED = "The server didn't allow it."
local SECTION_TITLES =
    { recent = "Recent", favorites = "Favorites", new = "New", all = "Everything" }
-- Seconds between refills while you type in the search box.
local SEARCH_WAIT = 0.1

local SERVER_TAB = "Server"

local entries = Catalog.all()
local catalogTabs = Catalog.tabsOf(entries)
local tabNames = catalogTabs
local mayChangeServer = false
local tab = tabNames[1]
local view: Catalog.View = { section = "all" }
local pointedAt: Catalog.Entry? = nil
local pointedMiddle: number? = nil
local typedThisTime = false
local searchText = ""

-- Whether the player wants tips and key help (the game's settings).
local function hintsOn(): boolean
    return Accessibility.current().hints
end

-- ============================================================
-- 1. The window
-- ============================================================
-- modules/window.luau makes the empty parts; the modules below
-- fill them in.

local parts = Window.build(tabNames)
local window = parts.window
local search = parts.search
local tabs = parts.tabs
local optionsButton = parts.optionsButton
local where = parts.where
local toolsPanel = parts.toolsPanel
local optionsPanel = OptionsPanel.build(parts.right)
local showTabNames: () -> ()
local serverOptions = ServerOptions.build(parts.serverPage, function(may: boolean)
    mayChangeServer = may
    showTabNames()
end)

local function isOpen(): boolean
    return window.visible
end

UndoLine.build(parts.status, isOpen)
local hint = UI.label({
    parent = parts.status,
    text = "",
    rich = true,
    role = "small",
    width = Layout.HINT_WIDTH,
    height = Layout.STATUS_HEIGHT,
    align = "end",
    verticalAlign = "center",
})
Layout.onRefresh(function()
    hint.width = Layout.HINT_WIDTH
    hint.height = Layout.STATUS_HEIGHT
end)
-- The keys line takes the hint's place when there's nothing else to
-- say (modules/key_hints.luau).
local keyHints = KeyHints.build(parts.status)
keyHints.panel.visible = false

-- Words in the hint's place, like what a tool or a tile does. It's
-- rich text, so keys are drawn (<key=spawn_favorite>), and what a
-- mod named goes through UI.escape first.
local function say(text: string)
    hint.text = text
    hint.visible = true
    keyHints.panel.visible = false
end
local hoverCard = HoverCard.build(isOpen)
local note = Note.build()

-- ============================================================
-- 2. Showing things
-- ============================================================

local refreshGrid: () -> ()
local sidebar: Sidebar.Sidebar

local function isFavorite(entry: Catalog.Entry): boolean
    return table.find(Memory.current().favorites, entry.id) ~= nil
end

local function describe(entry: Catalog.Entry?, tileMiddle: number?)
    hoverCard.show(entry, if entry then isFavorite(entry) else false, tileMiddle)
end

-- Clicking a tile asks the server for it. The server checks again
-- and has the last word (the game mode may stop spawns, or the
-- thing may have just left the list), and its answer says why when
-- it says no, so the note shows that (modules/note.luau). Only
-- what really spawned goes into Recent.
local function spawn(entry: Catalog.Entry)
    if entry.isLocked then
        note.say(`{entry.name} is locked in this game.`)
        return
    end
    Spawnlist.request(entry.item, function(answer)
        if answer.allowed then
            Memory.noteSpawned(entry.id)
        else
            note.say(`{entry.name} didn't spawn. {answer.reason or REFUSED}`)
        end
    end)
end

-- Wearing a body: Base decides (base:wear on the client, which its
-- client passes to its server) and answers on "base:wore", so the
-- note says whether you're in it now or why not, the way a refused
-- spawn does. The game mode may keep bodies for itself.
type Wore = { item: string, worn: boolean, reason: string }

local Wore: MessageDescriptor<Wore> =
    Messages.define("base:wore", { item = "string", worn = "boolean", reason = "string" })
local askedToWear: { [string]: string } = {}

local function wear(entry: Catalog.Entry)
    askedToWear[entry.id] = entry.name
    Messages.post("base:wear", { item = entry.id })
end

Messages.listen(Wore, function(answer: Wore)
    local name = askedToWear[answer.item]
    if name == nil then
        return
    end
    askedToWear[answer.item] = nil
    note.say(if answer.worn then `You're wearing {name}.` else answer.reason)
end)

local tileMenu = TileMenu.build({
    spawn = spawn,
    wear = wear,
    changed = function()
        refreshGrid()
    end,
    say = say,
})

local handlers: Tiles.Handlers = {
    pick = spawn,
    point = function(entry, tileMiddle)
        pointedAt = entry
        pointedMiddle = tileMiddle
        describe(entry, tileMiddle)
    end,
    select = tileMenu.open,
}

local tiles = Tiles.build(parts.gridScroll, handlers, isOpen)

-- What the grid lists, all of it, and the page of it on show. The
-- page row goes in the scroll after the tiles, so it's made after
-- them (modules/pager.luau). Turning a page gives the first tile
-- the keyboard, which also scrolls back to the top.
local listed: { Catalog.Entry } = {}
local showPage: (page: Pager.Page) -> ()
local pager = Pager.build(parts.gridScroll, function(page)
    showPage(page)
    tiles.focusFirst()
end)

-- Opening the menu only fills the grid again when what it shows
-- has changed since it was last filled (Catalog.stateOf). The side
-- list's counts don't depend on the search, so it has a state of
-- its own, and typing never touches it. `listVersion` goes up
-- each time the spawn list changes (section 6).
local builtFor = ""
local sideBuiltFor = ""
local listedFor = ""
local listVersion = 0

local function sideState(): string
    local picked = { tostring(listVersion), tab, view.section, view.value or "" }
    return Catalog.stateOf(entries, Memory.current()) .. "|" .. table.concat(picked, "|")
end

local function gridState(side: string): string
    return `{side}|{searchText}|{tostring(hintsOn())}`
end

-- What the side list has picked, in words: a mod's readable name
-- rather than its id.
local function viewTitle(): string
    if view.section == "source" then
        for _, entry in entries do
            if entry.source == view.value then
                return entry.sourceName
            end
        end
    end
    return view.value or SECTION_TITLES[view.section] or ""
end

-- The line above the tiles: what's listed, and how many. With more
-- than one page, which of them are on this one ("101–200 of 2400").
local function whereText(page: Pager.Page): string
    local isSearching = string.find(searchText, "%S") ~= nil
    if isSearching and page.total == 0 then
        return NOTHING_FOUND
    end
    local title = if isSearching then "Searching every tab" else `{tab} · {viewTitle()}`
    if page.count > 1 then
        return `{title} · {page.first}–{page.last} of {page.total}`
    end
    return `{title} · {page.total} shown`
end

showPage = function(page: Pager.Page)
    where.text = whereText(page)
    tiles.show(table.move(listed, page.first, page.last, 1, {}), Memory.current())
end

-- A new tab, search, or side-list pick starts again at page 1. A
-- refill of the same list (a favorite, a lock, a thing the server
-- took away) keeps the page you're on.
refreshGrid = function()
    local side = sideState()
    builtFor = gridState(side)
    local listing = table.concat({ tab, view.section, view.value or "", searchText }, "|")
    listed = Catalog.show(entries, tab, view, searchText, Memory.current())
    showPage(pager.show(#listed, listing ~= listedFor))
    listedFor = listing
    if side ~= sideBuiltFor then
        sideBuiltFor = side
        sidebar.update(entries, tab, view)
    end
end

local function isStale(): boolean
    return gridState(sideState()) ~= builtFor
end

sidebar = Sidebar.build(parts.left, {
    onView = function(newView)
        view = newView
        refreshGrid()
    end,
    onChanged = function()
        refreshGrid()
    end,
}, function(column)
    UndoList.build(column, isOpen)
end)

-- ============================================================
-- 3. Tabs, buttons, and typing
-- ============================================================

local function pickTab(picked: number)
    local name = tabNames[picked]
    local isServer = name == SERVER_TAB
    parts.body.visible = not isServer
    parts.serverPage.visible = isServer
    if isServer then
        return
    end
    tab = name
    view = { section = "all" }
    refreshGrid()
end

tabs.changed:connect(pickTab)

local function leaveServerTab()
    if parts.serverPage.visible then
        local back = table.find(tabNames, tab) or 1
        tabs.selected = back
        pickTab(back)
    end
end

showTabNames = function()
    local selectedName = tabNames[tabs.selected]
    local names = table.clone(catalogTabs)
    if mayChangeServer then
        table.insert(names, SERVER_TAB)
    end
    if table.concat(names, "|") == table.concat(tabNames, "|") then
        return
    end
    tabNames = names
    Window.showTabs(parts, names)
    local at = table.find(names, selectedName)
    if at then
        tabs.selected = at
        return
    end
    local back = table.find(names, tab) or 1
    tabs.selected = back
    pickTab(back)
end

-- Typing fills the grid at once, then at most every SEARCH_WAIT
-- seconds while you keep typing (modules/pacing.luau), so a fast
-- typist doesn't get a refill for every letter.
local refillWhileTyping = Pacing.atMostEvery(SEARCH_WAIT, refreshGrid, isStale)

search.changed:connect(function(text)
    leaveServerTab()
    searchText = text
    typedThisTime = true
    refillWhileTyping()
end)

-- The tip line under the tiles: what a tool does while you point
-- at it, otherwise the keys for tiles, drawn for what the player
-- plays with (modules/menu_keys.luau). Empty with hints off.
local tipText = ""

local function showTip(text: string)
    tipText = text
    if not hintsOn() then
        say("")
    elseif text ~= "" then
        say(text)
    else
        hint.visible = false
        keyHints.show(MenuKeys.hints())
        keyHints.panel.visible = true
    end
end

local tools = ToolsColumn.build(toolsPanel, showTip)

optionsButton.pressed:connect(function()
    leaveServerTab()
    optionsPanel.visible = not optionsPanel.visible
    toolsPanel.visible = not optionsPanel.visible
    optionsButton.text = if optionsPanel.visible then "Tools" else "Options"
end)

-- ============================================================
-- 4. Keys: F favorites the tile you point at; LB and RB change tabs
-- ============================================================
-- modules/menu_keys.luau names the action, so players can change
-- the key in the settings window. It only does anything while the
-- menu is open.

local function isListening(): boolean
    return window.visible and not tools.isWaitingForKey()
end

local function favoritePointedAt()
    if isListening() and pointedAt then
        Memory.toggleFavorite(pointedAt.id)
        describe(pointedAt, pointedMiddle)
        refreshGrid()
    end
end

-- LB and RB go round the tabs, from the last back to the first.
local function stepTab(step: number)
    if not isListening() or #tabNames < 2 then
        return
    end
    local picked = (tabs.selected - 1 + step) % #tabNames + 1
    tabs.selected = picked
    pickTab(picked)
end

MenuKeys.bind({
    favorite = favoritePointedAt,
    previousTab = function()
        stepTab(-1)
    end,
    nextTab = function()
        stepTab(1)
    end,
})

Layout.onRefresh(function()
    refreshGrid()
end)

-- Picking up a controller, or going back to the keyboard and mouse,
-- names the other keys at once.
Events.InputDeviceChanged:connect(function()
    if isOpen() then
        showTip(tipText)
        describe(pointedAt, pointedMiddle)
    end
end)

-- ============================================================
-- 5. Opening and closing
-- ============================================================
-- Hold Q: the menu closes when you let go, unless you clicked
-- into the search box and typed this time. Tap Q (in Options): Q
-- toggles it. The search box doesn't take the keyboard on its
-- own, so the Q you're holding never ends up typed into it; the
-- tabs do, so a controller's d-pad or the arrow keys can move from
-- there into the side list, the tiles, and the tools.
-- "New" stops counting things as new once the menu has shown
-- them to you. While it's open the world behind it is blurred and
-- darkened (Looks.setBackdrop), so the tiles stand out; the blur
-- needs screen effects on in the player's graphics settings.
--
-- Opening and closing post "spawn_menu:opened" and
-- "spawn_menu:closed", so other mods can tell: Sandbox's first-game
-- card, for one, knows you've found the menu.

local checkListIfChanged: () -> ()

local BACKDROP = table.freeze({ blur = 1, shade = 0.3 })

local function opened()
    local isHinting = hintsOn()
    showTip("")
    search.placeholder = Window.SEARCH_HELP
    search.tooltip = if isHinting then Window.SEARCH_TIP else ""
    tools.refresh()
    serverOptions.ask()
    checkListIfChanged()
    if isStale() then
        refreshGrid()
    end
    tabs:focus()
    Looks.setBackdrop(BACKDROP)
end

local function closed()
    Looks.setBackdrop(false)
    hoverCard.hide()
    pointedAt = nil
    local ids = {}
    for _, entry in entries do
        table.insert(ids, entry.id)
    end
    Memory.markSeen(ids)
end

local function setOpen(shouldOpen: boolean)
    if shouldOpen == window.visible then
        return
    end
    window.visible = shouldOpen
    typedThisTime = false
    if shouldOpen then
        opened()
    else
        closed()
    end
    Messages.post(if shouldOpen then "spawn_menu:opened" else "spawn_menu:closed")
end

-- Escape, or B on a controller, steps back one thing at a time:
-- with something typed in the search, it clears the search and the
-- menu stays; with nothing typed, it closes the menu. An Escape
-- press is ours alone: "base:escape_taken" tells Base's pause menu
-- not to open with it. B is the menus' back key, which the
-- window hears as backPressed; Escape is the back key too, but
-- backPressed leaves it to "pause", so one Escape steps back once.
-- While a tool's key setting waits for a key, Escape means "keep
-- the old key" there.
local function canStepBack(): boolean
    return window.visible and not tools.isWaitingForKey()
end

local function stepBack()
    if searchText ~= "" then
        search.text = ""
        searchText = ""
        refreshGrid()
    else
        setOpen(false)
    end
end

local menuAction = Input.action("spawn_menu")
menuAction.pressed:connect(function()
    local isHold = Memory.current().options.holdToOpen
    setOpen(if isHold then true else not window.visible)
end)
menuAction.released:connect(function()
    local options = Memory.current().options
    if options.holdToOpen and not typedThisTime and not tools.isWaitingForKey() then
        setOpen(false)
    end
end)
local pause = Input.action("pause")
pause.pressed:connect(function()
    if canStepBack() then
        Messages.post("base:escape_taken", { by = "spawn_menu" })
        stepBack()
    end
end)
window.backPressed:connect(function()
    if canStepBack() then
        stepBack()
    end
end)

-- ============================================================
-- 6. When the spawn list changes
-- ============================================================
-- The server can take things off the spawn list during a game, or
-- put them back, and every player's game hears of it. Mods that
-- load after this one add their things too. Each time,
-- Events.SpawnlistChanged says the list changed (at most once a
-- frame), so the menu never has to keep asking. While the menu is
-- open it looks again at once (Catalog.refreshed): a thing taken
-- away leaves the open menu right away. While it's shut, it only
-- remembers that something changed, and looks when it next opens
-- or when you spawn (section 7). Looking again only makes new
-- entries for what changed, and the grid keeps your page. A tab
-- can come or go with the things on it.

local isListChanged = false

local function checkList()
    isListChanged = false
    local fresh = Catalog.refreshed(entries)
    if not fresh then
        return
    end
    entries = fresh
    listVersion += 1
    local names = Catalog.tabsOf(entries)
    if table.concat(names, "|") ~= table.concat(catalogTabs, "|") then
        catalogTabs = names
        if not table.find(names, tab) then
            tab = names[1]
            view = { section = "all" }
        end
        showTabNames()
    end
    refreshGrid()
end

checkListIfChanged = function()
    if isListChanged then
        checkList()
    end
end

Events.SpawnlistChanged:connect(function()
    isListChanged = true
    if isOpen() then
        checkList()
    end
end)

-- ============================================================
-- 7. Ready before it's first opened
-- ============================================================
-- What you may spawn depends on who you are, and you only exist
-- once you've spawned, so the hidden menu fills the first time
-- you spawn, a few tiles a frame (modules/tiles.luau). By the
-- first Q there are no tiles left to make, and their pictures are
-- drawn. The saved look goes on first: the tiles take their sizes
-- from it.
--
-- It catches up with the spawn list first (section 6): mods that
-- load after this one add their things after it first looked, and
-- by the time you spawn every mod has loaded.

Events.LocalPlayerSpawned:once(function()
    serverOptions.ask()
    checkListIfChanged()
    if isStale() then
        refreshGrid()
    end
end)
