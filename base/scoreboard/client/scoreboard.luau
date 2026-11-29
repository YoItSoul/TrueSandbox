--!strict

-- ============================================================
-- The scoreboard: what you see
-- ============================================================
-- Hold Tab (change it in the settings window) to see everyone in the
-- game, in a window in the middle of the screen:
--
--   - the server's title (or the game mode), and under it the game
--     mode, the map, how many players, and what the round is doing
--     (modules/game_line.luau, from Session.current())
--   - the column headings, then everyone in groups with a count each:
--     a game mode's own groups, or teams (modules/player_groups.luau)
--   - one row per player: their name and tags, then each column, with
--     ping as bars and a number (modules/row_painting.luau). Your own
--     row is tinted, with a bar down its edge, a "You" tag, and your
--     name in bold.
--
-- Right-click a name for the menu: mute their chat, copy their name,
-- report them, and whatever other addons add (modules/player_menu.luau).
-- Addons can add a button by the search box too, for a page for
-- everyone, like the admin log (modules/buttons.luau).
--
-- With hundreds playing, the list only makes the rows that fit and
-- changes what they show as it scrolls (modules/player_list.luau).
-- The search box at the top finds someone by the name shown. It
-- never takes the keyboard on its own, so holding Tab never types
-- into it: click it and type, and the scoreboard stays open after
-- you let go of Tab. Then Escape clears the search (a second Escape
-- closes it), and Tab closes it too.
--
-- Game modes and addons pick the columns, groups, tags, and the
-- round's note with messages (modules/requests.luau lists them all).
--
-- It follows the player's settings: streamer mode shows names as
-- "Player 3" (player.shownName), high contrast outlines
-- the text, and with hints off the line about right-clicking goes.
-- It uses the game's theme for every color and size.
-- ============================================================

local Buttons = require("./modules/buttons")
local GameLine = require("./modules/game_line")
local Layout = require("./modules/layout")
local PlayerGroups = require("./modules/player_groups")
local PlayerList = require("./modules/player_list")
local PlayerMenu = require("./modules/player_menu")
local Requests = require("./modules/requests")
local Rows = require("./modules/rows")

local REFRESH_SECONDS = 0.5
local ACTION = "scoreboard"
local SEARCH_WIDTH = 360

local window = UI.panel({ anchor = "center", visible = false })
local title = UI.label({ parent = window, role = "title", text = "Players" })
local top = UI.panel({ parent = window, layout = "row" })
local line = UI.label({ parent = top, role = "small", text = "", grow = true, verticalAlign = "center" })
local search = UI.textField({ parent = top, placeholder = "Search names", width = SEARCH_WIDTH })
local adminLine = UI.label({ parent = window, role = "small", text = "", visible = false })
local headings = UI.panel({ parent = window, layout = "row" })
PlayerList.create(window)
local nobody = UI.label({ parent = window, role = "small", text = "", visible = false })
local footer = UI.label({ parent = window, role = "small", text = "" })
local headingShape = ""
local searchText = ""
-- Typing in the search keeps the scoreboard open after Tab is let go.
local isPinned = false

local scoreboard =
    Input.action(ACTION, { keys = { "Tab" }, label = "Scoreboard", category = "Communication" })

local KNOWN_HELP: { [string]: string } = {
    ["scoreboard:kills"] = "How many players they've taken down",
    ["scoreboard:deaths"] = "How many times they've died",
    ["scoreboard:ping"] = "How long their game takes to hear back from the server, in milliseconds. Lower is better.",
}
local NAME_HELP = "What each player is called here"

local function makeHeadings(board: Rows.Board)
    headings:destroyChildren()
    local geometry = board.geometry
    headings.gap = geometry.gap
    local lead = geometry.listInset + geometry.edge - geometry.gap
    UI.panel({ parent = headings, width = lead })
    UI.label({ parent = headings, role = "caption", text = "Name", width = geometry.nameWidth, tooltip = NAME_HELP })
    for index, column in board.columns do
        UI.label({
            parent = headings,
            role = "caption",
            text = column.label,
            tooltip = column.help or KNOWN_HELP[column.value],
            width = geometry.cells[index].width,
            align = if board.textColumns[index] then "start" else "end",
        })
    end
end

