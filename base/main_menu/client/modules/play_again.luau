--!strict

-- ============================================================
-- The main menu: Play again
-- ============================================================
-- The games played on this computer lately, newest first, from
-- Session.recentGames(): the game keeps them however a game
-- started, from this menu, the console, or a server's rotation.
-- Pressing one starts it again, the way it was played (its mode,
-- map, who could play, and its bots). A right-click, or Y on a controller,
-- forgets it.
--
-- The rows are made once and only change what they show.
-- ============================================================

local Layout = require("./layout")
local Library = require("./library")
local Picture = require("./picture")
local Words = require("./words")

local EMPTY_NOTE = "Games you play show up here, so you can start one again with one press."
local FULL_NOTE = "Press one to start it again, the way you played it."

export type Handlers = {
    play: (game: RecentGame) -> (),
    forget: (game: RecentGame) -> (),
    point: (game: RecentGame?) -> (),
}

export type PlayAgain = {
    panel: UIPanel,
    rows: { UICard },
    fill: () -> (),
    focusFirst: () -> boolean,
}

type Row = {
    card: UICard,
    picture: UICanvas,
    mode: UILabel,
    map: UILabel,
    when: UILabel,
    game: RecentGame?,
}

-- A row is as tall as its picture or its three lines, whichever is
-- taller. A line takes about 1.6 times its text size, with the room a
-- label keeps between lines.
local LINE_SHARE = 1.6

local function rowHeight(): number
    local sizes = UI.getTheme().sizes
    local lines = math.ceil(sizes.bodyText * LINE_SHARE)
        + 2 * math.ceil(sizes.smallText * LINE_SHARE)
    return math.max(Layout.RECENT_PICTURE_HEIGHT, lines) + 2 * Layout.SMALL_GAP
end

-- When and who: "Yesterday · Just you", "Just now · With 7 bots",
-- "Last week · Public". The line has room for little more, so a
-- hosted game's bots aren't named (they left as people joined),
-- but pressing it brings them back too.
local function whoPlayed(game: RecentGame): string
    if game.hosted then
        return if game.listed then "Public" else "Friends"
    end
    local bots = game.bots
    if not bots then
        return "Just you"
    end
    local players = bots.players
    return if players then `With {Words.count(players - 1, "bot", "bots")}` else "With bots"
end

local function whenLine(game: RecentGame): string
    return `{Words.ago(game.playedAt)} · {whoPlayed(game)}`
end

local function newRow(parent: UIParent, textWidth: number, handlers: Handlers): Row
    local card = UI.card({ parent = parent, style = "quiet", layout = "row", gap = Layout.GAP })
    local picture = UI.canvas({
        parent = card,
        width = Layout.RECENT_PICTURE_WIDTH,
        height = Layout.RECENT_PICTURE_HEIGHT,
        draw = function() end,
    })
    local text = UI.panel({ parent = card, width = textWidth })
    local row: Row = {
        card = card,
        picture = picture,
        mode = UI.label({ parent = text, text = "" }),
        map = UI.label({ parent = text, text = "", role = "small" }),
        when = UI.label({
            parent = text,
            text = "",
            role = "small",
            color = UI.getTheme().colors.muted,
        }),
        game = nil,
    }
    card.pressed:connect(function()
        local game = row.game
        if game then
            handlers.play(game)
        end
    end)
    card.secondaryPressed:connect(function()
        local game = row.game
        if game then
            handlers.forget(game)
        end
    end)
    card.hoverChanged:connect(function(isPointing)
        handlers.point(if isPointing then row.game else nil)
    end)
    return row
end

local function showGame(row: Row, game: RecentGame?, library: Library.Library, textWidth: number)
    row.game = game
    row.card.visible = game ~= nil
    if not game then
        return
    end
    local mode = library.mode(game.gameMode)
    local map = library.map(game.map)
    local small = UI.getTheme().sizes.smallText
    row.mode.text = UI.fit(if mode then library.modeName(mode) else game.gameMode, textWidth)
    row.map.text = UI.fit(if map then map.name else game.map, textWidth, { textSize = small })
    row.when.text = UI.fit(whenLine(game), textWidth, { textSize = small })
    row.picture.draw = Picture.drawing({
        picture = if map then map.picture else nil,
        sky = if map then map.sky else nil,
        name = if map then map.name else game.map,
    })
end

local function build(parent: UIParent, library: Library.Library, handlers: Handlers): PlayAgain
    local panel = UI.panel({
        parent = parent,
        box = "card",
        gap = Layout.SMALL_GAP,
        width = Layout.PLAY_AGAIN_WIDTH,
    })
    UI.label({ parent = panel, text = "Play again", role = "heading" })
    local inside = Layout.PLAY_AGAIN_WIDTH - 2 * Layout.CARD_EDGE
    local textWidth = inside - Layout.RECENT_PICTURE_WIDTH - 3 * Layout.GAP
    local note = UI.label({
        parent = panel,
        text = EMPTY_NOTE,
        role = "small",
        color = UI.getTheme().colors.muted,
        width = inside,
    })
    -- Only whole rows: the room under the heading and the note's two
    -- lines.
    local noteHeight = 2 * math.ceil(UI.getTheme().sizes.smallText * LINE_SHARE) + Layout.SMALL_GAP
    local room = Layout.BODY_HEIGHT - Layout.ROW_HEIGHT - noteHeight - 2 * Layout.CARD_EDGE
    local count = math.max(1, math.floor(room / (rowHeight() + Layout.SMALL_GAP)))
    local rows: { Row } = {}
    local cards: { UICard } = {}
    for _ = 1, count do
        local row = newRow(panel, textWidth, handlers)
        table.insert(rows, row)
        table.insert(cards, row.card)
    end

    local function fill()
        local games = library.games()
        for index, row in rows do
            showGame(row, games[index], library, textWidth)
        end
        note.text = if #games == 0 then EMPTY_NOTE else FULL_NOTE
    end
    fill()

    -- After a game is forgotten, the focus goes to the first one left.
    local function focusFirst(): boolean
        local first = rows[1]
        if not first.game then
            return false
        end
        first.card:focus()
        return true
    end

    return { panel = panel, rows = cards, fill = fill, focusFirst = focusFirst }
end

return table.freeze({ build = build })
