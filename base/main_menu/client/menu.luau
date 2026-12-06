--!strict

-- ============================================================
-- The main menu
-- ============================================================
-- The menu opens on the game you'll play next: the game mode, the
-- map, and who can play, as three big tiles filled in from last
-- time, with Play under them. Most nights that's one press, and
-- having friends over is "Let others join" and Play. A mode that
-- can fill empty places with bots, like Traitor, offers them there
-- too, so trying it alone still starts a round. Changing the
-- mode or the map opens a full-screen picker made for hundreds of
-- them. Or open "Find a server" and join a server on the public
-- list with one press, or "Join a game" and type someone's
-- address. Game modes, maps and servers come from Session, so new
-- ones show up by themselves.
--
-- The parts are in client/modules:
--
--   layout.luau        every size
--   top_bar.luau       the name, the pages, Mods, Settings, your name
--   home_page.luau     Play: your next game, and Play again
--   picker.luau        the full-screen picker for maps and modes
--   browse_page.luau   the public server list, and Quick join
--   join_page.luau     address, password, and Join
--   hint_bar.luau      what each key does on this screen
--   quit_card.luau     "Done for now?" before the game closes
--   backdrop.luau      the picked map, behind everything
--   choices.luau       your next game, kept between launches
--   library.luau       the modes and maps you have, and how they fit
--
-- Mouse, keyboard, and controller all work everywhere, with the
-- same keys on every screen (menu_keys.luau): A or Enter chooses,
-- B or Escape goes back one step (on Play, the top, it offers to
-- quit), LB and RB change the page (or a picker's tab), and Start
-- plays. The menu starts on Play, so Enter right away starts your
-- last game.
-- ============================================================

local Backdrop = require("./modules/backdrop")
local BrowsePage = require("./modules/browse_page")
local Choices = require("./modules/choices")
local HintBar = require("./modules/hint_bar")
local HomePage = require("./modules/home_page")
local JoinPage = require("./modules/join_page")
local Layout = require("./modules/layout")
local Library = require("./modules/library")
local MenuKeys = require("./modules/menu_keys")
local Picker = require("./modules/picker")
local Pickings = require("./modules/pickings")
local QuitCard = require("./modules/quit_card")
local TopBar = require("./modules/top_bar")

local PAGE_NAMES = { "Play", "Find a server", "Join a game" }
local PLAY_PAGE = 1
local BROWSE_PAGE = 2
local JOIN_PAGE = 3

local library = Library.build()
local choice = Choices.load(library)

-- ============================================================
-- 1. The screen
-- ============================================================

local backdrop = Backdrop.build()
local top = TopBar.build(PAGE_NAMES)
local showHints: () -> ()
local quitCard = QuitCard.build(function()
    showHints()
end)
local hints = HintBar.build()
local holder = UI.panel({
    anchor = "top_center",
    offset = { x = 0, y = top.height + Layout.COLUMN_GAP },
    box = "none",
    width = Layout.INSIDE_WIDTH,
})

local function playerName(): string
    return top.playerName.text
end

-- The title other people see on the server list: "Alex's game".
local function gameTitle(name: string): string?
    return if name ~= "" then `{name}'s game` else nil
end

local currentPage = PLAY_PAGE
local pointedGame: RecentGame? = nil
local home: HomePage.Home
local picker: Picker.Picker

local function play()
    local mode, map = choice.gameMode, choice.map
    if not mode or not map then
        return
    end
    local name = playerName()
    local ok, problem = pcall(Session.start, {
        gameMode = mode,
        map = map,
        hosted = choice.hosted,
        listed = choice.hosted and choice.listed,
        password = home.who.password(),
        voiceQuality = choice.voiceQuality,
        rating = if choice.hosted then choice.rating else nil,
        maxPlayers = if choice.hosted then choice.maxPlayers else nil,
        bots = Choices.chosenBots(choice, library),
        settings = Choices.chosenSettings(choice, library),
        title = gameTitle(name),
        name = name,
    })
    home.problem(if ok then nil else tostring(problem))
end

local function showChoice(note: string)
    home.note(note)
    home.problem(nil)
    home.refresh()
    backdrop.show(if choice.map then library.map(choice.map) else nil)
end

local function step(list: { string }, current: string?, by: number): string?
    if #list == 0 then
        return nil
    end
    local index = if current then table.find(list, current) or 1 else 1
    return list[(index - 1 + by) % #list + 1]
end

local function modeIds(): { string }
    local ids = {}
    for _, mode in library.modes do
        table.insert(ids, mode.id)
    end
    return ids
end

local function mapIds(maps: { MapDescriptor }): { string }
    local ids = {}
    for _, map in maps do
        table.insert(ids, map.id)
    end
    return ids
end

local function stepMode(by: number)
    local picked = step(modeIds(), choice.gameMode, by)
    if picked then
        showChoice(Pickings.movedNote(library, choice, Choices.pickMode(choice, library, picked)))
    end
end

local function stepMap(by: number)
    local fitting = if choice.gameMode then library.fittingMaps(choice.gameMode) else {}
    local picked = step(mapIds(fitting), choice.map, by)
    if picked then
        Choices.pickMap(choice, picked)
        showChoice("")
    end
end

-- ============================================================
-- 2. The picker
-- ============================================================

local openedFrom: UICard? = nil

picker = Picker.build(function()
    holder.visible = true
    top.bar.visible = true
    top.nameRow.visible = true
    local tile = openedFrom
    if tile then
        tile:focus()
    end
    showHints()
end)

local function openPicker(request: Picker.Request, from: UICard)
    openedFrom = from
    holder.visible = false
    top.bar.visible = false
    top.nameRow.visible = false
    picker.open(request)
    showHints()
end

local function openModes()
    openPicker(
        Pickings.modes(library, choice, {
            pick = function(picked)
                local moved = Choices.pickMode(choice, library, picked)
                picker.close()
                showChoice(Pickings.movedNote(library, choice, moved))
            end,
            favorite = function(picked)
                library.toggleFavorite("mode", picked)
                picker.refresh()
            end,
        }),
        home.modeTile.card
    )
end

local function openMaps()
    openPicker(
        Pickings.maps(library, choice, {
            pick = function(picked)
                Choices.pickMap(choice, picked)
                picker.close()
                showChoice("")
            end,
            favorite = function(picked)
                library.toggleFavorite("map", picked)
                picker.refresh()
            end,
        }),
        home.mapTile.card
    )
end

-- ============================================================
-- 3. The pages
-- ============================================================

local homeScroll = UI.scroll({
    parent = holder,
    width = Layout.INSIDE_WIDTH,
    height = Layout.SCREEN_HEIGHT - top.height - Layout.HINT_BAR_HEIGHT - 3 * Layout.COLUMN_GAP,
})
home = HomePage.build(homeScroll, choice, library, {
    openModes = openModes,
    openMaps = openMaps,
    stepMode = stepMode,
    stepMap = stepMap,
    hostingChanged = function()
        Choices.save(choice)
    end,
    play = play,
    playAgain = {
        play = function(game)
            Choices.pickGame(choice, library, game)
            showChoice("")
            play()
        end,
        forget = function(game)
            library.forgetGame(game)
            home.playAgain.fill()
            if not home.playAgain.focusFirst() then
                home.play:focus()
            end
        end,
        point = function(game)
            pointedGame = game
            showHints()
        end,
    },
})
local window = UI.panel({
    parent = holder,
    box = "window",
    width = Layout.PAGE_WIDTH,
    visible = false,
})
local joinWindow = UI.panel({
    anchor = "top_center",
    offset = { x = 0, y = top.height + Layout.COLUMN_GAP },
    box = "window",
    visible = false,
})
local browsePage = BrowsePage.build(window, playerName)
local joinPage = JoinPage.build(joinWindow, playerName)

local function openPage(number: number)
    currentPage = number
    for index, button in top.pages do
        button.selected = index == number
    end
    homeScroll.visible = number == PLAY_PAGE
    window.visible = number == BROWSE_PAGE
    joinWindow.visible = number == JOIN_PAGE
    browsePage.page.visible = number == BROWSE_PAGE
    joinPage.page.visible = number == JOIN_PAGE
    if number == BROWSE_PAGE then
        browsePage.open()
    elseif number == JOIN_PAGE then
        joinPage.focus()
    else
        home.play:focus()
    end
    showHints()
end

for index, button in top.pages do
    button.pressed:connect(function()
        openPage(index)
    end)
end

-- ============================================================
-- 4. Keys, and what the hint bar says
-- ============================================================

-- Only on a controller: with a keyboard and mouse, every button is
-- there to click, and the keys go without saying.
showHints = function()
    local said = MenuKeys.keys()
    local shown: { MenuKeys.Hint } = {}
    if Input.lastDevice() ~= "controller" then
        hints.show(shown)
        top.showKeys()
        return
    end
    MenuKeys.add(shown, said.move, "Move")
    if quitCard.isOpen() then
        MenuKeys.add(shown, said.choose, "Choose")
        MenuKeys.add(shown, said.back, "Keep playing")
    elseif picker.isOpen() then
        MenuKeys.add(shown, said.choose, "Pick")
        MenuKeys.add(shown, said.more, "Favorite")
        MenuKeys.add(shown, said.search, "Search")
        MenuKeys.add(shown, said.pages, "Tabs")
        MenuKeys.add(shown, said.back, "Back")
    elseif currentPage == PLAY_PAGE then
        MenuKeys.add(shown, said.choose, "Choose")
        MenuKeys.add(shown, said.play, "Play")
        MenuKeys.add(shown, said.pages, "Pages")
        MenuKeys.add(shown, if pointedGame then said.more else nil, "Forget this game")
        MenuKeys.add(shown, said.back, "Quit...")
    else
        MenuKeys.add(shown, said.choose, "Choose")
        MenuKeys.add(shown, said.back, "Back to Play")
        MenuKeys.add(shown, said.pages, "Pages")
    end
    hints.show(shown)
    top.showKeys()
end

local function stepPage(by: number)
    if quitCard.isOpen() then
        return
    end
    if picker.isOpen() then
        picker.stepTab(by)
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
        if picker.isOpen() then
            picker.close()
        end
        if currentPage == PLAY_PAGE and not quitCard.isOpen() then
            play()
        end
    end,
    search = function()
        if picker.isOpen() then
            picker.focusSearch()
        end
    end,
    pageUp = function()
        picker.pageBy(-1)
    end,
    pageDown = function()
        picker.pageBy(1)
    end,
})

