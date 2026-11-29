--!strict

-- ============================================================
-- The scoreboard: what game modes and addons ask for
-- ============================================================
-- Other mods shape the scoreboard by posting messages on the client.
-- Anything that doesn't fit is ignored, so a typo can't break it.
--
--   "scoreboard:columns" { columns = { { label, value, width?, max?, help? } } }
--       The columns after the name. Each shows a player value (a
--       number or a short text). width is in pixels (170 if left out).
--       max draws a small bar beside a number, like Standing out of
--       100. help is the heading's tooltip, saying what it means.
--       Post it on the server too (see server/scoreboard.luau).
--
--   "scoreboard:groups" { value, groups = { { id, title, from? } } }
--       Lists players under headings, with how many are in each.
--       Each player's value named by value says which group they're
--       in. A group with from = another group's id takes the players
--       from that group your game knows are dead, but only once you're
--       dead yourself (the dead already hear of every death), like
--       "Missing" in Traitor. Put the players still in play first:
--       names in the groups after the first are greyed. Post
--       groups = {} to go back to teams.
--
--   "scoreboard:tags" { id, tags = { [matchId] = { text, color? } } }
--       A small word after a name, like a role. Each id is its own
--       set; posting the same id again replaces it. color is a theme
--       color name ("red", "green", "blue", "yellow", "accent",
--       "muted") or a Color. Always a word too, never color alone.
--
--   "scoreboard:note" { text, endsAt? }
--       What the round is doing, at the top, like "Playing". With
--       endsAt, a time on the game's clock (Timers.now()), a clock
--       counts down to it beside the text. text = "" clears it.
--       (seconds, counted from when the note arrives, still works.)
-- ============================================================

local Layout = require("./layout")

export type GroupRule = { id: string, title: string, from: string? }
export type Grouping = { value: string, groups: { GroupRule } }
export type TagColor = string | Color
export type Tag = { text: string, color: TagColor }

local DEFAULT_COLUMNS: { Layout.Column } = table.freeze({
    { label = "Kills", value = "scoreboard:kills" },
    { label = "Deaths", value = "scoreboard:deaths" },
    { label = "Ping", value = Layout.PING },
} :: { Layout.Column })

local columns: { Layout.Column } = DEFAULT_COLUMNS
local grouping: Grouping? = nil
local tagSets: { [string]: { [string]: Tag } } = {}
local tagSetOrder: { string } = {}
local noteText = ""
local noteEndsAt = 0

local function isColor(value: any): boolean
    if type(value) ~= "table" then
        return false
    end
    return type(value.r) == "number" and type(value.g) == "number" and type(value.b) == "number"
end

local function optionalNumber(value: any): number?
    return if type(value) == "number" and value > 0 then value else nil
end

local function readColumns(data: any): { Layout.Column }?
    if type(data) ~= "table" or type(data.columns) ~= "table" then
        return nil
    end
    local picked: { Layout.Column } = {}
    for _, column in data.columns do
        if type(column) == "table" and type(column.label) == "string" and type(column.value) == "string" then
            local width = optionalNumber(column.width)
            local max = optionalNumber(column.max)
            local help = if type(column.help) == "string" then column.help else nil
            table.insert(picked, { label = column.label, value = column.value, width = width, max = max, help = help })
        end
    end
    return picked
end

local function readGroupRule(rule: any): GroupRule?
    if type(rule) ~= "table" or type(rule.id) ~= "string" or type(rule.title) ~= "string" then
        return nil
    end
    return { id = rule.id, title = rule.title, from = if type(rule.from) == "string" then rule.from else nil }
end

local function readGrouping(data: any): Grouping?
    if type(data) ~= "table" or type(data.value) ~= "string" or type(data.groups) ~= "table" then
        return nil
    end
    local rules: { GroupRule } = {}
    for _, rule in data.groups do
        local read = readGroupRule(rule)
        if read then
            table.insert(rules, read)
        end
    end
    return if #rules > 0 then { value = data.value, groups = rules } else nil
end

local function readTag(tag: any): Tag?
    if type(tag) ~= "table" or type(tag.text) ~= "string" or tag.text == "" then
        return nil
    end
    local color: TagColor = if type(tag.color) == "string" or isColor(tag.color) then tag.color else "muted"
    return { text = tag.text, color = color }
end

local function storeTags(data: any)
    if type(data) ~= "table" or type(data.id) ~= "string" or type(data.tags) ~= "table" then
        return
    end
    local tags: { [string]: Tag } = {}
    for matchId, tag in data.tags do
        local read = if type(matchId) == "string" then readTag(tag) else nil
        if read then
            tags[matchId] = read
        end
    end
    if not tagSets[data.id] then
        table.insert(tagSetOrder, data.id)
    end
    tagSets[data.id] = tags
end

local function storeNote(data: any)
    if type(data) ~= "table" or type(data.text) ~= "string" then
        return
    end
    noteText = data.text
    local seconds = optionalNumber(data.seconds)
    noteEndsAt = optionalNumber(data.endsAt) or (if seconds then Timers.now() + seconds else 0)
end

-- Starts listening; onChange runs after anything changes.
local function listen(onChange: () -> ())
    Messages.listen("scoreboard:columns", function(data: any)
        columns = readColumns(data) or columns
        onChange()
    end)
    Messages.listen("scoreboard:groups", function(data: any)
        grouping = readGrouping(data)
        onChange()
    end)
    Messages.listen("scoreboard:tags", function(data: any)
        storeTags(data)
        onChange()
    end)
    Messages.listen("scoreboard:note", function(data: any)
        storeNote(data)
        onChange()
    end)
end

local function tagsOf(matchId: string): { Tag }
    local found: { Tag } = {}
    for _, id in tagSetOrder do
        local tag = tagSets[id][matchId]
        if tag then
            table.insert(found, tag)
        end
    end
    return found
end

-- The note and how many whole seconds it has left (0 for no clock).
local function note(): (string, number)
    local left = if noteEndsAt > 0 then math.max(0, math.ceil(noteEndsAt - Timers.now())) else 0
    return noteText, left
end

return table.freeze({
    listen = listen,
    columns = function(): { Layout.Column }
        return columns
    end,
    grouping = function(): Grouping?
        return grouping
    end,
    tagsOf = tagsOf,
    note = note,
})
