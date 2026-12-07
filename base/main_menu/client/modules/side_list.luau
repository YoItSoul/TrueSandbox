--!strict

-- ============================================================
-- The main menu: the list on the left
-- ============================================================
-- Groups under caps headings, each a column of rows: a name, and a
-- count or a word at the right end.
--
--   GAME MODES
--   Sandbox                      5
--   Traitor                      4
--
-- A row is a card of the "marked" style; the picked one fills with
-- the accent (box "accent" and selected). Rows are kept and shown
-- again with new text (a "pool"), so a list that changes as servers
-- arrive never makes widgets over and over.
-- ============================================================

local Layout = require("./layout")

local VALUE_WIDTH = 48
local CARD_EDGE = 10 -- the room a "marked" card keeps inside each end

-- What a row shows, and what pressing it does.
export type RowShown = {
    text: string,
    value: string,
    isPicked: boolean,
    press: () -> (),
    secondary: (() -> ())?,
}

type Row = { card: UICard, name: UILabel, value: UILabel, shown: RowShown? }

export type Group = {
    show: (index: number, shown: RowShown) -> (),
    hideFrom: (index: number) -> (),
    setVisible: (isVisible: boolean) -> (),
    first: () -> UICard?,
    leadRightTo: (target: UIWidget) -> (),
}

local function nameWidth(): number
    return Layout.LEFT_ROW_WIDTH - 2 * CARD_EDGE - VALUE_WIDTH
end

local function newRow(parent: UIParent): Row
    local card = UI.card({
        parent = parent,
        layout = "row",
        gap = 0,
        style = "marked",
        width = Layout.LEFT_ROW_WIDTH,
        height = Layout.ROW,
    })
    local row: Row = {
        card = card,
        name = UI.label({ parent = card, text = "", verticalAlign = "center", width = nameWidth(), height = Layout.ROW }),
        value = UI.label({
            parent = card,
            text = "",
            role = "number",
            align = "end",
            verticalAlign = "center",
            width = VALUE_WIDTH,
            height = Layout.ROW,
        }),
        shown = nil,
    }
    card.pressed:connect(function()
        local shown = row.shown
        if shown then
            shown.press()
        end
    end)
    card.secondaryPressed:connect(function()
        local shown = row.shown
        local secondary = if shown then shown.secondary else nil
        if secondary then
            secondary()
        end
    end)
    return row
end

-- A heading kept in from the column's edge.
local function heading(parent: UIParent, text: string): UIPanel
    local row = UI.panel({ parent = parent, layout = "row", gap = 0, height = Layout.ROW })
    UI.panel({ parent = row, box = "none", width = Layout.TEXT_EDGE, height = 1 })
    UI.label({ parent = row, text = text, role = "label", verticalAlign = "center" })
    return row
end

local function group(parent: UIParent, title: string): Group
    local holder = UI.panel({ parent = parent, gap = 0 })
    heading(holder, title)
    local rows: { Row } = {}
    -- Where Right goes from a row (`leadRightTo`), when the widget
    -- level with it isn't the right one.
    local rightTarget: UIWidget? = nil
    Layout.onRefresh(function()
        for _, row in rows do
            row.card.width = Layout.LEFT_ROW_WIDTH
            row.name.width = nameWidth()
        end
    end)

    local function show(index: number, shown: RowShown)
        local row = rows[index]
        if not row then
            row = newRow(holder)
            rows[index] = row
            if rightTarget then
                row.card:setFocusNext("right", rightTarget)
            end
        end
        row.shown = shown
        row.name.text = UI.fit(shown.text, nameWidth(), { textSize = UI.getTheme().sizes.bodyText })
        row.value.text = shown.value
        row.card.box = if shown.isPicked then "accent" else "none"
        row.card.selected = shown.isPicked
        row.card.visible = true
    end

    local function hideFrom(index: number)
        for at = index, #rows do
            rows[at].card.visible = false
            rows[at].shown = nil
        end
    end

    return {
        show = show,
        hideFrom = hideFrom,
        setVisible = function(isVisible)
            holder.visible = isVisible
        end,
        first = function()
            local row = rows[1]
            return if row and row.card.visible then row.card else nil
        end,
        leadRightTo = function(target)
            rightTarget = target
            for _, row in rows do
                row.card:setFocusNext("right", target)
            end
        end,
    }
end

-- The column: a scroll as tall as the body, for groups to go in.
local function build(parent: UIParent): UIScroll
    local column = UI.scroll({
        parent = parent,
        width = Layout.LEFT_WIDTH,
        height = Layout.BODY_HEIGHT,
        gap = Layout.SMALL_GAP,
    })
    Layout.onRefresh(function()
        column.width = Layout.LEFT_WIDTH
        column.height = Layout.BODY_HEIGHT
    end)
    return column
end

return table.freeze({ build = build, group = group, heading = heading })
