--!strict

-- ============================================================
-- The main menu: a picker's grid of tiles
-- ============================================================
-- However long the list (300 maps, or 3), the grid only makes the
-- tiles that fit on screen, a "window" of whole lines, and changes
-- what they show as it moves. So opening a picker or moving
-- through it never makes a widget, and a tile's picture is read in
-- the background while its colors show (picture.luau).
--
-- It moves a line at a time when the arrow keys or the d-pad go
-- past its top or bottom edge, or the mouse wheel turns, and a
-- screen at a time with Page Up and Page Down (LT and RT). The
-- tile that had the focus keeps it, so the focus ring is never
-- lost.
--
-- How it knows where the focus was: a card's hoverChanged fires
-- when the arrow keys move onto it, and the game hands a mod the
-- frame's key presses before its widgets' signals, so when Down is
-- pressed, `pointed` is still the tile the press started on.
-- ============================================================

local Layout = require("./layout")
local Picture = require("./picture")
local Words = require("./words")

export type Item = {
    id: string,
    name: string,
    look: Picture.Look,
    mark: string,
    group: number,
    groupName: string,
    canPick: boolean,
    isFavorite: boolean,
    isChosen: boolean,
}

export type Handlers = {
    isOpen: () -> boolean,
    pick: (item: Item) -> (),
    favorite: (item: Item) -> (),
    point: (item: Item?) -> (),
    moved: (first: number, last: number) -> (),
}

export type Grid = {
    show: (items: { Item }, focusId: string?) -> (),
    scrollBy: (lines: number) -> (),
    pageBy: (screens: number) -> (),
    pointed: () -> Item?,
    focusFirst: () -> boolean,
    columns: number,
    rows: number,
}

type Slot = {
    card: UICard,
    picture: UICanvas,
    name: UILabel,
    mark: UILabel,
    item: Item?,
}

local function newSlot(
    parent: UIParent,
    width: number,
    handlers: Handlers,
    pointAt: (Slot?) -> ()
): Slot
    local inside = width - 2 * Layout.TILE_EDGE
    local card = UI.card({ parent = parent, gap = Layout.TINY_GAP, width = width, visible = false })
    local slot: Slot = {
        card = card,
        picture = UI.canvas({
            parent = card,
            width = inside,
            height = math.floor(inside * Layout.PICKER_PICTURE_SHAPE),
            draw = function() end,
        }),
        name = UI.label({
            parent = card,
            text = "",
            width = inside,
            height = Layout.NAME_LINES * Layout.NAME_LINE_HEIGHT,
        }),
        mark = UI.label({
            parent = card,
            text = "",
            role = "small",
            width = inside,
            height = Layout.MARK_LINE_HEIGHT,
        }),
        item = nil,
    }
    card.pressed:connect(function()
        local item = slot.item
        if item then
            handlers.pick(item)
        end
    end)
    card.secondaryPressed:connect(function()
        local item = slot.item
        if item then
            handlers.favorite(item)
        end
    end)
    card.hoverChanged:connect(function(isPointing)
        pointAt(if isPointing then slot else nil)
    end)
    return slot
end

local function dress(slot: Slot, item: Item?, inside: number)
    slot.item = item
    slot.card.visible = item ~= nil
    if not item then
        return
    end
    local colors = UI.getTheme().colors
    local look = table.clone(item.look)
    look.badge = if item.isChosen then "✓ Picked" else nil
    look.note = nil
    slot.mark.text = item.mark
    slot.picture.draw = Picture.drawing(look)
    local name = if item.isFavorite then `★ {item.name}` else item.name
    slot.name.text = Words.wrap(name, inside, UI.getTheme().sizes.bodyText, Layout.NAME_LINES)
    slot.name.color = if item.canPick then colors.text else colors.dim
end

local function build(parent: UIParent, width: number, handlers: Handlers): Grid
    local columns, rows, tileWidth = Layout.gridShape(width)
    local inside = tileWidth - 2 * Layout.TILE_EDGE
    local grid = UI.panel({
        parent = parent,
        layout = "grid",
        columns = columns,
        gap = Layout.GRID_GAP,
    })
    local slots: { Slot } = {}
    local items: { Item } = {}
    local firstLine = 1
    local pointedSlot: Slot? = nil

    local function pointAt(slot: Slot?)
        pointedSlot = slot
        handlers.point(if slot then slot.item else nil)
    end
    for _ = 1, columns * rows do
        table.insert(slots, newSlot(grid, tileWidth, handlers, pointAt))
    end

    local function lineCount(): number
        return math.max(1, math.ceil(#items / columns))
    end

    local function lastFirstLine(): number
        return math.max(1, lineCount() - rows + 1)
    end

    local function redraw()
        for index, slot in slots do
            dress(slot, items[(firstLine - 1) * columns + index], inside)
        end
        local first = (firstLine - 1) * columns + 1
        handlers.moved(math.min(first, #items), math.min(first + #slots - 1, #items))
    end

    -- Moves the window to `line`. The tile that was pointed at stays
    -- where it is on screen (or the nearest one that shows), and with
    -- the keys it keeps the focus.
    local function moveTo(line: number, isByKeys: boolean)
        local wanted = math.clamp(line, 1, lastFirstLine())
        if wanted == firstLine then
            return
        end
        firstLine = wanted
        redraw()
        local slot = pointedSlot
        if not slot then
            return
        end
        local index = table.find(slots, slot) or 1
        while index > 1 and not slots[index].item do
            index -= 1
        end
        if isByKeys then
            slots[index].card:focus()
        end
        pointAt(slots[index])
    end

    local function slotIndexOf(slot: Slot?): number?
        return if slot then table.find(slots, slot) else nil
    end

    -- The arrow keys past the edge of the window move it a line.
    Input.action("ui_down").pressed:connect(function()
        local index = slotIndexOf(pointedSlot)
        if handlers.isOpen() and index and index > (rows - 1) * columns then
            moveTo(firstLine + 1, true)
        end
    end)
    Input.action("ui_up").pressed:connect(function()
        local index = slotIndexOf(pointedSlot)
        if handlers.isOpen() and index and index <= columns then
            moveTo(firstLine - 1, true)
        end
    end)

    local function show(shown: { Item }, focusId: string?)
        items = shown
        local focusIndex: number? = nil
        for index, item in items do
            if item.id == focusId then
                focusIndex = index
            end
        end
        local line = if focusIndex then math.ceil(focusIndex / columns) else 1
        local isInView = line >= firstLine and line < firstLine + rows
        local wanted = if focusIndex and isInView then firstLine else line - 1
        firstLine = math.clamp(wanted, 1, lastFirstLine())
        redraw()
        if focusIndex then
            local slot = slots[focusIndex - (firstLine - 1) * columns]
            slot.card:focus()
            pointAt(slot)
        end
    end

    return {
        show = show,
        scrollBy = function(lines)
            moveTo(firstLine + lines, false)
        end,
        pageBy = function(screens)
            moveTo(firstLine + screens * rows, true)
        end,
        pointed = function()
            return if pointedSlot then pointedSlot.item else nil
        end,
        focusFirst = function()
            local first = slots[1]
            if not first.item then
                return false
            end
            first.card:focus()
            pointAt(first)
            return true
        end,
        columns = columns,
        rows = rows,
    }
end

return table.freeze({ build = build })
