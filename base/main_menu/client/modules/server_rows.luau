--!strict

-- ============================================================
-- The main menu: a row for each server
-- ============================================================
-- Each row is a quiet card, like the recent servers on Join a
-- game, so the pointer, the arrow keys and a controller's d-pad
-- all move onto it, and A, Enter or a click joins. A right-click,
-- or Y on a controller, stars it or unstars it. From the left: a
-- star for your favorites, the server's name, what it's playing
-- and its tags ("Sandbox · Foundry · build, chill"), or "Not on
-- the list right now" for a favorite that isn't listed and hasn't
-- answered, then painted on a canvas (row_painting.luau):
--
--   a lock         the server needs a password
--   the rating     the age its host gave it, like 16+, if any
--   players        12 / 16
--   ping           bars and the number: 4 bars under 50 ms, 3
--                  under 100, 2 under 150. "…" while the game is
--                  still asking, "No answer" if it didn't answer
--
-- Making widgets is the slow part, so rows are made once and
-- kept: a new list or a new order gives the same rows other
-- servers and paints them again, and fresh pings only repaint.
-- ============================================================

local Layout = require("./layout")
local RowPainting = require("./row_painting")

local sizes = UI.getTheme().sizes
local MIDDLE_DOT = " · "
local TAG_SEPARATOR = ", "
local NOT_LISTED = "Not on the list right now"

export type Actions = {
    join: (server: ListedServer) -> (),
    point: (server: ListedServer) -> (),
    favorite: (server: ListedServer) -> (),
}

export type Rows = {
    show: (servers: { ListedServer }, isAsking: boolean) -> (),
    repaint: (byKey: { [string]: ListedServer }, isAsking: boolean) -> (),
    first: () -> UICard?,
}

type Shown = { server: ListedServer? }

type Row = {
    card: UICard,
    star: UICanvas,
    title: UILabel,
    line: UILabel,
    stats: UICanvas,
    shown: Shown,
}

local function keyOf(server: ListedServer): string
    return `{server.address} {server.port}`
end

-- "Sandbox · Deathmatch · Foundry · build, chill", leaving out
-- what a server didn't say.
-- A row shows a server's first few tags; its details show them all.
local ROW_TAGS = 3

local function lineOf(server: ListedServer): string
    local parts: { string } = {}
    for _, part in { server.gameMode, server.subName, server.map } do
        if part then
            table.insert(parts, part)
        end
    end
    if #server.tags > 0 then
        local shown = table.concat(server.tags, TAG_SEPARATOR, 1, math.min(#server.tags, ROW_TAGS))
        local more = #server.tags - ROW_TAGS
        table.insert(parts, if more > 0 then `{shown} +{more}` else shown)
    end
    if #parts == 0 and not server.isListed then
        return NOT_LISTED
    end
    return table.concat(parts, MIDDLE_DOT)
end

local function build(parent: UIScroll, actions: Actions): Rows
    local rows: { Row } = {}
    local isAskingNow = false

    local function statsCanvas(card: UICard, shown: Shown): UICanvas
        return UI.canvas({
            parent = card,
            width = Layout.SERVER_STATS_WIDTH,
            height = Layout.SERVER_STATS_HEIGHT,
            draw = function(paint: Painter)
                local server = shown.server
                if server then
                    RowPainting.paintStats(paint, server, isAskingNow)
                end
            end,
        })
    end

    local function starCanvas(card: UICard, shown: Shown): UICanvas
        return UI.canvas({
            parent = card,
            width = Layout.SERVER_STAR_WIDTH,
            height = Layout.SERVER_STATS_HEIGHT,
            draw = function(paint: Painter)
                local server = shown.server
                if server and server.isFavorite then
                    RowPainting.paintStar(paint)
                end
            end,
        })
    end

    local function addRow(): Row
        local card = UI.card({
            parent = parent,
            style = "quiet",
            layout = "row",
            gap = Layout.GAP,
            width = Layout.SERVER_ROW_WIDTH,
            height = Layout.SERVER_ROW_HEIGHT,
        })
        local shown: Shown = { server = nil }
        local row: Row = {
            card = card,
            star = starCanvas(card, shown),
            title = UI.label({ parent = card, text = "", width = Layout.SERVER_TITLE_WIDTH }),
            line = UI.label({
                parent = card,
                text = "",
                role = "small",
                width = Layout.SERVER_LINE_WIDTH,
            }),
            stats = statsCanvas(card, shown),
            shown = shown,
        }
        row.title.verticalAlign = "center"
        row.line.verticalAlign = "center"
        card.pressed:connect(function()
            local server = shown.server
            if server then
                actions.join(server)
            end
        end)
        card.secondaryPressed:connect(function()
            local server = shown.server
            if server then
                actions.favorite(server)
            end
        end)
        card.hoverChanged:connect(function(isHovered)
            local server = shown.server
            if isHovered and server then
                actions.point(server)
            end
        end)
        table.insert(rows, row)
        return row
    end

    local function fill(row: Row, server: ListedServer)
        row.shown.server = server
        row.title.text = UI.fit(server.title, Layout.SERVER_TITLE_WIDTH, { textSize = sizes.bodyText })
        row.line.text = UI.fit(lineOf(server), Layout.SERVER_LINE_WIDTH, { textSize = sizes.smallText })
        row.card.tooltip = server.title
        row.card.visible = true
        row.star:redraw()
        row.stats:redraw()
    end

    local function show(servers: { ListedServer }, isAsking: boolean)
        isAskingNow = isAsking
        for index, server in servers do
            fill(rows[index] or addRow(), server)
        end
        for index = #servers + 1, #rows do
            rows[index].shown.server = nil
            rows[index].card.visible = false
        end
    end

    local function repaint(byKey: { [string]: ListedServer }, isAsking: boolean)
        isAskingNow = isAsking
        for _, row in rows do
            local server = row.shown.server
            if server then
                row.shown.server = byKey[keyOf(server)] or server
                row.star:redraw()
                row.stats:redraw()
            end
        end
    end

    local function first(): UICard?
        local row = rows[1]
        return if row and row.shown.server then row.card else nil
    end

    return { show = show, repaint = repaint, first = first }
end

return table.freeze({ build = build, keyOf = keyOf, lineOf = lineOf })
