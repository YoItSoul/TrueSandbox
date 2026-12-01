--!strict

-- ============================================================
-- Admin: the admin log every player can read
-- ============================================================
-- What staff do on this server is public: who did what to whom,
-- when, and why. Kicks, bans, mutes, warnings, teleports, freezes,
-- clean-ups, slays, map changes, rank and role changes, going on and
-- off duty, and noclip and god turned on and off all land here the
-- moment they happen, and every player can read all of it, on the
-- scoreboard's Admin log page or with /adminlog.
--
-- Two records, written by the same call so they can't disagree:
--   * logs/admin-<month>.txt in the server folder (admin_log.luau),
--     the host's own, with account ids, private ban notes, and
--     everything else staff need;
--   * this one, for players: names and what was done, never an
--     account id, a ban's private note, or who reported whom.
-- It's kept in this mod's database (Database), so the whole of it
-- stays, page by page, however long the server runs. Nothing in the
-- game can change or remove a line: there's no command, menu
-- button, or message for it, for any rank.
--
-- admin.toml's [accountability] public_log can keep it to staff or
-- the owner. Who reports whom is never here: only a count of reports
-- about each staff member this week, so a pattern shows without
-- naming anyone who reported.
--
-- The owner (superadmin, or the host) can read one staff member's
-- lines alone. Every staff member joining hears how many things the
-- other staff did while they were away, if they may read the log.
-- ============================================================

local LogRelay = require("./log_relay")
local RankFile = require("./rank_file")
local Ranks = require("./ranks")
local Silence = require("./silence")
local Shared = require("../../shared/accountability")
local Told = require("../../shared/told")

local WEEK_SECONDS = 7 * 24 * 3600
local MOST_COUNTED = 1000
local LAST_SEEN_KEY = "owners_last_seen"

local actions = Database.table("actions", { indexes = { "n", "byAccount", "at" } })
local staffReports = Database.table("staff_reports", { indexes = { "at" } })

type Entry = { n: number, at: number, by: string, byAccount: string, rank: string, did: string, silent: boolean }

local written = actions:count()

-- Who's reading the page now, and whose lines (account id, "" for
-- everyone's), so new lines reach them as they happen.
local readers: { [string]: string } = {}

local function isOwner(player: ServerPlayer): boolean
    local rank = Ranks.rankOf(player)
    return player.isHost or (rank ~= nil and rank.name == RankFile.TOP_RANK)
end

local function mayRead(player: ServerPlayer): boolean
    local readersAllowed = Ranks.accountability().publicLog
    if readersAllowed == "everyone" then
        return true
    elseif readersAllowed == "staff" then
        return Ranks.rankOf(player) ~= nil
    end
    return isOwner(player)
end

local function whyNot(): string
    local readersAllowed = Ranks.accountability().publicLog
    return if readersAllowed == "staff"
        then "This server keeps its admin log to its staff."
        else "This server keeps its admin log to its owner."
end

-- Why this player may not read the log, for their chat, or nil when
-- they may.
local function refusal(asker: ServerPlayer?): Told.Told?
    return if asker and not mayRead(asker) then Told.make(whyNot()) else nil
end

local function lineOf(entry: Entry): string
    local rank = if entry.rank ~= "" then ` ({entry.rank})` else ""
    local silent = if entry.silent then " (silent)" else ""
    return `{os.date("!%Y-%m-%d %H:%M", entry.at)} UTC  {entry.by}{rank} {entry.did}{silent}`
end

local function readEntry(value: any): Entry?
    if type(value) ~= "table" or type(value.did) ~= "string" then
        return nil
    end
    return {
        n = if type(value.n) == "number" then value.n else 0,
        at = if type(value.at) == "number" then value.at else 0,
        by = if type(value.by) == "string" then value.by else "",
        byAccount = if type(value.byAccount) == "string" then value.byAccount else "",
        rank = if type(value.rank) == "string" then value.rank else "",
        did = value.did,
        silent = value.silent == true,
    }
end

-- ============================================================
-- 1. Writing a line
-- ============================================================

-- did says what was done, after the name: "kicked Sam: griefing".
-- An account id in it (a ban by id, say) reads "an account": ids
-- stay with staff.
local function add(actor: ServerPlayer?, said: string)
    local did = string.gsub(said, "key:%x+", "an account")
    local rank = if actor then Ranks.rankOf(actor) else nil
    written += 1
    local entry: Entry = {
        n = written,
        at = os.time(),
        by = if actor then actor.name else "The server window",
        byAccount = if actor then actor.accountId or "" else "",
        rank = if rank then rank.title else "",
        did = did,
        silent = Silence.isOn(),
    }
    actions:set(string.format("%012d", written), entry :: any)
    local line = lineOf(entry)
    LogRelay.queue(line)
    for matchId, staff in readers do
        local reader = Players.get(matchId)
        if reader and mayRead(reader) and (staff == "" or staff == entry.byAccount) then
            Net.sendTo(Shared.Line, reader, { line = line })
        end
    end
end

-- A report about a staff member counts here, without who sent it.
local function countReport(about: ServerPlayer)
    staffReports:set(string.format("%012d-%s", os.time(), about.matchId), {
        at = os.time(),
        about = about.accountId or about.matchId,
        name = about.name,
    })
