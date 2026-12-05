--!strict

-- ============================================================
-- The spawn menu: one row of a side list
-- ============================================================
-- The side list on the left and the tools on the right are made
-- of the same rows: a name, and a short note at the end (how many
-- things it shows, or "has settings"). Each row is a quiet card
-- (style = "quiet"), so it can be clicked, right-clicked, and
-- pointed at, and it looks like the game's own page lists: no
-- box until you point at it, and the highlight pill for the one
-- you're on. Text on the pill turns dark by itself. Like a
-- button, it keeps a large gap (gapLarge) at either end. A row
-- whose note is a number, or a few letters like "2 min", keeps
-- only a little room for it, so long names fit on one line.
--
-- A row can be changed after it's made (`change`), so a list
-- that changes keeps its rows instead of making new ones. Setting
-- a field to what it already is costs nothing, so `change` sets
-- them all.
-- ============================================================

local Layout = require("./layout")

local NOTE_WIDTH = 150
local SHORT_NOTE_WIDTH = 80
local SHORT_NOTE = 6 -- letters, like "now" or "12 min"
local COUNT_WIDTH = 56
local ROW_EDGE = UI.getTheme().sizes.gapLarge

export type RowOptions = {
    parent: UIParent,
    text: string,
    note: string?,
    width: number,
    isPicked: boolean,
    tooltip: string?,
}

export type Row = {
    card: UICard,
    name: UILabel,
    note: UILabel,
}

local function noteWidth(note: string?): number
    if note and tonumber(note) then
        return COUNT_WIDTH
    end
    return if note and #note <= SHORT_NOTE then SHORT_NOTE_WIDTH else NOTE_WIDTH
end

local function nameWidth(rowWidth: number, note: string?): number
    return rowWidth - 2 * ROW_EDGE - Layout.TINY_GAP - noteWidth(note)
end

local function build(options: RowOptions): Row
    local card = UI.card({
        parent = options.parent,
        layout = "row",
        gap = Layout.TINY_GAP,
        style = "quiet",
        width = options.width,
        height = Layout.ROW_HEIGHT,
        selected = options.isPicked,
        tooltip = options.tooltip,
    })
    local name = UI.label({
        parent = card,
        text = options.text,
        width = nameWidth(options.width, options.note),
    })
    local note = UI.label({
        parent = card,
        text = options.note or "",
        role = "small",
        align = "end",
        width = noteWidth(options.note),
    })
    return { card = card, name = name, note = note }
end

-- Shows new text, a new note, or the highlight on a row you
-- already have.
local function change(row: Row, text: string, note: string?, isPicked: boolean)
    row.name.text = text
    row.note.text = note or ""
    row.note.width = noteWidth(note)
    row.name.width = nameWidth(row.card.width, note)
    row.card.selected = isPicked
end

return table.freeze({ build = build, change = change })
