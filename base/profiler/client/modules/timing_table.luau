--!strict

-- ============================================================
-- The profiler: a table of timings
-- ============================================================
-- One canvas that paints a small table: a heading row, then the
-- slowest things first, each with its average time, its worst
-- single tick or frame, and its name. Painting it ourselves lines
-- the numbers up on their right edge, which separate labels can't
-- do, and it costs one canvas instead of dozens of labels.
--
-- The text is the theme's small size (22 pixels): the smallest the
-- game uses, so as many rows as possible fit while staying easy to
-- read. Sizes and colors come from UI.getTheme().
-- ============================================================

local SHOWN_ROWS = 12
local NUMBER_WIDTH = 90
local LINE_SPACING = 1.4
local MILLISECONDS_PER_SECOND = 1000

export type Row = {
    name: string,
    averageSeconds: number,
    longestSeconds: number,
}

export type Table = {
    show: (rows: { Row }) -> (),
}

local function slowestFirst(rows: { Row })
    table.sort(rows, function(first: Row, second: Row): boolean
        return first.averageSeconds > second.averageSeconds
    end)
end

-- `text`, cut short with "…" when it's wider than `width`.
local function fitted(text: string, width: number, textSize: number, bold: boolean): string
    if UI.measure(text, { textSize = textSize, bold = bold }) <= width then
        return text
    end
    local letters = utf8.len(text) or #text
    while letters > 1 do
        letters -= 1
        local cut = `{string.sub(text, 1, (utf8.offset(text, letters + 1) or 1) - 1)}…`
        if UI.measure(cut, { textSize = textSize, bold = bold }) <= width then
            return cut
        end
    end
    return "…"
end

local function build(parent: UIParent, title: string, width: number): Table
    local theme = UI.getTheme()
    local sizes, colors = theme.sizes, theme.colors
    local textSize = sizes.smallText
    local lineHeight = math.ceil(textSize * LINE_SPACING)
    local nameLeft = 2 * NUMBER_WIDTH + sizes.gapMedium
    local shown: { Row } = {}

    -- Line 0 is the heading row: bold and grey.
    local function paintRow(paint: Painter, line: number, cells: { string })
        local isHeading = line == 0
        local look = {
            y = line * lineHeight,
            textSize = textSize,
            bold = isHeading,
            color = if isHeading then colors.muted else colors.text,
        }
        for column = 1, 2 do
            paint:text({
                text = cells[column],
                x = (column - 1) * NUMBER_WIDTH,
                y = look.y,
                width = NUMBER_WIDTH,
                align = "end",
                textSize = look.textSize,
                bold = look.bold,
                color = look.color,
            })
        end
        paint:text({
            text = fitted(cells[3], width - nameLeft, look.textSize, look.bold),
            x = nameLeft,
            y = look.y,
            width = width - nameLeft,
            textSize = look.textSize,
            bold = look.bold,
            color = look.color,
        })
    end

    local canvas = UI.canvas({
        parent = parent,
        width = width,
        height = (SHOWN_ROWS + 1) * lineHeight,
        draw = function(paint)
            paintRow(paint, 0, { "Average", "Worst", title })
            for index = 1, math.min(#shown, SHOWN_ROWS) do
                local row = shown[index]
                local average = string.format("%.2f", row.averageSeconds * MILLISECONDS_PER_SECOND)
                local worst = string.format("%.2f", row.longestSeconds * MILLISECONDS_PER_SECOND)
                paintRow(paint, index, { average, worst, row.name })
            end
        end,
    })

    local function show(rows: { Row })
        shown = rows
        slowestFirst(shown)
        canvas:redraw()
    end

    return { show = show }
end

return table.freeze({ build = build })
