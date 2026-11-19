--!strict

-- ============================================================
-- The scoreboard: the list of groups and rows
-- ============================================================
-- Inside the scrolling list: each group's heading with how many are
-- in it ("Alive  7", then a line across), then a row for each of its
-- players. Rows are cards, so they light up when pointed at and can
-- be right-clicked, each holding one canvas painted by
-- row_painting.luau.
--
-- Making widgets is the slow part, so the list is only made again
-- when who's in which group changes. The rest of the time each row
-- is just painted again with fresh numbers.
-- ============================================================

local PlayerGroups = require("./player_groups")
local PlayerMenu = require("./player_menu")
local RowPainting = require("./row_painting")
local Rows = require("./rows")

local BOLD_ALLOWANCE = 1.1
local HEADING_TALL = 1.75
local LINE_THICKNESS = 1

type Shown = { player: Player, isFaded: boolean, row: RowPainting.Row, canvas: UICanvas? }

local list: UIScroll? = nil
local shown: { Shown } = {}
local shapeNow = ""
local board: Rows.Board? = nil

local function paintShown(entry: Shown): (Painter, number, number) -> ()
    return function(paint: Painter)
        local current = board
        if current then
            RowPainting.paintRow(paint, entry.row, current.geometry, current.look)
        end
    end
end

local function addRow(parent: UIScroll, player: Player, isFaded: boolean, current: Rows.Board)
    local geometry = current.geometry
    local card = UI.card({ parent = parent, box = "none" })
    local entry: Shown = { player = player, isFaded = isFaded, row = Rows.rowOf(player, isFaded, current) }
    entry.canvas = UI.canvas({
        parent = card,
        width = geometry.rowWidth,
        height = geometry.rowHeight,
        draw = paintShown(entry),
    })
    card.secondaryPressed:connect(function()
        if not entry.row.isYou then
            PlayerMenu.openFor(player)
        end
    end)
    table.insert(shown, entry)
end

local function textWidth(text: string, size: number): number
    return UI.measure(text, { size = size }) * BOLD_ALLOWANCE
end

local function addHeading(parent: UIScroll, group: PlayerGroups.Group, current: Rows.Board): number
    local geometry, look = current.geometry, current.look
    local sizes, colors = look.sizes, look.colors
    local height = math.floor(sizes.smallText * HEADING_TALL)
    UI.panel({ parent = parent, height = sizes.gapSmall })
    local heading = UI.panel({ parent = parent, layout = "row", gap = sizes.gapSmall, height = height })
    UI.panel({ parent = heading, width = geometry.edge - sizes.gapSmall })
    UI.label({ parent = heading, role = "caption", text = group.title })
    local count = tostring(#group.players)
    UI.label({ parent = heading, role = "caption", text = count, color = colors.text })
    local words = textWidth(group.title, sizes.smallText) + textWidth(count, sizes.smallText)
    local used = geometry.edge * 2 + words + sizes.gapSmall * 2
    local lineWidth = math.max(1, math.floor(geometry.rowWidth - used))
    UI.canvas({
        parent = heading,
        width = lineWidth,
        height = height,
        draw = function(paint: Painter, width: number)
            local y = math.floor(look.smallHeight / 2)
            paint:rect({ y = y, width = width, height = LINE_THICKNESS, color = colors.line })
        end,
    })
    return sizes.gapSmall + height
end

-- A short text that changes whenever the list needs making again.
local function shapeOf(groups: { PlayerGroups.Group }, current: Rows.Board): string
    local parts: { string } = { tostring(current.geometry.rowWidth), tostring(current.geometry.rowHeight) }
    for _, group in groups do
        table.insert(parts, group.title)
        for _, player in group.players do
            table.insert(parts, player.matchId)
        end
    end
    return table.concat(parts, "\n")
end

local function make(parent: UIScroll, groups: { PlayerGroups.Group }, current: Rows.Board)
    parent:destroyChildren()
    table.clear(shown)
    local height = 0
    for _, group in groups do
        height += addHeading(parent, group, current)
        for _, player in group.players do
            addRow(parent, player, group.isFaded, current)
            height += current.geometry.rowHeight
        end
    end
    local geometry = current.geometry
    parent.height = math.min(height + 2 * geometry.listInset, geometry.listMostHeight)
end

local function repaint(current: Rows.Board)
    for _, entry in shown do
        entry.row = Rows.rowOf(entry.player, entry.isFaded, current)
        if entry.canvas then
            entry.canvas:redraw()
        end
    end
end

-- Shows these groups, making the list again only when its shape changed.
local function show(groups: { PlayerGroups.Group }, current: Rows.Board)
    board = current
    local parent = list
    if not parent then
        return
    end
    local shape = shapeOf(groups, current)
    if shape ~= shapeNow then
        shapeNow = shape
        make(parent, groups, current)
    else
        repaint(current)
    end
end

-- Puts the list inside the window.
local function create(window: UIPanel)
    list = UI.scroll({ parent = window, height = 1, gap = 0 })
end

return table.freeze({ create = create, show = show })
