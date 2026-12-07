--!strict

-- ============================================================
-- The scoreboard: what each row says
-- ============================================================
-- Turns a player into what their row shows: the name (shownName, so
-- streamer mode shows "Player 3", and "You" for you instead of a
-- "You" tag), cut short with "…" when it won't fit, its tags, and
-- each column's text. A bot's ping says "Bot" in muted text, since
-- nobody's there to have one (Players.addBot).
--
-- Text widths come from the game (UI.measure) and are kept, so the
-- same name or number is only measured once. Your own name is bold,
-- so it's measured bold.
-- ============================================================

local Layout = require("./layout")
local Requests = require("./requests")
local RowPainting = require("./row_painting")

local AVATAR_SHARE = 0.6
local TAG_TALL = 1.5
-- A tag's room round its words, across both sides, for each pixel of
-- text size: about 10 pixels a side, so the words stay clear of its edge.
local TAG_ROOM = 1.5
local CONTRAST_OUTLINE = 5
local MOST_KEPT_WIDTHS = 1024
local MOST_TAG_WIDTH = 220
local SHORTEST_NAME = 40
local BOT_PING = "Bot"

export type Board = {
    geometry: Layout.Geometry,
    look: RowPainting.Look,
    columns: { Layout.Column },
    textColumns: { boolean },
    muted: { [string]: boolean },
}

local keptWidths: { [string]: number } = {}
local keptCount = 0

type TextLook = { textSize: number, bold: boolean }

local function keptWidthOf(text: string, textLook: TextLook): number
    local key = `{textLook.textSize} {textLook.bold} {text}`
    local kept = keptWidths[key]
    if kept then
        return kept
    end
    if keptCount >= MOST_KEPT_WIDTHS then
        table.clear(keptWidths)
        keptCount = 0
    end
    local width = UI.measure(text, { textSize = textLook.textSize, bold = textLook.bold })
    keptWidths[key] = width
    keptCount += 1
    return width
end

local function widthOf(text: string, size: number): number
    return keptWidthOf(text, { textSize = size, bold = false })
end

-- The text cut short with "…" so it fits the width (UI.fit). Most
-- text fits, and its width is kept, so only text that's too long
-- goes to the game to be cut.
local function fitted(text: string, textLook: TextLook, width: number): string
    if keptWidthOf(text, textLook) <= width then
        return text
    end
    return UI.fit(text, width, { textSize = textLook.textSize, bold = textLook.bold })
end

local function firstLetter(name: string): string
    local second = utf8.offset(name, 2) or #name + 1
    return string.upper(string.sub(name, 1, second - 1))
end

local function textHeight(size: number): number
    local _, height = UI.measure("Hg", { textSize = size })
    return height
end

-- The colors, sizes, and text heights rows are painted with.
local function lookOf(theme: UITheme, geometry: Layout.Geometry): RowPainting.Look
    local sizes = theme.sizes
    return {
        colors = theme.colors,
        sizes = sizes,
        outline = if Accessibility.current().highContrast then CONTRAST_OUTLINE else 0,
        bodyHeight = textHeight(sizes.bodyText),
        smallHeight = textHeight(sizes.smallText),
        tagHeight = math.floor(sizes.smallText * TAG_TALL),
        avatar = math.floor(geometry.rowHeight * AVATAR_SHARE),
        scale = theme.scale,
    }
end

local function colorOf(color: Requests.TagColor, colors: UIThemeColors): Color
    if type(color) ~= "string" then
        return color
    end
    local named: { [string]: Color } = {
        red = colors.red,
        green = colors.green,
        blue = colors.blue,
        yellow = colors.yellow,
        accent = colors.accent,
        muted = colors.muted,
    }
    return named[color] or colors.muted
end

local function tag(text: string, color: Requests.TagColor, look: RowPainting.Look): RowPainting.Tag
    local size = look.sizes.smallText
    local shown = fitted(text, { textSize = size, bold = false }, MOST_TAG_WIDTH * look.scale)
    return { text = shown, color = colorOf(color, look.colors), width = widthOf(shown, size) + math.round(size * TAG_ROOM) }
end

-- A freedom someone is using now, like Noclip, shows as a tag by their
-- name. Your game hears it only for the players the server shows it
-- (server.toml's freedom_marks), so on a server that keeps it quiet
-- there's nothing to show.
local function freedomTags(player: Player, look: RowPainting.Look, tags: { RowPainting.Tag })
    for _, freedom in Freedoms.all() do
        if player:usesFreedom(freedom.name) then
            table.insert(tags, tag(freedom.title, "muted", look))
        end
    end
end

local function tagsFor(player: Player, isYou: boolean, board: Board): { RowPainting.Tag }
    local look = board.look
    local tags: { RowPainting.Tag } = {}
    if isYou and not Accessibility.current().streamerMode then
        table.insert(tags, tag("You", "accent", look))
    end
    if board.muted[player.matchId] then
        table.insert(tags, tag("Muted", "muted", look))
    end
    for _, given in Requests.tagsOf(player.matchId) do
        table.insert(tags, tag(given.text, given.color, look))
    end
    freedomTags(player, look, tags)
    return tags
end

local function cellFor(player: Player, index: number, board: Board): RowPainting.Cell
    local column = board.columns[index]
    local isBotPing = player.isBot and column.value == Layout.PING
    local value = if isBotPing then BOT_PING else player:getValue(column.value)
    local text = if type(value) == "number" or type(value) == "string" then tostring(value) else ""
    local place = board.geometry.cells[index]
    local size = board.look.sizes.bodyText
    text = fitted(text, { textSize = size, bold = false }, place.width)
    local number = if type(value) == "number" then value else nil
    return {
        text = text,
        textWidth = widthOf(text, size),
        isText = board.textColumns[index] == true,
        isQuiet = isBotPing,
        ping = if number and column.value == Layout.PING then number else nil,
        fill = if number and column.max then number / column.max else nil,
    }
end

local function tagsWidth(tags: { RowPainting.Tag }, look: RowPainting.Look): number
    local width = 0
    for _, each in tags do
        width += each.width + look.sizes.gapTiny
    end
    return width
end

-- Everything one player's row shows.
local function rowOf(player: Player, isFaded: boolean, board: Board): RowPainting.Row
    local look = board.look
    local isYou = LocalPlayer:isValid() and player.matchId == LocalPlayer.matchId
    local tags = tagsFor(player, isYou, board)
    local nameRoom = board.geometry.nameWidth - look.avatar - 2 * look.sizes.gapSmall - tagsWidth(tags, look)
    local shownName = player.shownName
    local nameLook = { textSize = look.sizes.bodyText, bold = isYou }
    local name = fitted(shownName, nameLook, math.max(SHORTEST_NAME, nameRoom))
    local cells: { RowPainting.Cell } = {}
    for index in board.columns do
        cells[index] = cellFor(player, index, board)
    end
    return {
        name = name,
        nameWidth = keptWidthOf(name, nameLook),
        initial = firstLetter(shownName),
        isYou = isYou,
        isFaded = isFaded,
        tags = tags,
        cells = cells,
    }
end

-- Which columns hold words rather than numbers, so they line up left.
local function textColumnsOf(columns: { Layout.Column }, players: { Player }): { boolean }
    local isText: { boolean } = table.create(#columns, false)
    for index, column in columns do
        for _, player in players do
            if type(player:getValue(column.value)) == "string" then
                isText[index] = true
                break
            end
        end
    end
    return isText
end

return table.freeze({
    lookOf = lookOf,
    rowOf = rowOf,
    textColumnsOf = textColumnsOf,
})
