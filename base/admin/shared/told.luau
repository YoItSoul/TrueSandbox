--!strict

-- ============================================================
-- Admin: words each player reads in their own language
-- ============================================================
-- What players hear from this mod (kicks and bans said in chat, a
-- warning, the reply to a report) is sent as a Told: a key and the
-- values that fill it, never finished text. Each player's own game
-- looks it up in this mod's lang folder (Translations.text), so a
-- German player reads German and a French one French, from the same
-- line.
--
-- Keys are the English words themselves ("{by} kicked {name}."), so
-- English needs no file. Only the keys with plurals, like lengths
-- ("for 2 days"), are named, in lang/en.toml.
--
-- A value can be a Told of its own, looked up first: a ban's length,
-- or "The server" when nobody typed it. What staff typed (a reason, a
-- name) is a plain value and stays as they wrote it.
--
-- join puts several lines together, like one answer for each player
-- a command named, each translated, with spaces between.
--
-- answer makes a Told that's only the menu's answer, kept out of the
-- one who asked's chat, since everyone was already told the same
-- ("Sam kicked Bea: griefing." in chat, "Kicked Bea." on the menu).
-- ============================================================

export type Value = string | number | Told
export type Told = { key: string, values: { [string]: Value }?, parts: { Value }?, chat: boolean? }
-- What a command or a line says: plain text, or a Told.
export type Said = string | Told

-- How deep Tolds go inside each other: a list of lines joined, each
-- wrapped, with a length inside, is 4.
local DEEPEST = 6

local function make(key: string, values: { [string]: Value }?): Told
    return { key = key, values = values }
end

local function answer(key: string, values: { [string]: Value }?): Told
    return { key = key, values = values, chat = false }
end

-- A length as words: "for good", "for 2 days", "for 30 minutes".
local function length(seconds: number?): Told
    if not seconds then
        return make("for good")
    elseif seconds % 86400 == 0 then
        return make("length.days", { count = seconds // 86400 })
    elseif seconds % 3600 == 0 then
        return make("length.hours", { count = seconds // 3600 })
    elseif seconds < 60 then
        return make("length.seconds", { count = seconds })
    end
    return make("length.minutes", { count = math.ceil(seconds / 60) })
end

-- Several lines as one, with spaces between: plain text when every
-- line is, and a Told when any isn't.
local function join(lines: { Said }): Said
    local allText = true
    for _, line in lines do
        allText = allText and type(line) == "string"
    end
    if allText then
        return table.concat(lines :: { any }, " ")
    end
    return { key = "", parts = lines :: { any } }
end

-- The words in this game's language: the player's on their game, the
-- host's on the server (for the server window and the log).
local function text(said: Told, depth: number?): string
    local deep = depth or 0
    local function shown(value: Value): string | number
        return if type(value) ~= "table" then value elseif deep < DEEPEST then text(value, deep + 1) else ""
    end
    if said.parts then
        local lines: { string } = {}
        for _, part in said.parts do
            table.insert(lines, tostring(shown(part)))
        end
        return table.concat(lines, " ")
    end
    local filled: { [string]: string | number } = {}
    for name, value in said.values or {} do
        filled[name] = shown(value)
    end
    return Translations.text(said.key, filled)
end

-- One Told for one player's game, as JSON. silent marks a line other
-- staff see because it wasn't said in chat; isResult also shows it as
-- the admin menu's answer to what they did.
export type SaidPayload = { told: string, silent: boolean, isResult: boolean }

local Said: NetDescriptor<SaidPayload> =
    Net.define("admin_said", { told = "string", silent = "boolean", isResult = "boolean" })

return table.freeze({ make = make, answer = answer, length = length, join = join, text = text, Said = Said })
