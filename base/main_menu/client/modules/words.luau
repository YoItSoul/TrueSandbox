--!strict

-- ============================================================
-- The main menu: plain words
-- ============================================================
-- What the menu says about things, in the player's words: "2 of
-- 5", "Yesterday", "100 maps", "hiding props" for a mode's need
-- `hiding_props`, and a name's first letters for a map with no
-- picture yet.
-- ============================================================

local MINUTE = 60
local HOUR = 60 * MINUTE
local DAY = 24 * HOUR

-- "1 map" or "12 maps".
local function count(number: number, one: string, many: string): string
    return if number == 1 then `1 {one}` else `{number} {many}`
end

-- A need or an offer as words: "team_spawns" is "team spawns".
local function thing(id: string): string
    return (string.gsub(id, "_", " "))
end

-- How long ago a game was played, the way people say it.
local function ago(playedAt: number): string
    local seconds = math.max(0, os.time() - playedAt)
    if seconds < MINUTE then
        return "Just now"
    elseif seconds < HOUR then
        local minutes = seconds // MINUTE
        return if minutes == 1 then "A minute ago" else `{minutes} minutes ago`
    elseif seconds < DAY then
        local hours = seconds // HOUR
        return if hours == 1 then "An hour ago" else `{hours} hours ago`
    end
    local days = seconds // DAY
    if days == 1 then
        return "Yesterday"
    elseif days < 7 then
        return `{days} days ago`
    elseif days < 14 then
        return "Last week"
    elseif days < 60 then
        return `{days // 7} weeks ago`
    end
    return `{days // 30} months ago`
end

-- The first letters of the first two words: "TY" for Training Yard.
local function initials(name: string): string
    local letters = ""
    for word in string.gmatch(name, "[%w]+") do
        letters ..= string.upper(string.sub(word, 1, 1))
    end
    return string.sub(letters, 1, 2)
end

-- The text broken into at most `lines` lines at spaces, each as
-- wide as `width` at most, the last one cut short with "…" when
-- there's more. Labels wrap the same way, so a tile's name always
-- takes the lines it was given.
local function wrap(text: string, width: number, size: number, lines: number): string
    local done: { string } = {}
    local line = ""
    for word in string.gmatch(text, "%S+") do
        local longer = if line == "" then word else `{line} {word}`
        if line ~= "" and UI.measure(longer, { textSize = size }) > width then
            table.insert(done, line)
            line = word
        else
            line = longer
        end
    end
    table.insert(done, line)
    if #done > lines then
        local kept = table.move(done, 1, lines - 1, 1, {})
        local rest = table.concat(done, " ", lines)
        table.insert(kept, UI.fit(rest, width, { textSize = size }))
        done = kept
    else
        done[#done] = UI.fit(done[#done], width, { textSize = size })
    end
    return table.concat(done, "\n")
end

-- "Made by Little Lamp", or "" when nobody is named.
local function makers(authors: { string }): string
    if #authors == 0 then
        return ""
    end
    return `By {table.concat(authors, ", ")}`
end

return table.freeze({
    count = count,
    thing = thing,
    ago = ago,
    initials = initials,
    makers = makers,
    wrap = wrap,
})
