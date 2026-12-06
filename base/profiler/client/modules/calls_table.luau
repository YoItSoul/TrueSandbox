--!strict

-- ============================================================
-- The profiler: engine calls and measured blocks
-- ============================================================
-- One canvas for what a recording timed by name: the engine's
-- functions your scripts called (Profiler.samples().calls), or the
-- blocks they timed with Profiler.measure (.blocks). The costliest
-- come first, with their time in all over the recording, how many
-- times they ran, and whose they are.
--
--      Time    Times   Engine calls
--   12.4 ms      310   traitor  Players.all
--
-- A call's time counts any script it ran, like an event's
-- listeners, so a call can cost more than it looks.
-- ============================================================

local SHOWN_ROWS = 8
local TIME_WIDTH = 80
local TIMES_WIDTH = 70
local LINE_SPACING = 1.4

export type Row = {
    read mod: string,
    read name: string,
    read calls: number,
    read seconds: number,
}

export type Table = {
    show: (rows: { Row }) -> (),
}

local function build(parent: UIParent, title: string, width: number): Table
    local theme = UI.getTheme()
    local sizes, colors = theme.sizes, theme.colors
    local textSize = sizes.smallText
    local lineHeight = math.ceil(textSize * LINE_SPACING)
    local timesLeft = TIME_WIDTH + sizes.gapMedium
    local nameLeft = timesLeft + TIMES_WIDTH + sizes.gapMedium
    local shown: { Row } = {}

    local function paintRow(paint: Painter, line: number, cells: { string })
        local isHeading = line == 0
        local color = if isHeading then colors.muted else colors.text
        local y = line * lineHeight
        local function cell(text: string, x: number, cellWidth: number, align: "start" | "end")
            paint:text({ text = text, x = x, y = y, width = cellWidth, align = align, textSize = textSize, bold = isHeading, color = color })
        end
        cell(cells[1], 0, TIME_WIDTH, "end")
        cell(cells[2], timesLeft, TIMES_WIDTH, "end")
        cell(cells[3], nameLeft, width - nameLeft, "start")
    end

    local canvas = UI.canvas({
        parent = parent,
        width = width,
        height = (SHOWN_ROWS + 1) * lineHeight,
        draw = function(paint)
            paintRow(paint, 0, { "Time", "Times", title })
            for index = 1, math.min(#shown, SHOWN_ROWS) do
                local row = shown[index]
                local time = string.format("%.1f ms", row.seconds * 1000)
                paintRow(paint, index, { time, tostring(row.calls), `{row.mod}  {row.name}` })
            end
        end,
    })

    local function show(rows: { Row })
        shown = rows
        canvas:redraw()
    end

    return { show = show }
end

return table.freeze({ build = build })
