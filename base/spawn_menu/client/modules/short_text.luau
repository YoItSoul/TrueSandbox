--!strict

-- ============================================================
-- The spawn menu: fitting names on a tile
-- ============================================================
-- A tile has room for two lines of name. Longer names end in "…",
-- so every tile is the same height; the card that follows the
-- pointer shows the whole name. UI.fit does the cutting, and its
-- answers are kept, since a name always takes the same room at the
-- same size. The short marks under a name (Locked, Favorite, Key 3)
-- get one line: the ones that don't fit are left for the hover
-- card.
-- ============================================================

local fitted: { [string]: string } = {}

local function widthOf(text: string, textSize: number): number
    local width = UI.measure(text, { textSize = textSize })
    return width
end

-- The name as it fits in `lines` lines of `room` pixels. Before the
-- screen has a size there's no room yet, so the name stays whole
-- until the menu is laid out again.
local function fit(text: string, room: number, lines: number, textSize: number): string
    if room <= 0 then
        return text
    end
    local key = `{text}|{room}|{lines}|{textSize}`
    local known = fitted[key]
    if known then
        return known
    end
    local result = UI.fit(text, room, { textSize = textSize, lines = lines })
    fitted[key] = result
    return result
end

-- As many of the parts as fit on one line, in order, joined by
-- " · ". Later parts are left out rather than cut.
local function joinWhileFits(parts: { string }, room: number, textSize: number): string
    local line = ""
    for _, part in parts do
        local longer = if line == "" then part else `{line} · {part}`
        if widthOf(longer, textSize) > room then
            break
        end
        line = longer
    end
    return line
end

return table.freeze({ fit = fit, joinWhileFits = joinWhileFits })
