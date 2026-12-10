--!strict

-- ============================================================
-- The main menu
-- ============================================================
-- One window over the picked map, with two pages:
--
--   Play      the game you'll play next: a mode on the left, a map
--             in the middle, and who can play, bots, the mode's
--             settings and PLAY on the right. It opens on what you
--             played last time, so most nights that's one press.
--   Servers   every server on the public list, your favorites and
--             the ones you've played on first, and an address box
--             for joining someone directly.
--
-- It opens on the page you left it from, so after a game you joined
-- from Servers, you're back on Servers.
--
-- Game modes, maps and servers come from Session, so new ones show
-- up by themselves. The parts are in client/modules:
--
--   layout.luau         every size, worked out for the screen
--   window.luau         the window and its top bar
--   play_page.luau      Play, with map_grid.luau and game_panel.luau
--   servers_page.luau   Servers, with server_table.luau and server_panel.luau
--   side_list.luau      the list on the left of each page
--   quit_card.luau      "Done for now?" before the game closes
--   backdrop.luau       the picked map, behind everything
--   choices.luau        your next game, kept between launches
--   library.luau        the modes and maps you have, and how they fit
--
-- Mouse, keyboard and controller all work everywhere, with the same
-- keys on both pages (menu_keys.luau): A or Enter chooses, B or
-- Escape goes back one step (on Play, the top, it asks if you're
-- done for now), LB and RB change the page, Start plays or joins, X
-- searches, and Y or a right-click makes a favorite.
-- ============================================================

local Backdrop = require("./modules/backdrop")
local Choices = require("./modules/choices")
local Library = require("./modules/library")
local MenuKeys = require("./modules/menu_keys")
local PlayPage = require("./modules/play_page")
local PlayerName = require("./modules/player_name")
local QuitCard = require("./modules/quit_card")
local ServersPage = require("./modules/servers_page")
local Window = require("./modules/window")

local PAGE_NAMES = { "Play", "Servers" }
local PLAY_PAGE = 1
local SERVERS_PAGE = 2
-- The page you left the menu from, to come back to it after the game.
local LEFT_FROM = "leftFromPage"

local library = Library.build()
local choice = Choices.load(library)

local backdrop = Backdrop.build()
local parts = Window.build(PAGE_NAMES)
local quitCard = QuitCard.build(function() end)
local currentPage = PLAY_PAGE

local playPage: PlayPage.PlayPage

local function play()
    local mode, map = choice.gameMode, choice.map
    if not mode or not map then
        return
    end
    Storage.set(LEFT_FROM, PLAY_PAGE)
    local ok, problem = pcall(Session.start, {
        gameMode = mode,
        map = map,
        hosted = choice.hosted,
        listed = choice.hosted and choice.listed,
        password = playPage.panel.password(),
        voiceQuality = choice.voiceQuality,
        rating = if choice.hosted then choice.rating else nil,
        maxPlayers = if choice.hosted then choice.maxPlayers else nil,
        bots = Choices.chosenBots(choice, library),
        settings = Choices.chosenSettings(choice, library),
        title = PlayerName.gameTitle(),
        name = PlayerName.current(),
    })
    playPage.panel.problem(if ok then nil else tostring(problem))
end

playPage = PlayPage.build(parts.bodies[PLAY_PAGE], choice, library, {
    play = play,
    changed = function()
        playPage.panel.problem(nil)
        backdrop.show(if choice.map then library.map(choice.map) else nil)
    end,
})
local serversPage = ServersPage.build(parts.bodies[SERVERS_PAGE], library, function()
    Storage.set(LEFT_FROM, SERVERS_PAGE)
end)

local function openPage(number: number)
    currentPage = number
    parts.tabs.selected = number
    for index, body in parts.bodies do
        body.visible = index == number
    end
    if number == SERVERS_PAGE then
        serversPage.open()
    else
        playPage.focus()
    end
end

parts.tabs.changed:connect(openPage)

local function stepPage(by: number)
    if quitCard.isOpen() then
        return
    end
    openPage((currentPage - 1 + by) % #PAGE_NAMES + 1)
end

MenuKeys.bind({
    previous = function()
        stepPage(-1)
    end,
    following = function()
        stepPage(1)
    end,
    play = function()
        if quitCard.isOpen() then
            return
        end
        if currentPage == PLAY_PAGE then
            play()
        else
            serversPage.join()
        end
    end,
    search = function()
        if currentPage == PLAY_PAGE then
            playPage.focusSearch()
        else
            serversPage.focusSearch()
        end
    end,
})

Input.action("menu_secondary").pressed:connect(function()
    if quitCard.isOpen() then
        return
    end
    if currentPage == PLAY_PAGE then
        playPage.favoritePointed()
    else
        serversPage.favoritePointed()
    end
end)

-- B and Escape go back one step: a search clears, Servers goes back
-- to Play, and on Play, the top of the menu, they ask if you're done.
Input.action("ui_cancel").pressed:connect(function()
    if quitCard.isOpen() then
        quitCard.close()
        return
    end
    if currentPage == SERVERS_PAGE then
        if not serversPage.back() then
            openPage(PLAY_PAGE)
        end
        return
    end
    if not playPage.clearSearch() then
        quitCard.open(playPage.panel.play)
    end
end)

parts.quit.pressed:connect(function()
    quitCard.open(parts.quit)
end)

-- The map editor opens on the picked map, with that map's textures.
-- Maps made in Blender have no .map file, so for those it opens a
-- blank new map. If it can't open, the reason shows in red.
local mapEditor = parts.mapEditor
if mapEditor then
    mapEditor.pressed:connect(function()
        local ok, problem = pcall(Session.openMapEditor, choice.map)
        parts.problem.text = if ok then "" else tostring(problem)
        parts.problem.visible = not ok
    end)
end

backdrop.show(if choice.map then library.map(choice.map) else nil)
openPage(if Storage.get(LEFT_FROM) == SERVERS_PAGE then SERVERS_PAGE else PLAY_PAGE)