end

-- ============================================================
-- 2. Reading it
-- ============================================================

-- "Bea: 3 reports this week", for each staff member reported.
local function reportCounts(): { string }
    local found = staffReports:find({ orderBy = "at", atLeast = os.time() - WEEK_SECONDS, limit = MOST_COUNTED })
    local counts: { [string]: number } = {}
    local names: { [string]: string } = {}
    for _, record in found do
        local value: any = record.value
        if type(value) == "table" and type(value.about) == "string" then
            counts[value.about] = (counts[value.about] or 0) + 1
            names[value.about] = if type(value.name) == "string" then value.name else value.about
        end
    end
    local lines: { string } = {}
    for about, count in counts do
        table.insert(lines, `{names[about]}: {count} report{if count == 1 then "" else "s"} this week`)
    end
    table.sort(lines)
    return lines
end

-- Everyone with a rank, here or not, for the owner to pick from:
-- "Bea (Moderator)=key:...".
local function staffToPick(asker: ServerPlayer): { string }
    local picks: { string } = {}
    if not isOwner(asker) then
        return picks
    end
    local here: { [string]: string } = {}
    for _, player in Players.all() do
        if player.accountId then
            here[player.accountId] = player.name
        end
    end
    for _, ranked in Ranks.everyoneRanked(here) do
        table.insert(picks, `{ranked.name} ({ranked.rank.title})={ranked.accountId}`)
    end
    return picks
end

local function sendPage(asker: ServerPlayer, from: number, staff: string, rules: { string })
    if not mayRead(asker) then
        readers[asker.matchId] = nil
        local none: { string } = {}
        Net.sendTo(Shared.Page, asker, {
            lines = none,
            total = 0,
            from = 1,
            rules = rules,
            counts = none,
            staff = none,
            picked = "",
            why = whyNot(),
        })
        return
    end
    local picked = if isOwner(asker) then string.sub(staff, 1, 64) else ""
    local query: any = { orderBy = "n", descending = true, limit = Shared.LINES_PER_PAGE, offset = math.max(0, math.floor(from) - 1) }
    local counted: any = { orderBy = "n" }
    if picked ~= "" then
        query.where = { byAccount = picked }
        counted.where = { byAccount = picked }
    end
    local lines: { string } = {}
    for _, record in actions:find(query) do
        local entry = readEntry(record.value)
        if entry then
            table.insert(lines, lineOf(entry))
        end
    end
    readers[asker.matchId] = picked
    Net.sendTo(Shared.Page, asker, {
        lines = lines,
        total = actions:count(counted),
        from = math.max(1, math.floor(from)),
        rules = rules,
        counts = reportCounts(),
        staff = staffToPick(asker),
        picked = picked,
        why = "",
    })
end

-- The newest few, as text, for /adminlog in chat or the server
-- window.
local function newest(asker: ServerPlayer?, count: number): { string }
    if asker and not mayRead(asker) then
        return { whyNot() }
    end
    local lines: { string } = {}
    for _, record in actions:find({ orderBy = "n", descending = true, limit = count }) do
        local entry = readEntry(record.value)
        if entry then
            table.insert(lines, lineOf(entry))
        end
    end
    return lines
end

-- ============================================================
-- 3. While a staff member was away
-- ============================================================
-- Kept for everyone with a rank, and the host. (The storage key
-- still says owners: it began with the owner alone.)

local function isStaff(player: ServerPlayer): boolean
    return player.isHost or Ranks.rankOf(player) ~= nil
end

local function lastSeen(): { [string]: number }
    return Storage.get(LAST_SEEN_KEY, {} :: { [string]: number })
end

-- Kept as the number of the newest line they could have read.
local function noteSeen(player: ServerPlayer)
    local account = player.accountId
    if account and isStaff(player) then
        local seen: any = lastSeen()
        seen[account] = written
        Storage.set(LAST_SEEN_KEY, seen)
    end
end

-- How many things other staff did since this staff member was last
-- here, or nil when they've never been here before, aren't staff, or
-- may not read the log.
local function whileAway(player: ServerPlayer): Told.Told?
    local account = player.accountId
    local since = if account then lastSeen()[account] else nil
    if not since or not isStaff(player) or not mayRead(player) then
        noteSeen(player)
        return nil
    end
    local done, silent = 0, 0
    for _, record in actions:find({ orderBy = "n", atLeast = since + 1, limit = MOST_COUNTED }) do
        local entry = readEntry(record.value)
        if entry and entry.byAccount ~= account then
            done += 1
            silent += if entry.silent then 1 else 0
        end
    end
    noteSeen(player)
    if done == 0 then
        return nil
    end
    local silentText: Told.Value = if silent > 0 then Told.make("away.silent", { count = silent }) else ""
    return Told.make("away.done", { count = done, silent = silentText })
end

local function stopSending(player: ServerPlayer)
    readers[player.matchId] = nil
end

return table.freeze({
    add = add,
    countReport = countReport,
    sendPage = sendPage,
    newest = newest,
    whileAway = whileAway,
    refusal = refusal,
    noteSeen = noteSeen,
    stopSending = stopSending,
    isOwner = isOwner,
})