-- Makes the headings again only when the columns or sizes changed.
local function showHeadings(board: Rows.Board)
    local parts: { string } = { tostring(board.geometry.rowWidth) }
    for index, column in board.columns do
        table.insert(parts, `{column.label}{board.geometry.cells[index].width}{board.textColumns[index]}`)
    end
    local shape = table.concat(parts, "\n")
    if shape ~= headingShape then
        headingShape = shape
        makeHeadings(board)
    end
end

local function boardNow(players: { Player }): Rows.Board
    local theme = UI.getTheme()
    local columns = Requests.columns()
    local geometry = Layout.measure(columns, theme)
    return {
        geometry = geometry,
        look = Rows.lookOf(theme, geometry),
        columns = columns,
        textColumns = Rows.textColumnsOf(columns, players),
        muted = PlayerMenu.mutedMatchIds(),
    }
end

-- What the keys do here, for what the player holds, each named by
-- its keyText: where the player put it. On a controller a player's
-- menu is on menu_secondary (Y), and the scoreboard has no button
-- until the player gives it one.
local more = Input.action("menu_secondary")
local pause = Input.action("pause")

local function footerText(): string
    local key = scoreboard.keyText
    local isController = Input.lastDevice() == "controller"
    local moreKey = if isController then more.keyText else nil
    local parts = { if moreKey then `{moreKey} on a player for more` else "Right-click a player for more" }
    if isPinned then
        table.insert(parts, `{pause.keyText or "Escape"} clears the search, then closes`)
    elseif not isController then
        table.insert(parts, "Type in the search to keep it open")
    end
    if key then
        table.insert(parts, if isPinned then `{key} closes` else `Let go of {key} to close`)
    end
    return table.concat(parts, "  ·  ")
end

local function showWindow(board: Rows.Board, playerCount: number)
    local sizes = board.look.sizes
    window.width = board.geometry.windowWidth
    window.gap = sizes.gapMedium
    top.gap = sizes.gapLarge
    title.text = GameLine.title()
    line.text = GameLine.line(playerCount)
    adminLine.text = Buttons.adminLine()
    adminLine.visible = adminLine.text ~= ""
    footer.visible = Accessibility.current().hints
    footer.text = footerText()
end

local function showNobody(groups: { PlayerGroups.Group })
    nobody.visible = #groups == 0 and searchText ~= ""
    nobody.text = if nobody.visible then `Nobody here has "{searchText}" in their name.` else ""
end

local function isViewerDead(): boolean
    return LocalPlayer:isValid() and not LocalPlayer.isAlive
end

local function refresh()
    local players = Players.all()
    local board = boardNow(players)
    showWindow(board, #players)
    showHeadings(board)
    local groups = PlayerGroups.of(players, isViewerDead(), searchText)
    showNobody(groups)
    PlayerList.show(groups, board)
end

local function refreshIfOpen()
    if window.visible then
        refresh()
    end
end

Requests.listen(refreshIfOpen)
PlayerMenu.listen(refreshIfOpen)
Events.InputDeviceChanged:connect(refreshIfOpen)

local function setOpen(isOpen: boolean)
    if isOpen == window.visible then
        return
    end
    isPinned = false
    if isOpen then
        refresh()
    else
        search.text = ""
        searchText = ""
    end
    window.visible = isOpen
    Messages.post("base:hud_covered", { by = "scoreboard", covered = isOpen })
end

Buttons.build(top, function()
    setOpen(false)
end)

-- Tab opens it. Pressed again while it's kept open, Tab closes it.
scoreboard.pressed:connect(function()
    setOpen(not isPinned)
end)
scoreboard.released:connect(function()
    if not isPinned then
        setOpen(false)
    end
end)

search.changed:connect(function(text)
    if not window.visible then
        return
    end
    searchText = text
    isPinned = true
    PlayerList.toTop()
    refresh()
end)

-- Escape, while it's kept open, clears the search, then closes it.
-- That press is ours, so the pause menu is told to stay shut.
Input.action("pause").pressed:connect(function()
    if not window.visible or not isPinned then
        return
    end
    Messages.post("base:escape_taken", { by = "scoreboard" })
    if searchText ~= "" then
        search.text = ""
        searchText = ""
        PlayerList.toTop()
        refresh()
    else
        setOpen(false)
    end
end)

-- Numbers change while it's open; a refresh twice a second keeps up.
Timers.every(REFRESH_SECONDS, refreshIfOpen)
