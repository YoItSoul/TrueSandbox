--!strict

-- ============================================================
-- The main menu: the server table
-- ============================================================
-- The middle of Servers: column headings, then sections of rows.
--
--   SERVER                       PLAYING              PLAYERS   PING
--   FAVORITES 2
--   Studio Black #1              Sandbox · Training   9/24      53 ▮▮▮▯
--   PLAYED ON 1
--   ALL SERVERS 128
--   🔒 Build & chill             Traitor · Warehouse  2/24      32 ▮▮▮▮
--
-- A row is a card of the "marked" style; the picked one fills with
-- the accent. Ping is a number and bars, 4 under 50 ms down to 1, so
-- it never relies on color alone. Rows and sections are kept and
-- shown again (a "pool"), so pings arriving never make widgets.
-- ============================================================

local Layout = require("./layout")

local LOCK = "🔒 "
local MIDDLE_DOT = " · "
local PLAYERS_WIDTH = 80
local PING_WIDTH = 96
local BARS_WIDTH = 30
local PLAYING_SHARE = 0.36
local MILLISECONDS = 1000
local BAR_SHARES = { 0.3, 0.55, 0.8, 1 }
local BAR_STEPS = { 0.15, 0.1, 0.05 }
local GOOD_PING, FAIR_PING = 0.08, 0.13
local WAITING = "…"
local NOT_LISTED = "Not on the list right now"

-- One row: a listed server, or a server you played on that isn't on
-- the list right now (its title and address only).
export type Entry = {
    key: string,
    server: ListedServer?,
    recent: RecentServer?,
}

export type Section = { name: string, entries: { Entry } }

export type Handlers = {
    pick: (entry: Entry) -> (),
    point: (entry: Entry?) -> (),
    favorite: (entry: Entry) -> (),
}

export type Table = {
    show: (sections: { Section }, picked: string?, isAsking: boolean) -> (),
    first: () -> UICard?,
    focusKey: (key: string) -> boolean,
    cardOf: (key: string) -> UICard?,
    pointed: () -> Entry?,
}

type Row = {
    card: UICard,
    name: UILabel,
    playing: UILabel,
    players: UILabel,
    ping: UILabel,
    bars: UICanvas,
    entry: Entry?,
}

type Block = { holder: UIPanel, title: UILabel, count: UILabel, rows: { Row } }

local function widths(): (number, number)
    local inside = Layout.ROW_WIDTH - 2 * Layout.TEXT_EDGE
    local playing = math.floor(inside * PLAYING_SHARE)
    return inside - playing - PLAYERS_WIDTH - PING_WIDTH, playing
end

local function litBars(ping: number): number
    local lit = 1
    for _, step in BAR_STEPS do
        if ping < step then
            lit += 1
        end
    end
    return lit
end

