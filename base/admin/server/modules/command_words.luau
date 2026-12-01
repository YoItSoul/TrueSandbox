--!strict

-- ============================================================
-- Admin: reading what was typed
-- ============================================================
-- Small helpers every command uses: how long a typed length is,
-- the rest of the words as one text (a reason, a message), and
-- doing something to each player a name means.
--
-- Lengths are a number and a letter: 30s, 30m, 2h, 1d, 1w, or
-- forever.
-- ============================================================

local Shared = require("../../shared/admin")
local Targets = require("./targets")
local Told = require("../../shared/told")

local UNITS = table.freeze({
    s = 1,
    m = 60,
    h = Shared.HOUR,
    d = Shared.DAY,
    w = 7 * Shared.DAY,
} :: { [string]: number })
local FOREVER_WORDS = table.freeze({ "forever", "perm", "permanent", "0" })

export type Length = { seconds: number?, isLength: boolean }

-- A typed length: seconds is nil for forever, and isLength is false
-- when the word isn't a length at all.
local function lengthOf(word: string?): Length
    local text = string.lower(word or "")
    if table.find(FOREVER_WORDS, text) then
        return { seconds = nil, isLength = true }
    end
    local count, unit = string.match(text, "^(%d+)([smhdw])$")
    if not count or not unit then
        return { seconds = nil, isLength = false }
    end
    return { seconds = (tonumber(count) or 0) * UNITS[unit], isLength = true }
end

local function rest(words: { string }, from: number): string
    return table.concat(words, " ", from)
end

-- Runs action on each player words[1] means, and joins what each
-- run says. everyone lets "*" through.
local function onEach(
    caller: ServerPlayer?,
    words: { string },
    everyone: boolean,
    action: (ServerPlayer) -> Told.Said
): Told.Said
    local found = Targets.find(words[1] or "", caller, everyone)
    if found.problem then
        return found.problem
    end
    local results: { Told.Said } = {}
    for _, player in found.players do
        table.insert(results, action(player))
    end
    return Told.join(results)
end

local function onOne(
    caller: ServerPlayer?,
    words: { string },
    action: (ServerPlayer) -> Told.Said
): Told.Said
    return onEach(caller, words, false, action)
end

return table.freeze({
    lengthOf = lengthOf,
    rest = rest,
    onEach = onEach,
    onOne = onOne,
})