Input.action("menu_secondary").pressed:connect(function()
    if quitCard.isOpen() then
        return
    end
    if picker.isOpen() then
        picker.favoritePointed()
        return
    end
    local game = pointedGame
    if currentPage == PLAY_PAGE and game then
        library.forgetGame(game)
        home.playAgain.fill()
        if not home.playAgain.focusFirst() then
            home.play:focus()
        end
    end
end)

-- B and Escape go back one step. On Play, the top of the menu,
-- there's nowhere further back, so they offer to quit.
Input.action("ui_cancel").pressed:connect(function()
    if quitCard.isOpen() then
        quitCard.close()
        return
    end
    if picker.isOpen() then
        picker.close()
        return
    end
    if currentPage == BROWSE_PAGE and browsePage.back() then
        return
    end
    if currentPage ~= PLAY_PAGE then
        local from = currentPage
        openPage(PLAY_PAGE)
        top.pages[from]:focus()
        return
    end
    quitCard.open(home.play)
end)

top.quit.pressed:connect(function()
    quitCard.open(top.quit)
end)

Events.KeyPressed:connect(function(key)
    if not picker.isOpen() then
        return
    end
    if key == "WheelDown" or key == "WheelUp" then
        picker.scrollBy(if key == "WheelDown" then 1 else -1)
    elseif #key == 1 then
        picker.typed(key)
    end
end)

Events.InputDeviceChanged:connect(showHints)

-- ============================================================
-- 5. The map editor
-- ============================================================
-- It opens on the chosen map, with that map's textures. Maps made
-- in Blender have no .map file, so for those it opens a blank new
-- map, ready for True Sandbox. If it can't open, the reason shows
-- in red under the top bar.

local mapEditor = top.mapEditor
if mapEditor then
    mapEditor.pressed:connect(function()
        local ok, problem = pcall(Session.openMapEditor, choice.map)
        top.problem.text = if ok then "" else tostring(problem)
        top.problem.visible = not ok
    end)
end

showChoice("")
openPage(PLAY_PAGE)
