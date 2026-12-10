--!strict

-- ============================================================
-- The spawn menu
-- ============================================================
-- Hold Q. Dense, everything at once: a search and kind tabs along
-- the top (Props, Weapons, Vehicles, NPCs, any tab a mod adds with
-- an item's `tab`, then Saves and Server for the host, and Options), a flat
-- index on the left, one continuous grid of pictures in the middle,
-- and the tools always on the right with the picked tool's settings
-- beside them and History under them. The things players install
-- addons to get are built in:
--
--   * One search for everything, across every tab and the tools.
--     Letters only have to appear in order, so typos are forgiven.
--     @mod and #category narrow it. "/" puts the keyboard in it.
--   * Favorites and Recent, and browsing by category or by the mod
--     things came from. Each index row says how many it holds.
--   * The grid comes in sections, by category (or by mod, when a
--     category is picked), each headed with its name and count. A
--     tile is only its picture; the name shows under the tile you
--     point at. F favorites it, right-click opens a menu of
--     everything else. On a controller: A spawns, Y opens the menu,
--     B steps back, LB and RB change tabs, and the d-pad goes
--     everywhere.
--   * Z undoes the last thing you spawned or made, and History
--     lists your newest steps: click one to go back to before it.
--   * Any number of things: the grid shows a page of 100 at a
--     time, and a thing the server takes off the list leaves the
--     menu at once, even while it's open. When the server says no
--     to a spawn, a note says why.
--   * Right-click a body in Ragdolls to wear it yourself.
--   * Saves keeps the whole map as it is, for the host to come back
--     to later (modules/saves_page.luau).
--
-- It asks the theme for its look with `role` and `box` instead of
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
local Grid = require("./modules/grid")
local Index = require("./modules/index")
local Layout = require("./modules/layout")
local Memory = require("./modules/memory")
local MenuKeys = require("./modules/menu_keys")
local Note = require("./modules/note")
local OptionsPanel = require("./modules/options_panel")
local Pacing = require("./modules/pacing")
local Pager = require("./modules/pager")
local PicturesAhead = require("./modules/pictures_ahead")
local ServerOptions = require("./modules/server_options")
local TileMenu = require("./modules/tile_menu")
local SavesPage = require("./modules/saves_page")
local ToolsColumn = require("./modules/tools_column")
local UndoList = require("./modules/undo_list")
local Window = require("./modules/window")

local REFUSED = "The server didn't allow it."
-- Seconds between refills while you type in the search box.
local SEARCH_WAIT = 0.1

local SAVES_TAB = "Saves"
local SERVER_TAB = "Server"
local OPTIONS_TAB = "Options"
-- The tab most things go on is "Spawn" to mods (an item's `tab`);
-- the menu calls it Props.
local SHOWN_NAMES: { [string]: string } = { Spawn = "Props" }

local entries = Catalog.all()
local catalogTabs = Catalog.tabsOf(entries)
local tabNames: { string } = {}
local mayChangeServer = false
local tab = catalogTabs[1]
local view: Catalog.View = { section = "all" }
local pointedAt: Catalog.Entry? = nil
local typedThisTime = false
local searchText = ""

-- The tabs as the player sees them: the kinds of things, then Saves
-- and Server for those who may change the server, then Options.
local function shownTabs(): { string }
    local names = {}
    for _, name in catalogTabs do
        table.insert(names, SHOWN_NAMES[name] or name)
    end
    if mayChangeServer then
        table.insert(names, SAVES_TAB)
        table.insert(names, SERVER_TAB)
    end
    table.insert(names, OPTIONS_TAB)
    return names
end

tabNames = shownTabs()

-- ============================================================
-- 1. The window
-- ============================================================
-- modules/window.luau makes the empty parts; the modules below
-- fill them in.

local parts = Window.build(tabNames)
local window = parts.window
local picturesAhead = PicturesAhead.build(window)
local search = parts.search
local tabs = parts.tabs
-- The menu opens on a tab of things; pickTab keeps this right after.
tabs:setFocusNext("down", parts.grid)
local optionsPanel = OptionsPanel.build(parts.page)
local showTabNames: () -> ()
local serverOptions = ServerOptions.build(parts.page, function(may: boolean)
    mayChangeServer = may
    showTabNames()
end)

local function isOpen(): boolean
    return window.visible
end

-- The tool gun draws each tool's card in the tools column's settings
-- area itself, since a mod can't put widgets in another mod's window:
-- we tell it where the area is on the screen, and whether it shows
-- ("spawn_menu:tool_area"; the tools mod's client/modules/
-- hosted_settings.luau). It shows while the menu is open on a tab of
-- things.
local function postToolArea()
    Messages.post("spawn_menu:tool_area", {
        shown = window.visible and parts.body.visible,
        x = Layout.GRID_LEFT + Layout.GRID_WIDTH + Layout.LINE + Layout.TOOL_LIST_WIDTH + Layout.LINE,
        y = Layout.GRID_TOP,
        width = Layout.SETTINGS_WIDTH,
        height = Layout.TOOLS_HEIGHT,
    })
end

local followUndoList = UndoList.build(parts.history, isOpen)
local note = Note.build()
local savesPage = SavesPage.build(parts.page, note.say)

-- ============================================================
-- 2. Showing things
-- ============================================================

local refreshGrid: () -> ()
local index: Index.Index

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
    say = note.say,
})

