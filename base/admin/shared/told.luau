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
-- ============================================================

export type Value = string | number | Told
export type Told = { key: string, values: { [string]: Value }? }

-- How deep Tolds go inside each other. Ours go one deep.
local DEEPEST = 3

local function make(key: string, values: { [string]: Value }?): Told
    return { key = key, values = values }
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

-- The words in this game's language: the player's on their game, the
-- host's on the server (for the server window and the log).
local function text(said: Told, depth: number?): string
    local deep = depth or 0
    local filled: { [string]: string | number } = {}
    for name, value in said.values or {} do
        filled[name] = if type(value) ~= "table" then value
            elseif deep < DEEPEST then text(value, deep + 1)
            else ""
    end
    return Translations.text(said.key, filled)
end

-- One Told for one player's game, as JSON. silent marks a line other
-- staff see because it wasn't said in chat; isResult also shows it as
-- the admin menu's answer to what they did.
export type SaidPayload = { told: string, silent: boolean, isResult: boolean }

local Said: NetDescriptor<SaidPayload> =
    Net.define("admin_said", { told = "string", silent = "boolean", isResult = "boolean" })

return table.freeze({ make = make, length = length, text = text, Said = Said })
