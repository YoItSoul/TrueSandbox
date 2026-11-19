--!strict

-- ============================================================
-- Admin: what both sides share
-- ============================================================
-- The server decides everything. A player's game only ever asks
-- ("kick this person", "show me the bans"), and the server checks
-- the asker's rank before it does anything. So these are just the
-- words both sides agree on: the powers a rank can have, the ban
-- reasons and lengths, and the messages between them.
-- ============================================================

-- ============================================================
-- 1. Powers
-- ============================================================
-- A rank is a list of these. They're the words a host writes in
-- admin.toml, so they're plain and lowercase.
local POWERS = table.freeze({
    "kick",
    "warn",
    "ban",
    "unban",
    "mute",
    "spectate",
    "teleport",
    "freeze",
    "cleanup",
    "map",
    "announce",
    "ranks",
    "see_log",
})

-- ============================================================
-- 2. Bans
-- ============================================================
-- Why someone was banned comes from a short, fixed list, so bans
-- can be counted and checked later without anyone's own words in
-- them (decision 0019). An admin can add a private note too; only
-- other admins on this server see it.
local BAN_REASONS = table.freeze({
    "Cheating",
    "Harassment",
    "Griefing",
    "Hate",
    "Sexual content",
    "Child safety",
    "Other",
})

-- The one-word form of each reason, for typed commands like
-- "ban bea 1d griefing".
local REASON_WORDS = table.freeze({
    cheating = "Cheating",
    harassment = "Harassment",
    griefing = "Griefing",
    hate = "Hate",
    sexual = "Sexual content",
    child = "Child safety",
    childsafety = "Child safety",
    other = "Other",
} :: { [string]: string })

export type BanLength = { label: string, seconds: number? }

local HOUR = 3600
local DAY = 24 * HOUR

-- The lengths the menu offers. A typed command can give any length
-- ("90m", "3d"), within what the admin's rank allows.
local BAN_LENGTHS: { BanLength } = table.freeze({
    { label = "1 hour", seconds = HOUR },
    { label = "1 day", seconds = DAY },
    { label = "1 week", seconds = 7 * DAY },
    { label = "30 days", seconds = 30 * DAY },
    { label = "Forever", seconds = nil },
} :: { BanLength })

-- ============================================================
-- 3. Messages
-- ============================================================

-- The server tells each player their rank when they join and
-- whenever it changes. rank is "" for an ordinary player.
local YouAre: EventDescriptor<{ rank: string, title: string, powers: { string } }> =
    Net.define("admin_you_are", { rank = "string", title = "string", powers = "{string}" })

-- The menu asks for what's on the server when it opens, and again
-- after each thing it does.
local Ask: EventDescriptor<{ page: string }> = Net.define("admin_ask", { page = "string" })

-- Everyone on the server, as lists that line up: the first name
-- goes with the first matchId, and so on. canAct says whether the
-- one asking outranks them. accountIds only reach admins, and so
-- do warnings: each player's, newest first, one per line.
local PlayerList: EventDescriptor<{
    matchIds: { string },
    names: { string },
    titles: { string },
    accountIds: { string },
    states: { string },
    canAct: { boolean },
    warnings: { string },
}> = Net.define("admin_players", {
    matchIds = "{string}",
    names = "{string}",
    titles = "{string}",
    accountIds = "{string}",
    states = "{string}",
    canAct = "{boolean}",
    warnings = "{string}",
})

-- Everyone with a rank, here or not, for the Ranks page. source
-- says where the rank comes from; canChange whether the asker may
-- change it (never for people in admin.toml: only the file can).
local RankList: EventDescriptor<{
    accountIds: { string },
    names: { string },
    titles: { string },
    sources: { string },
    canChange: { boolean },
    isHere: { boolean },
}> = Net.define("admin_rank_list", {
    accountIds = "{string}",
    names = "{string}",
    titles = "{string}",
    sources = "{string}",
    canChange = "{boolean}",
    isHere = "{boolean}",
})

-- Give someone a rank, or take it away with "". Changes that touch
-- a rank able to give ranks itself (a superadmin, say) need confirmed:
-- the menu asks "Are you sure?" first, and the server checks.
local SetRank: EventDescriptor<{ accountId: string, rank: string, confirmed: boolean }> =
    Net.define("admin_set_rank", { accountId = "string", rank = "string", confirmed = "boolean" })

-- The server's "Are you sure?": the change it needs confirmed, and
-- the question to ask. The menu sends SetRank again with confirmed.
local ConfirmRank: EventDescriptor<{ accountId: string, rank: string, question: string }> =
    Net.define("admin_confirm_rank", { accountId = "string", rank = "string", question = "string" })

-- The bans, the same way. key is the account or address to give
-- back to unban.
local BanList: EventDescriptor<{
    keys: { string },
    names: { string },
    reasons: { string },
    ends: { string },
    bannedBy: { string },
    notes: { string },
}> = Net.define("admin_bans", {
    keys = "{string}",
    names = "{string}",
    reasons = "{string}",
    ends = "{string}",
    bannedBy = "{string}",
    notes = "{string}",
})

-- The game modes and maps to switch to, the ranks the asker may
-- give, the recent admin log, and any mistakes in admin.toml. mapsOf
-- lines up with gameModes: the maps each one fits, separated by
-- commas.
local ServerFacts: EventDescriptor<{
    gameModes: { string },
    gameModeNames: { string },
    mapsOf: { string },
    mapIds: { string },
    mapNames: { string },
    ranks: { string },
    log: { string },
    problems: { string },
}> = Net.define("admin_server", {
    gameModes = "{string}",
    gameModeNames = "{string}",
    mapsOf = "{string}",
    mapIds = "{string}",
    mapNames = "{string}",
    ranks = "{string}",
    log = "{string}",
    problems = "{string}",
})

-- Do something to one player. action is a command's name ("kick",
-- "ban", "mute", ...), text its reason or rank, and seconds how
-- long (0 for no end).
type ActPayload = { action: string, matchId: string, text: string, note: string, seconds: number }

local Act: EventDescriptor<ActPayload> =
    Net.define("admin_act", {
        action = "string",
        matchId = "string",
        text = "string",
        note = "string",
        seconds = "number",
    })

-- Lift a ban: key is the account or address from BanList.
local Unban: EventDescriptor<{ key: string }> = Net.define("admin_unban", { key = "string" })

-- Server-wide actions: "map" (with gameMode and map), "restart",
-- and "say" (with text).
local ServerAct: EventDescriptor<{ action: string, gameMode: string, map: string, text: string }> =
    Net.define("admin_server_act", {
        action = "string",
        gameMode = "string",
        map = "string",
        text = "string",
    })

-- What happened, for the one who asked: "Kicked Bea." or why not.
local Result: EventDescriptor<{ text: string }> = Net.define("admin_result", { text = "string" })

return table.freeze({
    POWERS = POWERS,
    BAN_REASONS = BAN_REASONS,
    REASON_WORDS = REASON_WORDS,
    BAN_LENGTHS = BAN_LENGTHS,
    HOUR = HOUR,
    DAY = DAY,
    YouAre = YouAre,
    Ask = Ask,
    PlayerList = PlayerList,
    BanList = BanList,
    ServerFacts = ServerFacts,
    Act = Act,
    RankList = RankList,
    SetRank = SetRank,
    ConfirmRank = ConfirmRank,
    Unban = Unban,
    ServerAct = ServerAct,
    Result = Result,
})