local grid = Grid.build(parts.grid, {
    pick = spawn,
    point = function(entry)
        pointedAt = entry
    end,
    select = tileMenu.open,
}, isOpen)

-- What the grid lists, all of it, sorted into its sections, and the
-- page of it on show. The page buttons go in the scroll after the
-- sections (modules/pager.luau). Turning a page gives the first
-- tile the keyboard, which also scrolls back to the top.
local listed: { Catalog.Entry } = {}
local sectionOf: (Catalog.Entry) -> string = function(entry)
    return entry.category
end
local showPage: (page: Pager.Page) -> ()
local pager = Pager.build(parts.grid, function(page)
    showPage(page)
    grid.focusFirst()
end)

-- Opening the menu only fills the grid again when what it shows
-- has changed since it was last filled (Catalog.stateOf). The
-- index's counts don't depend on the search, so it has a state of
-- its own, and typing never touches it. `listVersion` goes up each
-- time the spawn list changes (section 6).
local builtFor = ""
local sideBuiltFor = ""
local listedFor = ""
local listVersion = 0

local function sideState(): string
    local picked = { tostring(listVersion), tab, view.section, view.value or "" }
    return Catalog.stateOf(entries, Memory.current()) .. "|" .. table.concat(picked, "|")
end

local function gridState(side: string): string
    return `{side}|{searchText}`
end

-- Sections by category; by mod when a category is picked, since
-- they'd all be one category then.
local function sectionsBy(): (Catalog.Entry) -> string
    if view.section == "category" then
        return function(entry)
            return entry.sourceName
        end
    end
    return function(entry)
        return entry.category
    end
end

-- The list in section order (sections by name, things by name in
-- each), so a page holds whole runs of sections, and how many each
-- section holds in the whole list.
local function sorted(found: { Catalog.Entry }): ({ Catalog.Entry }, { [string]: number })
    local totals: { [string]: number } = {}
    for _, entry in found do
        local name = sectionOf(entry)
        totals[name] = (totals[name] or 0) + 1
    end
    table.sort(found, function(first, second)
        local a, b = sectionOf(first), sectionOf(second)
        if a ~= b then
            return a < b
        end
        return first.name < second.name
    end)
    return found, totals
end

local sectionTotals: { [string]: number } = {}

