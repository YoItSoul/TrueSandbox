--!strict

-- ============================================================
-- The scoreboard: the list of groups and rows
-- ============================================================
-- Inside the scrolling list: each group's heading with how many are
-- in it, then a row for each of its players (list_slots.luau makes
-- and fills each line).
--
-- However many are playing, 5 or 500, the list only makes the lines
-- that fit in view, a "window", and changes what they show as it
-- scrolls. Above and below the window sit two empty panels as tall
-- as the lines that aren't made, so the scroll bar, the mouse wheel,
-- and dragging work as if every row were there:
--
--   [ empty, as tall as the 230 rows above ]
--   [ the 13 lines in view                 ]
--   [ empty, as tall as the 257 rows below ]
--
-- Making widgets is the slow part, so opening the scoreboard or
-- scrolling it never makes one per player. A refresh works out every
-- line's place again (cheap: just numbers) and repaints the lines in
-- view.
-- ============================================================

local ListSlots = require("./list_slots")
local PlayerGroups = require("./player_groups")
local Rows = require("./rows")

type Parts = { scroll: UIScroll, above: UIPanel, inView: UIPanel, below: UIPanel }

local parts: Parts? = nil
local slots: { ListSlots.Slot } = {}
local lines: { ListSlots.Line } = {}
local tops: { number } = {}
local heights: { number } = {}
local total = 0
local viewHeight = 0
local scrollHeight = -1
local board: Rows.Board? = nil
local sizesNow = ""

local function linesOf(groups: { PlayerGroups.Group }): { ListSlots.Line }
    local made: { ListSlots.Line } = {}
    for _, group in groups do
        table.insert(made, { group = group, isFaded = group.isFaded })
        for _, player in group.players do
            table.insert(made, { player = player, isFaded = group.isFaded })
        end
    end
    return made
end

-- Where each line starts, from the top of the whole list.
local function measureLines(current: Rows.Board)
    local headingHeight = ListSlots.headingHeight(current)
    local rowHeight = current.geometry.rowHeight
    table.clear(tops)
    table.clear(heights)
    total = 0
    for index, line in lines do
        tops[index] = total
        heights[index] = if line.group then headingHeight else rowHeight
        total += heights[index]
    end
end

-- The last line that starts at or above `top`.
local function firstLineAt(top: number): number
    local low, high = 1, math.max(1, #lines)
    while low < high do
        local middle = (low + high + 1) // 2
        if tops[middle] <= top then
            low = middle
        else
            high = middle - 1
        end
    end
    return low
end

local function setHeight(panel: UIPanel, height: number)
    panel.visible = height > 0
    panel.height = math.max(1, height)
end

-- Fills the slots with the lines in view when scrolled down `top`.
local function placeWindow(top: number)
    local current, made = board, parts
    if not current or not made then
        return
    end
    local first = firstLineAt(top)
    local last = first - 1
    while last < #lines and tops[last + 1] < top + viewHeight do
        last += 1
    end
    while #slots < last - first + 1 do
        table.insert(slots, ListSlots.new(made.inView))
    end
    for index, slot in slots do
        local at = first + index - 1
        ListSlots.show(slot, if at <= last then lines[at] else nil, current)
    end
    local bottom = if last >= first then tops[last] + heights[last] else 0
    setHeight(made.above, if last >= first then tops[first] else 0)
    setHeight(made.below, total - bottom)
end

-- A text that changes when the sizes lines are made with change.
local function sizesOf(current: Rows.Board): string
    local geometry, sizes = current.geometry, current.look.sizes
    return `{geometry.rowWidth} {geometry.rowHeight} {geometry.edge} {sizes.gapSmall} {sizes.smallText}`
end

-- Shows these groups: works out where every line goes, then fills
-- the lines in view.
local function show(groups: { PlayerGroups.Group }, current: Rows.Board)
    local made = parts
    if not made then
        return
    end
    board = current
    local sizes = sizesOf(current)
    if sizes ~= sizesNow then
        sizesNow = sizes
        made.inView:destroyChildren()
        table.clear(slots)
    end
    lines = linesOf(groups)
    measureLines(current)
    local geometry = current.geometry
    local height = math.min(total + 2 * geometry.listInset, geometry.listMostHeight)
    if height ~= scrollHeight then
        scrollHeight = height
        made.scroll.height = height
    end
    viewHeight = height - 2 * geometry.listInset
    placeWindow(made.scroll.scrollTop)
end

-- Back to the top of the list, as a new search starts. The next
-- show fills the lines from there.
local function toTop()
    local made = parts
    if made then
        made.scroll.scrollTop = 0
    end
end

-- Puts the list inside the window.
local function create(window: UIPanel)
    local scroll = UI.scroll({ parent = window, height = 1, gap = 0 })
    local made: Parts = {
        scroll = scroll,
        above = UI.panel({ parent = scroll, height = 1, visible = false }),
        inView = UI.panel({ parent = scroll, gap = 0 }),
        below = UI.panel({ parent = scroll, height = 1, visible = false }),
    }
    parts = made
    scroll.scrolled:connect(placeWindow)
end

return table.freeze({ create = create, show = show, toTop = toTop })
