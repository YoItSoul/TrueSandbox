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
--
-- Game modes and addons pick the columns, groups, tags, and the
-- round's note with messages (modules/requests.luau lists them all).
--
-- It follows the player's settings: streamer mode shows names as
-- "Player 3" (player.shownName), high contrast outlines
-- the text, and with hints off the line about right-clicking goes.
-- It uses the game's theme for every color and size.
-- ============================================================

local GameLine = require("./modules/game_line")
local Layout = require("./modules/layout")
local PlayerGroups = require("./modules/player_groups")
local PlayerList = require("./modules/player_list")
local PlayerMenu = require("./modules/player_menu")
local Requests = require("./modules/requests")
local Rows = require("./modules/rows")

local REFRESH_SECONDS = 0.5
local ACTION = "scoreboard"

local window = UI.panel({ anchor = "center", visible = false })
local title = UI.label({ parent = window, role = "title", text = "Players" })
local line = UI.label({ parent = window, role = "small", text = "" })
local headings = UI.panel({ parent = window, layout = "row" })
PlayerList.create(window)
local footer = UI.label({ parent = window, role = "small", text = "" })
local headingShape = ""

local scoreboard =
    Input.action(ACTION, { keys = { "Tab" }, label = "Scoreboard", category = "Communication" })

local function makeHeadings(board: Rows.Board)
    headings:destroyChildren()
    local geometry = board.geometry
    headings.gap = geometry.gap
    local lead = geometry.listInset + geometry.edge - geometry.gap
    UI.panel({ parent = headings, width = lead })
    UI.label({ parent = headings, role = "caption", text = "Name", width = geometry.nameWidth })
    for index, column in board.columns do
        UI.label({
            parent = headings,
            role = "caption",
            text = column.label,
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

local function showWindow(board: Rows.Board, playerCount: number)
    local sizes = board.look.sizes
    window.width = board.geometry.windowWidth
    window.gap = sizes.gapMedium
    title.text = GameLine.title()
    line.text = GameLine.line(playerCount)
    footer.visible = Accessibility.current().hints
    local key = scoreboard.keyText or "Tab"
    footer.text = `Right-click a player for more  ·  Let go of {key} to close`
end

local function isViewerDead(): boolean
    return LocalPlayer:isValid() and not LocalPlayer.isAlive
end

local function refresh()
    local players = Players.all()
    local board = boardNow(players)
    showWindow(board, #players)
    showHeadings(board)
    PlayerList.show(PlayerGroups.of(players, isViewerDead()), board)
end

local function refreshIfOpen()
    if window.visible then
        refresh()
    end
end

Requests.listen(refreshIfOpen)
PlayerMenu.listen(refreshIfOpen)

scoreboard.pressed:connect(function()
    refresh()
    window.visible = true
    Messages.post("base:hud_covered", { by = "scoreboard", covered = true })
end)
scoreboard.released:connect(function()
    window.visible = false
    Messages.post("base:hud_covered", { by = "scoreboard", covered = false })
end)

-- Numbers change while it's open; a refresh twice a second keeps up.
Timers.every(REFRESH_SECONDS, refreshIfOpen)