local function barsDrawing(ping: number?): (Painter, number, number) -> ()
    return function(paint, width, height)
        local colors = UI.getTheme().colors
        local lit = if ping then litBars(ping) else 0
        local color = if not ping
            then colors.lineStrong
            elseif ping < GOOD_PING then colors.green
            elseif ping < FAIR_PING then colors.yellow
            else colors.red
        local barWidth = math.floor(BARS_WIDTH / #BAR_SHARES) - 2
        local left = width - #BAR_SHARES * (barWidth + 2)
        local tall = height * 0.5
        for index, share in BAR_SHARES do
            local barHeight = math.floor(tall * share)
            paint:rect({
                x = left + (index - 1) * (barWidth + 2),
                y = math.floor(height / 2 + tall / 2) - barHeight,
                width = barWidth,
                height = barHeight,
                color = if index <= lit then color else colors.lineStrong,
            })
        end
    end
end

local function playingOf(server: ListedServer): string
    local parts: { string } = {}
    for _, part in { server.gameMode, server.subName, server.map } do
        if part then
            table.insert(parts, part)
        end
    end
    return table.concat(parts, MIDDLE_DOT)
end

local function pingText(server: ListedServer, isAsking: boolean): string
    local ping = server.pingSeconds
    if ping then
        return `{math.max(1, math.floor(ping * MILLISECONDS + 0.5))}`
    end
    return if isAsking then WAITING else "—"
end

local function label(parent: UIParent, width: number, role: UITextRole?, align: UIAlign?): UILabel
    return UI.label({
        parent = parent,
        text = "",
        role = role,
        align = align,
        verticalAlign = "center",
        width = width,
        height = Layout.ROW,
    })
end

-- The headings over the columns, kept in from the edge like the
-- rows. They go over the scroll, so they stay put.
local function buildHeadings(parent: UIParent): { UILabel }
    local nameWidth, playingWidth = widths()
    local row = UI.panel({ parent = parent, layout = "row", gap = 0, height = Layout.ROW })
    UI.panel({ parent = row, box = "none", width = Layout.TEXT_EDGE, height = 1 })
    local name = UI.label({ parent = row, text = "Server", role = "label", verticalAlign = "center", width = nameWidth })
    local playing = UI.label({ parent = row, text = "Playing", role = "label", verticalAlign = "center", width = playingWidth })
    UI.label({ parent = row, text = "Players", role = "label", verticalAlign = "center", width = PLAYERS_WIDTH })
    UI.label({ parent = row, text = "Ping", role = "label", align = "end", verticalAlign = "center", width = PING_WIDTH })
    Layout.onRefresh(function()
        local newName, newPlaying = widths()
        name.width = newName
        playing.width = newPlaying
    end)
    return { name, playing }
end

local function build(parent: UIScroll, handlers: Handlers): Table
    local blocks: { Block } = {}
    local pointedRow: Row? = nil

    local function newRow(block: Block): Row
        local nameWidth, playingWidth = widths()
        local card = UI.card({
            parent = block.holder,
            layout = "row",
            gap = 0,
            style = "marked",
            width = Layout.ROW_WIDTH,
            height = Layout.ROW,
        })
        local row: Row = {
            card = card,
            name = label(card, nameWidth),
            playing = label(card, playingWidth, "small"),
            players = label(card, PLAYERS_WIDTH, "number"),
            ping = label(card, PING_WIDTH - BARS_WIDTH - Layout.SMALL_GAP, "number", "end"),
            bars = UI.canvas({ parent = card, width = BARS_WIDTH + Layout.SMALL_GAP, height = Layout.ROW, draw = function() end }),
            entry = nil,
        }
        card.pressed:connect(function()
            if row.entry then
                handlers.pick(row.entry)
            end
        end)
        card.secondaryPressed:connect(function()
            if row.entry then
                handlers.favorite(row.entry)
            end
        end)
        card.hoverChanged:connect(function(isPointing)
            if isPointing and row.entry then
                pointedRow = row
                handlers.point(row.entry)
            elseif pointedRow == row then
                pointedRow = nil
            end
        end)
        table.insert(block.rows, row)
        return row
    end

    local function fill(row: Row, entry: Entry, isPicked: boolean, isAsking: boolean)
        local nameWidth, playingWidth = widths()
        local sizes = UI.getTheme().sizes
        row.entry = entry
        local server = entry.server
        local recent = entry.recent
        local title = if server then server.title elseif recent then recent.title else ""
        local lock = if server and server.hasPassword then LOCK else ""
        row.name.text = UI.fit(lock .. title, nameWidth - Layout.SMALL_GAP, { textSize = sizes.bodyText })
        local playing = if server then playingOf(server) else ""
        if server and playing == "" and not server.isListed then
            playing = NOT_LISTED
        end
        row.playing.text = UI.fit(playing, playingWidth - Layout.SMALL_GAP, { textSize = sizes.smallText })
        row.players.text = if server then `{server.players}/{server.maxPlayers}` else ""
        row.ping.text = if server then pingText(server, isAsking) else ""
        row.bars.visible = server ~= nil
        row.bars.draw = barsDrawing(if server then server.pingSeconds else nil)
        row.card.box = if isPicked then "accent" else "none"
        row.card.selected = isPicked
        row.card.visible = true
    end

    local function newBlock(): Block
        local holder = UI.panel({ parent = parent, gap = 0 })
        local heading = UI.panel({
            parent = holder,
            layout = "row",
            box = "panel",
            gap = Layout.SMALL_GAP,
            width = Layout.ROW_WIDTH,
            height = Layout.SECTION_HEADING,
        })
        UI.panel({ parent = heading, box = "none", width = Layout.TEXT_EDGE - Layout.SMALL_GAP, height = 1 })
        local block: Block = {
            holder = holder,
            title = UI.label({ parent = heading, text = "", role = "label", verticalAlign = "center" }),
            count = UI.label({ parent = heading, text = "", role = "number", verticalAlign = "center" }),
            rows = {},
        }
        table.insert(blocks, block)
        return block
    end

    local function show(sections: { Section }, picked: string?, isAsking: boolean)
        for index, section in sections do
            local block = blocks[index] or newBlock()
            block.holder.visible = true
            block.title.text = section.name
            block.count.text = tostring(#section.entries)
            for place, entry in section.entries do
                fill(block.rows[place] or newRow(block), entry, entry.key == picked, isAsking)
            end
            for place = #section.entries + 1, #block.rows do
                block.rows[place].card.visible = false
                block.rows[place].entry = nil
            end
        end
        for index = #sections + 1, #blocks do
            blocks[index].holder.visible = false
        end
    end

    local function shownRows(): { Row }
        local list: { Row } = {}
        for _, block in blocks do
            for _, row in block.rows do
                if block.holder.visible and row.entry and row.card.visible then
                    table.insert(list, row)
                end
            end
        end
        return list
    end

    local function each(visit: (Row) -> boolean): boolean
        for _, row in shownRows() do
            if visit(row) then
                return true
            end
        end
        return false
    end

    Layout.onRefresh(function()
        local nameWidth, playingWidth = widths()
        for _, block in blocks do
            for _, row in block.rows do
                row.card.width = Layout.ROW_WIDTH
                row.name.width = nameWidth
                row.playing.width = playingWidth
            end
        end
    end)

    return {
        show = show,
        first = function()
            local found: UICard? = nil
            each(function(row)
                found = row.card
                return true
            end)
            return found
        end,
        focusKey = function(key)
            return each(function(row)
                if row.entry and row.entry.key == key then
                    row.card:focus()
                    return true
                end
                return false
            end)
        end,
        cardOf = function(key)
            local found: UICard? = nil
            each(function(row)
                if row.entry and row.entry.key == key then
                    found = row.card
                    return true
                end
                return false
            end)
            return found
        end,
        pointed = function()
            local row = pointedRow
            return if row then row.entry else nil
        end,
    }
end

return table.freeze({ build = build, buildHeadings = buildHeadings })
