--!strict

-- ============================================================
-- Traitor: the next-map vote on screen
-- ============================================================
-- When a map's last round is over and its story told, this card takes
-- the middle of the screen for 15 seconds:
--
--   Where to next?                                   0:12
--   [picture] [picture] [picture] [picture]
--   1 Route 9 Motel   2 Warehouse   3 ...   4 ...
--   6–16 players      ...
--   ▬▬▬▬▬▬ 4          ▬▬▬ 2         ...
--   7 of 9 voted                      Round 6 of 6 on Foundry
--
-- Press 1 to 4, or click a map, to vote; again to change it. The
-- votes show as they come in, the leading map's bar in the accent
-- color, and the map you voted for is outlined. When the vote is over,
-- the winner stays outlined for a moment before everyone moves on.
--
-- The card is made, hidden, as soon as the server says which maps the
-- vote will offer (when the map's last round starts), so the pictures
-- are loaded before it shows. The server counts the votes; this game
-- only sends the one you pick (shared/map_vote.luau).
-- ============================================================

local MapVote = require("../shared/map_vote")

local NUMBER_KEYS: { KeyName } = table.freeze({ "1", "2", "3", "4" } :: { KeyName })
-- At the theme's scale 1: a map's tile is this wide, and its picture
-- 16 by 9.
local TILE_WIDTH = 200
local BAR_HEIGHT = 6

type Tile = {
    card: UICard,
    bar: UICanvas,
    count: UILabel,
}

type Shown = {
    root: UIPanel,
    timer: UILabel,
    tiles: { Tile },
    voted: UILabel,
    where: UILabel,
}

local shown: Shown? = nil
local counts: { number } = {}
local mine = 0
local winner = 0
local endsAt = 0
local isOpen = false

local function destroy()
    if shown then
        shown.root:destroy()
        shown = nil
    end
end

-- ============================================================
-- 1. Drawing
-- ============================================================

local function leading(): number
    local most = 0
    for _, count in counts do
        most = math.max(most, count)
    end
    return most
end

local function drawBar(index: number): (Painter, number, number) -> ()
    return function(paint, width, height)
        local colors = UI.getTheme().colors
        paint:rect({ width = width, height = height, color = colors.sunken })
        local total = 0
        for _, count in counts do
            total += count
        end
        local count = counts[index] or 0
        if count > 0 then
            local isLeading = count == leading()
            paint:rect({
                width = width * count / math.max(1, total),
                height = height,
                color = if isLeading then colors.accent else colors.muted,
            })
        end
    end
end

local function refresh()
    local card = shown
    if not card then
        return
    end
    for index, tile in card.tiles do
        tile.card.selected = index == mine or index == winner
        tile.count.text = tostring(counts[index] or 0)
        tile.bar:redraw()
    end
end

-- ============================================================
-- 2. The card
-- ============================================================

local function picture(parent: UICard, file: string, width: number)
    local height = math.round(width * 9 / 16)
    if file ~= "" then
        UI.image({ parent = parent, file = file, width = width, height = height })
        return
    end
    UI.canvas({
        parent = parent,
        width = width,
        height = height,
        draw = function(paint, w, h)
            paint:rect({ width = w, height = h, color = UI.getTheme().colors.sunken })
        end,
    })
end

local function vote(index: number)
    if not isOpen or not shown or index > #shown.tiles then
        return
    end
    mine = index
    Net.send(MapVote.Cast, { choice = index })
    refresh()
end

local function build(data: { ids: { string }, names: { string }, pictures: { string }, players: { string } })
    destroy()
    local theme = UI.getTheme()
    local sizes = theme.sizes
    local tileWidth = math.round(TILE_WIDTH * theme.scale)
    local inner = tileWidth - sizes.gapMedium * 2
    local root = UI.panel({ anchor = "center", box = "card", gap = sizes.gapMedium, visible = false })
    local top = UI.panel({ parent = root, layout = "row", gap = sizes.gapLarge })
    UI.label({ parent = top, text = "Where to next?", role = "title" })
    local timer = UI.label({ parent = top, text = "", role = "heading", color = theme.colors.accent })
    local row = UI.panel({ parent = root, layout = "row", gap = sizes.gapMedium })
    local tiles: { Tile } = {}
    for index, name in data.names do
        local card = UI.card({ parent = row, box = "card", width = tileWidth, gap = sizes.gapSmall })
        picture(card, data.pictures[index] or "", inner)
        local named = UI.panel({ parent = card, layout = "row", gap = sizes.gapSmall })
        UI.keyIcon({ parent = named, action = `traitor_vote_{index}` })
        UI.label({ parent = named, text = name, role = "heading" })
        local players = data.players[index] or ""
        if players ~= "" then
            UI.label({ parent = card, text = players, role = "small", color = theme.colors.muted })
        end
        local votes = UI.panel({ parent = card, layout = "row", gap = sizes.gapSmall })
        local bar = UI.canvas({ parent = votes, width = inner - sizes.gapLarge * 2, height = BAR_HEIGHT, draw = drawBar(index) })
        local count = UI.label({ parent = votes, text = "0", role = "small" })
        card.pressed:connect(function()
            vote(index)
        end)
        table.insert(tiles, { card = card, bar = bar, count = count })
    end
    local bottom = UI.panel({ parent = root, layout = "row", gap = sizes.gapLarge })
    local voted = UI.label({ parent = bottom, text = "", role = "small", color = theme.colors.muted })
    local where = UI.label({ parent = bottom, text = "", role = "small", color = theme.colors.muted })
    shown = { root = root, timer = timer, tiles = tiles, voted = voted, where = where }
    counts = table.create(#tiles, 0)
    mine, winner = 0, 0
end

-- ============================================================
-- 3. What the server says
-- ============================================================

Net.listen(MapVote.Maps, build)

Net.listen(MapVote.Open, function(data)
    local card = shown
    if not card then
        return
    end
    isOpen = true
    endsAt = data.endsAt
    card.where.text = `Round {data.rounds} of {data.rounds} on {data.mapName}`
    card.root.visible = true
    Input.freeMouse()
    refresh()
end)

Net.listen(MapVote.Tally, function(data)
    counts = table.clone(data.counts)
    if shown then
        shown.voted.text = `{data.voted} of {data.players} voted`
    end
    refresh()
end)

Net.listen(MapVote.Won, function(data)
    isOpen = false
    winner = data.choice
    mine = 0
    refresh()
end)

-- ============================================================
-- 4. Keys, and the clock
-- ============================================================

for index, key in NUMBER_KEYS do
    Input.action(`traitor_vote_{index}`, {
        keys = { key },
        title = `Vote for map {index}`,
        category = "Traitor",
    }).pressed:connect(function()
        vote(index)
    end)
end

local shownSeconds = -1

Events.Update:connect(function()
    local card = shown
    if not card or not isOpen then
        return
    end
    local left = math.max(0, math.ceil(endsAt - Timers.now()))
    if left ~= shownSeconds then
        shownSeconds = left
        card.timer.text = string.format("0:%02d", left)
    end
end)
