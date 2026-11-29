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
    "noclip",
    "god",
    "slay",
    "freeze",
    "cleanup",
    "map",
    "announce",
    "ranks",
    "roles",
    "see_log",
})

-- One more, given only by name: acting without a word in chat
-- ("silent kick bea"). Superadmin doesn't get it just for being the
-- top rank: a host gives it with silent_ranks in [accountability],
-- or by listing it in a rank's powers. Silent actions are still in
-- the admin log, marked (silent), and other staff on are told.
local SILENT = "silent"

-- The powers that change the world. With duty_required (the
-- default), they only work on duty, and staff playing in a round
-- can't use them unless powers_while_playing says so. Kick, ban,
-- mute, and warn always work, and are always logged.
local DUTY_POWERS = table.freeze({
    "noclip",
    "god",
    "slay",
    "teleport",
    "freeze",
    "cleanup",
    "spectate",
    "map",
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

-- The lists on the Players, Bans, and Ranks pages come a page at a
-- time, so with 500 players or 1,000 bans each answer stays small.
-- These are how many rows a page has.
local PLAYERS_PER_PAGE = 10
local BANS_PER_PAGE = 6
local RANKS_PER_PAGE = 8
-- The longest search the server looks at.
local LONGEST_SEARCH = 40

-- The menu asks for what's on the server when it opens, and again
-- after each thing it does. page is the page it's on, search what's
-- typed in that page's search box, from the first row it wants
-- (1, 11, 21, ...), and picked the matchId of the player picked on
-- the Players page ("" for nobody). The server answers each admin
-- at most twice a second, however often they ask.
local Ask: EventDescriptor<{ page: string, search: string, from: number, picked: string }> =
    Net.define("admin_ask", { page = "string", search = "string", from = "number", picked = "string" })

-- One page of the players whose names have the search in them, A to
-- Z, as lists that line up: the first name goes with the first
-- matchId, and so on. total is how many fit the search, and from the
-- place of the first one here.
local PlayerList: EventDescriptor<{
    matchIds: { string },
    names: { string },
    titles: { string },
    states: { string },
    total: number,
    from: number,
}> = Net.define("admin_players", {
    matchIds = "{string}",
    names = "{string}",
    titles = "{string}",
    states = "{string}",
    total = "number",
    from = "number",
})

-- The player picked on the Players page, wherever they are in the
-- list: what the page's right side shows. matchId is the one picked
-- ("" for nobody), and isHere false once they've left. canAct says
-- whether the one asking outranks them. warnings are theirs, newest
-- first, one per line; like accountId, they only reach admins.
local Picked: EventDescriptor<{
    matchId: string,
    isHere: boolean,
    name: string,
    title: string,
    accountId: string,
    state: string,
    canAct: boolean,
    warnings: string,
}> = Net.define("admin_picked", {
    matchId = "string",
    isHere = "boolean",
    name = "string",
    title = "string",
    accountId = "string",
    state = "string",
    canAct = "boolean",
    warnings = "string",
})

-- Everyone with a rank, here or not, for the Ranks page, a page at
-- a time like the players, highest rank first. source
-- says where the rank comes from; canChange whether the asker may
-- change it (never for people in admin.toml: only the file can).
local RankList: EventDescriptor<{
    accountIds: { string },
    names: { string },
    titles: { string },
    sources: { string },
    canChange: { boolean },
    isHere: { boolean },
    total: number,
    from: number,
}> = Net.define("admin_rank_list", {
    accountIds = "{string}",
    names = "{string}",
    titles = "{string}",
    sources = "{string}",
    canChange = "{boolean}",
    isHere = "{boolean}",
    total = "number",
    from = "number",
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

-- What each rank is, highest first, for the Ranks page's editor.
-- powers lines up with names: each rank's powers, separated by
-- commas. banHours is its longest ban (0 for any length). canChange
-- says whether the asker may change it, and why not when they can't.
-- givable is the powers the asker may give a rank, highest the
-- highest level they may give one, and undo what Undo would take
-- back ("" for nothing).
export type RankDefinitionsPayload = {
    names: { string },
    titles: { string },
    levels: { number },
    powers: { string },
    banHours: { number },
    sources: { string },
    canChange: { boolean },
    whyNot: { string },
    holders: { number },
    givable: { string },
    highest: number,
    undo: string,
}

local RankDefinitions: EventDescriptor<RankDefinitionsPayload> = Net.define("admin_rank_definitions", {
    names = "{string}",
    titles = "{string}",
    levels = "{number}",
    powers = "{string}",
    banHours = "{number}",
    sources = "{string}",
    canChange = "{boolean}",
    whyNot = "{string}",
    holders = "{number}",
    givable = "{string}",
    highest = "number",
    undo = "string",
})

-- Change what a rank is. action is "make" (a new rank called rank,
-- with title), "save" (title, level, powers, and banHours for rank),
-- "up", "down", "remove", or "undo". The server checks every rule
-- and may ask to confirm first (ConfirmRankEdit), and the menu then
-- sends the same request with confirmed.
export type EditRankPayload = {
    action: string,
    rank: string,
    title: string,
    level: number,
    powers: { string },
    banHours: number,
    confirmed: boolean,
}

local EditRank: EventDescriptor<EditRankPayload> = Net.define("admin_edit_rank", {
    action = "string",
    rank = "string",
    title = "string",
    level = "number",
    powers = "{string}",
    banHours = "number",
    confirmed = "boolean",
})

-- The server's "Are you sure?" about a change to a rank.
local ConfirmRankEdit: EventDescriptor<{ question: string }> =
    Net.define("admin_confirm_rank_edit", { question = "string" })

-- The roles, for the Ranks page's Roles view: a line about each
-- (what it gives), the names of those the asker may give, who here
-- holds which ("Bea: VIP (29 days left)"), and the name of the player
-- picked on the Players page, whom Give and Take away act on ("" for
-- nobody). Giving and taking go through Act, as "give_role" and
-- "take_role" with the role in text and the length in seconds.
local RoleFacts: EventDescriptor<{ lines: { string }, names: { string }, held: { string }, picked: string }> =
    Net.define("admin_roles", { lines = "{string}", names = "{string}", held = "{string}", picked = "string" })

-- The bans, a page at a time the same way, newest first. key is the
-- account or address to give back to unban. appeals has the banned
-- player's appeal with when it came, or "" when there's none.
local BanList: EventDescriptor<{
    keys: { string },
    names: { string },
    reasons: { string },
    ends: { string },
    bannedBy: { string },
    notes: { string },
    appeals: { string },
    total: number,
    from: number,
}> = Net.define("admin_bans", {
    keys = "{string}",
    names = "{string}",
    reasons = "{string}",
    ends = "{string}",
    bannedBy = "{string}",
    notes = "{string}",
    appeals = "{string}",
    total = "number",
    from = "number",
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
    freedomNames: { string },
    freedomTitles: { string },
    freedomWho: { string },
    freedomLocked: { string },
}> = Net.define("admin_server", {
    gameModes = "{string}",
    gameModeNames = "{string}",
    mapsOf = "{string}",
    mapIds = "{string}",
    mapNames = "{string}",
    ranks = "{string}",
    log = "{string}",
    problems = "{string}",
    freedomNames = "{string}",
    freedomTitles = "{string}",
    freedomWho = "{string}",
    freedomLocked = "{string}",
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

-- Who may use a freedom, from the Server page's tick boxes: who is
-- "everyone" or "nobody" (modules/freedom_choices.luau).
local SetFreedom: EventDescriptor<{ name: string, who: string }> =
    Net.define("admin_set_freedom", { name = "string", who = "string" })

-- What happened, for the one who asked: "Kicked Bea." or why not.
local Result: EventDescriptor<{ text: string }> = Net.define("admin_result", { text = "string" })

return table.freeze({
    POWERS = POWERS,
    SILENT = SILENT,
    DUTY_POWERS = DUTY_POWERS,
    BAN_REASONS = BAN_REASONS,
    REASON_WORDS = REASON_WORDS,
    BAN_LENGTHS = BAN_LENGTHS,
    HOUR = HOUR,
    DAY = DAY,
    PLAYERS_PER_PAGE = PLAYERS_PER_PAGE,
    BANS_PER_PAGE = BANS_PER_PAGE,
    RANKS_PER_PAGE = RANKS_PER_PAGE,
    LONGEST_SEARCH = LONGEST_SEARCH,
    YouAre = YouAre,
    Ask = Ask,
    PlayerList = PlayerList,
    Picked = Picked,
    BanList = BanList,
    ServerFacts = ServerFacts,
    Act = Act,
    RankList = RankList,
    SetRank = SetRank,
    ConfirmRank = ConfirmRank,
    RankDefinitions = RankDefinitions,
    RoleFacts = RoleFacts,
    EditRank = EditRank,
    ConfirmRankEdit = ConfirmRankEdit,
    Unban = Unban,
    ServerAct = ServerAct,
    SetFreedom = SetFreedom,
    Result = Result,
})
