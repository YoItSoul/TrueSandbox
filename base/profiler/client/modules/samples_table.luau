--!strict

-- ============================================================
-- The profiler: where the scripts spent their time
-- ============================================================
-- One canvas, like the timing tables, for what a recording found
-- (Profiler.samples): the busiest functions or lines first, each as
-- a share of every sample, then whose it is and where.
--
--   Share   Functions, by time in them and what they call
--     38%   traitor/server/round.luau:120  busy
--
-- A share is a sample count over all of them, so it's the share of
-- the scripts' time over the recording, not of the whole frame.
-- ============================================================

local SHOWN_ROWS = 8
local SHARE_WIDTH = 70
local LINE_SPACING = 1.4

export type Row = {
    share: number,
    mod: string,
    file: string,
    line: number,
    name: string,
}

export type Table = {
    show: (rows: { Row }) -> (),
}

-- "recording/client/slow.luau:7  addUp". A script's file starts
-- with its mod's folder, so the mod is named only when it doesn't.
local function placeOf(row: Row): string
    local name = if row.name ~= "" then `  {row.name}` else ""
    local isInMod = string.sub(row.file, 1, #row.mod + 1) == `{row.mod}/`
    local file = if isInMod then row.file else `{row.mod}  {row.file}`
    return `{file}:{row.line}{name}`
end

local function build(parent: UIParent, title: string, width: number): Table
    local theme = UI.getTheme()
    local sizes, colors = theme.sizes, theme.colors
    local textSize = sizes.smallText
    local lineHeight = math.ceil(textSize * LINE_SPACING)
    local placeLeft = SHARE_WIDTH + sizes.gapMedium
    local shown: { Row } = {}

    local function paintRow(paint: Painter, line: number, share: string, place: string)
        local isHeading = line == 0
        local color = if isHeading then colors.muted else colors.text
        local y = line * lineHeight
        paint:text({ text = share, x = 0, y = y, width = SHARE_WIDTH, align = "end", textSize = textSize, bold = isHeading, color = color })
        paint:text({ text = place, x = placeLeft, y = y, width = width - placeLeft, textSize = textSize, bold = isHeading, color = color })
    end

    local canvas = UI.canvas({
        parent = parent,
        width = width,
        height = (SHOWN_ROWS + 1) * lineHeight,
        draw = function(paint)
            paintRow(paint, 0, "Share", title)
            for index = 1, math.min(#shown, SHOWN_ROWS) do
                local row = shown[index]
                paintRow(paint, index, string.format("%d%%", math.round(row.share * 100)), placeOf(row))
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
