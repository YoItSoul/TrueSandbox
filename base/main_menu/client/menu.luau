--!strict

-- ============================================================
-- The main menu
-- ============================================================
-- Pick a game mode, pick a map, press Play. Or open "Find a
-- server" and join one of the servers on the public list with one
-- press, or "Join a game" and type someone's address. Game modes,
-- maps and servers come from Session, so new ones show up by
-- themselves.
--
-- The menu is one window in the game's soft look, laid out like
-- the game's Settings window: a darker side column with the pages,
-- and the open page beside it. The parts are in client/modules:
--
--   layout.luau        every size
--   side_column.luau   the name, the pages, Settings, your name
--   play_page.luau     game modes, maps, hosting, and Play
--   browse_page.luau   the public server list, and Quick join
--   join_page.luau     address, password, and Join
--
-- Mouse, keyboard, and controller all work: the arrow keys and
-- d-pad move between things, A or Enter presses, and B or Escape
-- goes back to the Play page (from Find a server, it first closes
-- a password box if one is open). The menu starts on Play, so
-- Enter right away starts Sandbox.
-- ============================================================

local BrowsePage = require("./modules/browse_page")
local JoinPage = require("./modules/join_page")
local Layout = require("./modules/layout")
local PlayPage = require("./modules/play_page")
local SideColumn = require("./modules/side_column")

local PAGE_NAMES = { "Play", "Find a server", "Join a game" }
local PLAY_PAGE = 1
local BROWSE_PAGE = 2
local JOIN_PAGE = 3

-- ============================================================
-- 1. The window
-- ============================================================

UI.image({
    anchor = "center",
    file = "assets/backdrop.png",
    width = 1920,
    height = 1080,
    layer = "under_look",
})

local window = UI.panel({ anchor = "center", layout = "row", gap = Layout.BIG_GAP })
local side = SideColumn.build(window, PAGE_NAMES)
local holder = UI.panel({ parent = window, width = Layout.PAGE_WIDTH })

local function playerName(): string
    return side.playerName.text
end

local playPage = PlayPage.build(holder, playerName)
local browsePage = BrowsePage.build(holder, playerName)
local joinPage = JoinPage.build(holder, playerName)

-- ============================================================
-- 2. Changing pages
-- ============================================================

local function openPage(number: number)
    for index, button in side.pages do
        button.selected = index == number
    end
    playPage.page.visible = number == PLAY_PAGE
    browsePage.page.visible = number == BROWSE_PAGE
    joinPage.page.visible = number == JOIN_PAGE
end

for index, button in side.pages do
    button.pressed:connect(function()
        openPage(index)
        if index == BROWSE_PAGE then
            browsePage.open()
        elseif index == JOIN_PAGE then
            joinPage.focus()
        end
    end)
end

local function goBackFrom(number: number, page: UIPanel)
    if page.visible then
        openPage(PLAY_PAGE)
        side.pages[number]:focus()
    end
end

Input.action("ui_cancel").pressed:connect(function()
    if browsePage.page.visible and browsePage.back() then
        return
    end
    goBackFrom(BROWSE_PAGE, browsePage.page)
    goBackFrom(JOIN_PAGE, joinPage.page)
end)

-- ============================================================
-- 3. The map editor
-- ============================================================
-- It opens on the chosen map, with that map's textures. Maps made
-- in Blender have no .map file, so for those it opens a blank new
-- map, ready for True Sandbox. If it can't open, the reason shows
-- in red under the button.

local mapEditor = side.mapEditor
if mapEditor then
    mapEditor.pressed:connect(function()
        local ok, problem = pcall(Session.openMapEditor, playPage.chosenMap())
        side.problem.text = if ok then "" else tostring(problem)
        side.problem.visible = not ok
    end)
end

playPage.play:focus()
