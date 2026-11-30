--!strict

-- ============================================================
-- The scoreboard: one line of the list
-- ============================================================
-- A slot is one line of the list's window (player_list.luau): a
-- group's heading ("Alive  7", then a line across) or a player's
-- row. Rows are cards, so they light up when pointed at and can be
-- right-clicked, each holding one canvas painted by
-- row_painting.luau.
--
-- A slot makes its heading or its row the first time it needs one,
-- then keeps both and shows whichever its line is now. As the list
-- scrolls, the same few slots show other lines, so nothing new is
-- made. A heading that's put away forgets its words, so a hidden
-- one never reads as a group.
-- ============================================================

local PlayerGroups = require("./player_groups")
local PlayerMenu = require("./player_menu")
local RowPainting = require("./row_painting")
local Rows = require("./rows")

local BOLD_ALLOWANCE = 1.1
local HEADING_TALL = 1.75
local LINE_THICKNESS = 1

-- A heading has a group; a row has a player.
export type Line = { group: PlayerGroups.Group?, player: Player?, isFaded: boolean }

type Heading = { box: UIPanel, title: UILabel, count: UILabel, rule: UICanvas, words: string }
type Row = { card: UICard, canvas: UICanvas }

export type Slot = {
    box: UIPanel,
    heading: Heading?,
    row: Row?,
    line: Line?,
    painted: RowPainting.Row?,
    board: Rows.Board?,
}

-- How tall a heading is, with the room above it.
local function headingHeight(board: Rows.Board): number
    local sizes = board.look.sizes
    return sizes.gapSmall + math.floor(sizes.smallText * HEADING_TALL)
end

local function textWidth(text: string, size: number): number
    return UI.measure(text, { textSize = size }) * BOLD_ALLOWANCE
end

local function makeHeading(slot: Slot, board: Rows.Board): Heading
    local geometry, sizes = board.geometry, board.look.sizes
    local tall = math.floor(sizes.smallText * HEADING_TALL)
    local box = UI.panel({ parent = slot.box, gap = 0 })
    UI.panel({ parent = box, height = sizes.gapSmall })
    local row = UI.panel({ parent = box, layout = "row", gap = sizes.gapSmall, height = tall })
    UI.panel({ parent = row, width = geometry.edge - sizes.gapSmall })
    local title = UI.label({ parent = row, role = "caption", text = "" })
    local count = UI.label({ parent = row, role = "caption", text = "", color = board.look.colors.text })
    local rule = UI.canvas({
        parent = row,
        width = 1,
        height = tall,
        draw = function(paint: Painter, width: number)
            local current = slot.board
            if current then
                local look = current.look
                local y = math.floor(look.smallHeight / 2)
                paint:rect({ y = y, width = width, height = LINE_THICKNESS, color = look.colors.line })
            end
        end,
    })
    return { box = box, title = title, count = count, rule = rule, words = "" }
end

local function makeRow(slot: Slot, board: Rows.Board): Row
    local geometry = board.geometry
    local card = UI.card({ parent = slot.box, box = "none" })
    local canvas = UI.canvas({
        parent = card,
        width = geometry.rowWidth,
        height = geometry.rowHeight,
        draw = function(paint: Painter)
            local current, painted = slot.board, slot.painted
            if current and painted then
                RowPainting.paintRow(paint, painted, current.geometry, current.look)
            end
        end,
    })
    card.secondaryPressed:connect(function()
        local line, painted = slot.line, slot.painted
        local player = if line then line.player else nil
        if player and painted and not painted.isYou then
            PlayerMenu.openFor(player)
        end
    end)
    return { card = card, canvas = canvas }
end

local function putHeadingAway(slot: Slot)
    local heading = slot.heading
    if heading and heading.words ~= "" then
        heading.box.visible = false
        heading.title.text = ""
        heading.count.text = ""
        heading.words = ""
    end
end

local function showHeading(slot: Slot, group: PlayerGroups.Group, board: Rows.Board)
    local heading = slot.heading or makeHeading(slot, board)
    slot.heading = heading
    slot.painted = nil
    if slot.row then
        slot.row.card.visible = false
    end
    local count = tostring(#group.players)
    local words = `{group.title}\n{count}`
    if heading.words == words then
        return
    end
    heading.words = words
    heading.box.visible = true
    heading.title.text = group.title
    heading.count.text = count
    local geometry, sizes = board.geometry, board.look.sizes
    local used = geometry.edge * 2 + textWidth(group.title, sizes.smallText) + textWidth(count, sizes.smallText) + sizes.gapSmall * 2
    heading.rule.width = math.max(1, math.floor(geometry.rowWidth - used))
    heading.rule:redraw()
end

local function showRow(slot: Slot, line: Line, player: Player, board: Rows.Board)
    putHeadingAway(slot)
    local row = slot.row or makeRow(slot, board)
    slot.row = row
    row.card.visible = true
    slot.painted = Rows.rowOf(player, line.isFaded, board)
    row.canvas:redraw()
end

-- A new, empty slot at the end of `parent`.
local function new(parent: UIPanel): Slot
    return { box = UI.panel({ parent = parent, gap = 0, visible = false }) }
end

-- Shows this line in the slot, or hides the slot for nil.
local function show(slot: Slot, line: Line?, board: Rows.Board)
    slot.line = line
    slot.board = board
    if not line then
        slot.box.visible = false
        putHeadingAway(slot)
        return
    end
    slot.box.visible = true
    if line.group then
        showHeading(slot, line.group, board)
    elseif line.player then
        showRow(slot, line, line.player, board)
    end
end

return table.freeze({ headingHeight = headingHeight, new = new, show = show })