showPage = function(page: Pager.Page)
    local groups: { Grid.Group } = {}
    for at = page.first, page.last do
        local entry = listed[at]
        local name = sectionOf(entry)
        local last = groups[#groups]
        if not last or last.name ~= name then
            last = { name = name, total = sectionTotals[name] or 0, entries = {} }
            table.insert(groups, last)
        end
        table.insert(last.entries, entry)
    end
    grid.show(groups)
end

-- A new tab, search, or index pick starts again at page 1. A refill
-- of the same list (a favorite, a lock, a thing the server took
-- away) keeps the page you're on.
refreshGrid = function()
    local side = sideState()
    builtFor = gridState(side)
    local listing = table.concat({ tab, view.section, view.value or "", searchText }, "|")
    sectionOf = sectionsBy()
    listed, sectionTotals = sorted(Catalog.show(entries, tab, view, searchText, Memory.current()))
    showPage(pager.show(#listed, listing ~= listedFor))
    listedFor = listing
    if side ~= sideBuiltFor then
        sideBuiltFor = side
        index.update(entries, tab, view)
    end
end

local function isStale(): boolean
    return gridState(sideState()) ~= builtFor
end

index = Index.build(parts.index, {
    onView = function(newView)
        view = newView
        refreshGrid()
    end,
    onChanged = function()
        refreshGrid()
    end,
})

-- ============================================================
-- 3. Tabs and typing
-- ============================================================
-- Saves, Server, and Options are pages in the body's place; every
-- other tab is a kind of thing. On Saves the search finds saves.

local function isOnSaves(): boolean
    return tabNames[tabs.selected] == SAVES_TAB
end

local function pickTab(picked: number)
    local name = tabNames[picked]
    local isSaves = name == SAVES_TAB
    local isServer = name == SERVER_TAB
    local isOptions = name == OPTIONS_TAB
    local isPage = isSaves or isServer or isOptions
    parts.body.visible = not isPage
    parts.page.visible = isPage
    optionsPanel.visible = isOptions
    savesPage.panel.visible = isSaves
    parts.toolsTitle.text = if isPage then "" else "Tools"
    postToolArea()
    serverOptions.setShown(isServer)
    -- Down from the tabs goes to the grid's first tile, not to the one
    -- nearest the tabs' middle. A page finds its own way down.
    tabs:setFocusNext("down", if isPage then nil else parts.grid)
    if isSaves then
        savesPage.search(searchText)
        savesPage.show()
    end
    if isPage then
        return
    end
    tab = catalogTabs[picked]
    view = { section = "all" }
    refreshGrid()
end

tabs.changed:connect(pickTab)

local function leavePage()
    if parts.page.visible then
        local back = table.find(catalogTabs, tab) or 1
        tabs.selected = back
        pickTab(back)
    end
end

showTabNames = function()
    local selectedName = tabNames[tabs.selected]
    local names = shownTabs()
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
    local back = table.find(catalogTabs, tab) or 1
    tabs.selected = back
    pickTab(back)
end

local tools = ToolsColumn.build(parts.tools)

-- Typing fills the grid at once, then at most every SEARCH_WAIT
-- seconds while you keep typing (modules/pacing.luau), so a fast
-- typist doesn't get a refill for every letter. The tools follow
-- the same search.
local refillWhileTyping = Pacing.atMostEvery(SEARCH_WAIT, refreshGrid, isStale)

search.changed:connect(function(text)
    if isOnSaves() then
        searchText = text
        typedThisTime = true
        savesPage.search(text)
        return
    end
    leavePage()
    searchText = text
    typedThisTime = true
    refillWhileTyping()
    tools.search(text)
end)

-- ============================================================
-- 4. Keys: F favorites the tile you point at; LB and RB change
-- tabs; "/" goes to the search
-- ============================================================
-- modules/menu_keys.luau names the actions, so players can change
-- the keys in the settings window. They only do anything while the
-- menu is open.

local function isListening(): boolean
    return window.visible and not tools.isWaitingForKey()
end

local function favoritePointedAt()
    if isListening() and pointedAt then
        Memory.toggleFavorite(pointedAt.id)
        refreshGrid()
    end
end

-- LB and RB go round the tabs, from the last back to the first. The
-- tabs take the focus, as when the menu opens, since the tile that
-- had it is gone with the old tab; the d-pad goes on from there.
local function stepTab(step: number)
    if not isListening() or #tabNames < 2 then
        return
    end
    local picked = (tabs.selected - 1 + step) % #tabNames + 1
    tabs.selected = picked
    pickTab(picked)
    tabs:focus()
end

MenuKeys.bind({
    favorite = favoritePointedAt,
    previousTab = function()
        stepTab(-1)
    end,
    nextTab = function()
        stepTab(1)
    end,
    search = function()
        if isListening() then
            search:focus()
            typedThisTime = true
        end
    end,
})

Layout.onRefresh(function()
    refreshGrid()
    postToolArea()
end)

-- ============================================================
-- 5. Opening and closing
-- ============================================================
-- Hold Q: the menu closes when you let go, unless you clicked
-- into the search box and typed this time. Tap Q (in Options): Q
-- toggles it. The search box doesn't take the keyboard on its
-- own, so the Q you're holding never ends up typed into it; the
-- tabs do, so a controller's d-pad or the arrow keys can move from
-- there into the index, the grid, and the tools.
-- While it's open the world behind it is blurred and darkened
-- (Looks.setBackdrop), so the pictures stand out; the blur needs
-- screen effects on in the player's graphics settings.
--
-- Opening and closing post "spawn_menu:opened" and
-- "spawn_menu:closed", so other mods can tell.

local checkListIfChanged: () -> ()

local BACKDROP = table.freeze({ blur = 1, shade = 0.3 })

local function opened()
    search.placeholder = Window.SEARCH_HELP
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
    followUndoList(shouldOpen)
    typedThisTime = false
    if shouldOpen then
        opened()
    else
        closed()
    end
    postToolArea()
    Messages.post(if shouldOpen then "spawn_menu:opened" else "spawn_menu:closed")
    Messages.post("base:hud_covered", { by = "spawn_menu", covered = shouldOpen })
end

-- Escape, or B on a controller, steps back one thing at a time:
-- from the Server or Options page back to the things; with
-- something typed in the search, it clears the search and the menu
-- stays; otherwise it closes the menu. An Escape press is ours
-- alone: "base:escape_taken" tells Base's pause menu not to open
-- with it. B is the menus' back key, which the window hears as
-- backPressed; Escape is the back key too, but backPressed leaves
-- it to "pause", so one Escape steps back once. While a tool's key
-- setting waits for a key, Escape means "keep the old key" there.
local function canStepBack(): boolean
    return window.visible and not tools.isWaitingForKey()
end

local function stepBack()
    if isOnSaves() and searchText ~= "" then
        search.text = ""
        searchText = ""
        savesPage.search("")
    elseif parts.page.visible then
        leavePage()
    elseif searchText ~= "" then
        search.text = ""
        searchText = ""
        tools.search("")
        refreshGrid()
    else
        setOpen(false)
    end
end

-- On a controller the menu's button always toggles: Back sits under
-- the same thumb as the d-pad, so nobody can hold one and steer with
-- the other.
local function isHeldOpen(): boolean
    return Memory.current().options.holdToOpen and Input.lastDevice() ~= "controller"
end

local menuAction = Input.action("spawn_menu")
menuAction.pressed:connect(function()
    setOpen(if isHeldOpen() then true else not window.visible)
end)
menuAction.released:connect(function()
    if isHeldOpen() and not typedThisTime and not tools.isWaitingForKey() then
        setOpen(false)
    end
end)
-- The tool gun's E (RB) opens the menu at the tools column, on a tab of
-- things, with the picked tool focused: tools have one home.
Messages.listen("spawn_menu:show_tools", function()
    setOpen(true)
    leavePage()
    tools.focusPicked()
end)

-- E again shuts it, if E opened it (the tools mod tells us): unless a
-- tool's key setting is waiting for a key.
Messages.listen("spawn_menu:close_tools", function()
    if canStepBack() then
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
    picturesAhead.walk(entries, catalogTabs)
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
-- you spawn, a few tiles a frame (modules/grid.luau). By the
-- first Q there are no tiles left to make, and their pictures are
-- drawn. The saved look goes on first: the tiles take their sizes
-- from it. Then every other tab's pictures are drawn too, one
-- after another (modules/pictures_ahead.luau), and again for
-- what's new whenever the list changes.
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
    picturesAhead.walk(entries, catalogTabs)
end)
