--!strict

-- ============================================================
-- Admin: reports to this server's admins
-- ============================================================
--   report <player> <what happened>   from anyone, in chat or from
--                                     the scoreboard's menu
--   reports                           the ones waiting (admins)
--
-- A report reaches every admin on right away (a line in their chat
-- and a card), and waits on the admin menu's Reports page for those
-- who aren't. Only admins and the reporter ever see it: telling
-- everyone would warn a cheater to stop.
--
-- A report about a staff member goes up, never sideways: only to
-- staff who outrank them, never to the one reported. Nobody outranks
-- the top rank (the owner), so a report about them goes to the other
-- top-rank staff, as "Someone reported...", without the reporter's
-- name: only staff above someone see who reported them. Players never
-- see who reported whom. And the public admin log counts reports
-- about each staff member this week, the owner too, with no reporter
-- named, so a pattern shows to everyone (modules/public_log.luau).
--
-- This is not the game's own report window (UI.report). That one goes to
-- the True Sandbox safety team, for things that are unsafe anywhere,
-- and no mod can change it. Every answer here points to it.
--
-- To stop floods: one report every 30 seconds from each player, and
-- the same person can't be reported by the same player twice in
-- five minutes. The newest 50 are kept.
--
-- Staff take a report on with Claim on the Reports page: the others
-- then see "(Bea is handling this)" on it, so two admins don't chase
-- the same griefer. The admin file notes it. A claim ends when the
-- report is dealt with, when the claimer lets it go, or when they
-- leave; claims aren't kept when the server restarts.
--
-- Appeals from banned players come here too. A banned player can
-- send one from their ban screen (when server.toml has
-- appeal_form = true); the engine keeps it with the ban in bans.txt
-- and fires Events.BanAppealed. It waits here next to what the ban
-- was, with Unban for admins who can lift bans. The ban's private
-- note only reaches admins who can ban or unban, as on the Bans page.
-- ============================================================

local AdminLog = require("./admin_log")
local PublicLog = require("./public_log")
local Ranks = require("./ranks")
local Telling = require("./telling")
local Told = require("../../shared/told")
local Shared = require("../../shared/reports")

-- For an appeal, what the ban was.
type BanFacts = { key: string, reason: string, by: string, when: string, ends: string, note: string }

-- line is how it reads to staff above the one reported. A report
-- about someone keeps who reported, who it's about, and what they
-- said apart too, so the reporter can be left out for staff who
-- aren't above them (reports kept before that have only line).
type About = { reporter: string, account: string, name: string, said: string, when: string, level: number }

type Report = { id: number, line: string, targetMatchId: string, dealtBy: string, ban: BanFacts?, about: About? }

-- Who's handling a report, by its id. Not kept between restarts.
type Claim = { name: string, matchId: string }

local claims: { [number]: Claim } = {}

local STORAGE_KEY = "reports"
local MOST_KEPT = 50
local LONGEST_TEXT = 300
local BETWEEN_REPORTS_SECONDS = 30
local SAME_PERSON_SECONDS = 300
local SAFETY_TEAM = "For something unsafe, like a threat or a child at risk, pick Report to True Sandbox on the scoreboard, or type report in the console: that goes to the True Sandbox safety team."

-- How long each reporter waits between reports, and between two about
-- the same player, on the game's clock.
local betweenReports = Timers.cooldown(BETWEEN_REPORTS_SECONDS)
local aboutSamePerson = Timers.cooldown(SAME_PERSON_SECONDS)

local function text(value: any): string
    return if type(value) == "string" then value else ""
end

local function readBan(saved: any): BanFacts?
    if type(saved) ~= "table" then
        return nil
    end
    return {
        key = text(saved.key),
        reason = text(saved.reason),
        by = text(saved.by),
        when = text(saved.when),
        ends = text(saved.ends),
        note = text(saved.note),
    }
end

local function readAbout(saved: any): About?
    if type(saved) ~= "table" or type(saved.account) ~= "string" then
        return nil
    end
    return {
        reporter = text(saved.reporter),
        account = saved.account,
        name = text(saved.name),
        said = text(saved.said),
        when = text(saved.when),
        level = if type(saved.level) == "number" then saved.level else 0,
    }
end

local function readReports(): { Report }
    local list: { Report } = {}
    for _, entry in Storage.get(STORAGE_KEY, {} :: { any }) do
        if type(entry) == "table" and type(entry.id) == "number" and type(entry.line) == "string" then
            table.insert(list, {
                id = entry.id,
                line = entry.line,
                targetMatchId = "",
                dealtBy = text(entry.dealtBy),
                ban = readBan(entry.ban),
                about = readAbout(entry.about),
            })
        end
    end
    return list
end

local reports = readReports()

local function save()
    local saved: { JsonValue } = {}
    for _, report in reports do
        local ban: JsonValue? = if report.ban then table.clone(report.ban) :: any else nil
        local about: JsonValue? = if report.about then table.clone(report.about) :: any else nil
        saved[#saved + 1] = { id = report.id, line = report.line, dealtBy = report.dealtBy, ban = ban, about = about }
    end
    Storage.set(STORAGE_KEY, saved)
end

-- ============================================================
-- 1. Who may read a report about whom
-- ============================================================

local function topLevel(): number
    local top = Ranks.sorted()[1]
    return if top then top.level else 0
end

-- Staff above the one reported, or, for the top rank, the other
-- top-rank staff. Never the one reported.
local function mayRead(reader: ServerPlayer, about: About?): boolean
    if not Telling.isStaff(reader) then
        return false
    elseif not about then
        return true
    elseif about.account == reader.accountId then
        return false
    end
    local aboutLevel = about.level
    local readerLevel = Ranks.levelOf(reader)
    return readerLevel > aboutLevel or (aboutLevel >= topLevel() and readerLevel >= aboutLevel)
end

-- How a report reads to this reader: with the reporter's name only
-- for staff above the one reported.
local function lineFor(reader: ServerPlayer, report: Report): string
    local about = report.about
    if not about then
        return report.line
    end
    local isAbove = Ranks.levelOf(reader) > about.level
    local reporter = if isAbove then about.reporter else "Someone"
    return `{about.when}, {reporter} about {about.name}: {about.said}`
end

local function waiting(reader: ServerPlayer?): number
    local count = 0
    for _, report in reports do
        local isReadable = reader == nil or mayRead(reader, report.about)
        count += if report.dealtBy == "" and isReadable then 1 else 0
    end
    return count
end

-- ============================================================
-- 2. Sending one
-- ============================================================

local function floodProblem(reporter: ServerPlayer, target: ServerPlayer?): Told.Told?
    local aboutKey = `{reporter.matchId}>{if target then target.matchId else ""}`
    if betweenReports:secondsLeft(reporter) > 0 then
        return Told.make("You sent a report a moment ago. The admins have it.")
    elseif target and aboutSamePerson:secondsLeft(aboutKey) > 0 then
        return Told.make("You reported {name} a few minutes ago. The admins have it.", { name = target.name })
    end
    betweenReports:take(reporter)
    aboutSamePerson:take(aboutKey)
    return nil
end

local function keep(line: string, target: ServerPlayer?, ban: BanFacts?, about: About?): Report
    local newest = reports[1]
    local report = {
        id = if newest then newest.id + 1 else 1,
        line = line,
        targetMatchId = if target then target.matchId else "",
        dealtBy = "",
        ban = ban,
        about = about,
    }
    table.insert(reports, 1, report)
    while #reports > MOST_KEPT do
        table.remove(reports)
    end
    save()
    return report
end

-- The line a staff member reads in chat: with the reporter's name only
-- for staff above the one reported.
local function reportFrom(reader: ServerPlayer, reporter: ServerPlayer, about: About?, said: string): Told.Told
    if not about then
        return Told.make("Report from {reporter}: {said}", { reporter = reporter.name, said = said })
    end
    local isAbove = Ranks.levelOf(reader) > about.level
    local who: Told.Value = if isAbove then about.reporter else Told.make("Someone")
    return Told.make("Report from {reporter} about {name}: {said}", { reporter = who, name = about.name, said = about.said })
end

local function report(reporter: ServerPlayer?, target: ServerPlayer?, typed: string): Telling.Said
    local text = string.sub(typed, 1, LONGEST_TEXT)
    if not reporter then
        return Told.make("Reports come from players. The server window can just act.")
    elseif text == "" then
        return Told.make("Say what happened: report <player> <what happened>.")
    elseif target == reporter then
        return Told.make("You can't report yourself.")
    end
    local problem = floodProblem(reporter, target)
    if problem then
        return problem
    end
    local when = `{os.date("!%Y-%m-%d %H:%M")} UTC`
    local about: About? = if target
        then {
            reporter = reporter.name,
            account = target.accountId or target.matchId,
            name = target.name,
            said = text,
            when = when,
            level = Ranks.levelOf(target),
        }
        else nil
    local line = `{when}, {reporter.name}{if target then ` about {target.name}` else ""}: {text}`
    local kept = keep(line, target, nil, about)
    AdminLog.record(`{AdminLog.who(reporter)} reported{if target then " " .. AdminLog.who(target) else ""}: {text}`)
    if target and Telling.isStaff(target) then
        PublicLog.countReport(target)
    end
    local reached = 0
    for _, player in Players.all() do
        if mayRead(player, about) then
            local shown = string.match(lineFor(player, kept), "^.-UTC, (.*)$") or kept.line
            Telling.tellLine(player, reportFrom(player, reporter, about, text))
            Net.sendTo(Shared.Arrived, player, { text = shown })
            reached += 1
        end
    end
    if reached == 0 then
        return Told.make("No admins are on right now. Your report waits for them. {safety}", { safety = Told.make(SAFETY_TEAM) })
    end
    return Told.make("report.sent", { count = reached, safety = Told.make(SAFETY_TEAM) })
end

-- ============================================================
-- 3. Appeals
-- ============================================================

local function appeal(ban: Ban)
    local name = Telling.bannedName(ban)
    local said = ban.appeal or ""
    local line = `{os.date("!%Y-%m-%d %H:%M")} UTC, appeal from {name}: {said}`
    keep(line, nil, {
        key = ban.accountId or "",
        reason = ban.reason,
        by = ban.by or "",
        when = Telling.readableTime(ban.bannedAt),
        ends = if ban.expiresAt then Telling.readableTime(ban.expiresAt) else "never",
        note = ban.note or "",
    })
    AdminLog.record(`{name} ({ban.accountId or "banned by address"}) appealed their ban for {ban.reason}: {said}`)
    local shown = `Appeal from {name}, banned for {ban.reason}: {said}`
    local told = Told.make("Appeal from {name}, banned for {reason}: {said}", { name = name, reason = ban.reason, said = said })
    for _, player in Players.all() do
        if Telling.isStaff(player) then
            Telling.tellLine(player, told)
            Net.sendTo(Shared.Arrived, player, { text = shown })
        end
    end
end

-- ============================================================
-- 4. For admins
-- ============================================================

-- What an appealed ban was. The note is private, so only admins who
-- can ban or unban see it.
local function detailsOf(ban: BanFacts, asker: ServerPlayer): string
    local by = if ban.by ~= "" then ` by {ban.by}` else ""
    local seesNote = Ranks.has(asker, "ban") or Ranks.has(asker, "unban")
    local note = if seesNote and ban.note ~= "" then `. Note: {ban.note}` else ""
    return `Banned on {ban.when}{by} for {ban.reason}, ends {ban.ends}{note}`
end

-- After the line: who dealt with it, or who's handling it.
local function stateOf(entry: Report): string
    local claim = claims[entry.id]
    if entry.dealtBy ~= "" then
        return `  (dealt with by {entry.dealtBy})`
    elseif claim then
        return `  ({claim.name} is handling this)`
    end
    return ""
end

local function sendList(asker: ServerPlayer)
    local lists = { ids = {}, lines = {}, targetIds = {}, isDealtWith = {}, claims = {}, details = {}, banKeys = {} }
    for _, entry in reports do
        if not mayRead(asker, entry.about) then
            continue
        end
        local isHere = entry.targetMatchId ~= "" and Players.get(entry.targetMatchId) ~= nil
        table.insert(lists.ids, entry.id)
        local claim = claims[entry.id]
        table.insert(lists.lines, lineFor(asker, entry) .. stateOf(entry))
        table.insert(lists.targetIds, if isHere then entry.targetMatchId else "")
        table.insert(lists.isDealtWith, entry.dealtBy ~= "")
        table.insert(lists.claims, if not claim then "" elseif claim.matchId == asker.matchId then "you" else "other")
        table.insert(lists.details, if entry.ban then detailsOf(entry.ban, asker) else "")
        table.insert(lists.banKeys, if entry.ban then entry.ban.key else "")
    end
    Net.sendTo(Shared.List, asker, lists)
end

local function dealWith(actor: ServerPlayer, id: number): Told.Told
    for _, entry in reports do
        if entry.id == id and entry.dealtBy == "" and mayRead(actor, entry.about) then
            entry.dealtBy = actor.name
            claims[id] = nil
            save()
            AdminLog.record(`{AdminLog.who(actor)} dealt with the report: {entry.line}`)
            local whose = if entry.about then ` about {entry.about.name}` else ""
            AdminLog.publish(actor, `marked a report{whose} as dealt with`)
            return Told.make("Marked as dealt with.")
        end
    end
    return Told.make("That report is gone, or already dealt with.")
end

-- Every staff member here who has the Reports page sees a claim
-- change at once.
local function sendToStaff()
    for _, player in Players.all() do
        if Telling.isStaff(player) then
            sendList(player)
        end
    end
end

-- The report with that id, if it's still waiting and the actor may
-- read it.
local function waitingReport(actor: ServerPlayer, id: number): Report?
    for _, entry in reports do
        if entry.id == id and entry.dealtBy == "" and mayRead(actor, entry.about) then
            return entry
        end
    end
    return nil
end

local function letGo(actor: ServerPlayer, entry: Report): Told.Told
    local held = claims[entry.id]
    if not held or held.matchId ~= actor.matchId then
        return Told.make("You aren't handling that report.")
    end
    claims[entry.id] = nil
    AdminLog.record(`{AdminLog.who(actor)} let go of the report: {entry.line}`)
    return Told.make("You let it go. Someone else can take it on.")
end

local function claim(actor: ServerPlayer, id: number, wanted: boolean): Told.Told
    local entry = waitingReport(actor, id)
    if not entry then
        return Told.make("That report is gone, or already dealt with.")
    elseif not wanted then
        return letGo(actor, entry)
    end
    local held = claims[id]
    if held and held.matchId ~= actor.matchId then
        return Told.make("{name} is already handling that report.", { name = held.name })
    end
    claims[id] = { name = actor.name, matchId = actor.matchId }
    AdminLog.record(`{AdminLog.who(actor)} is handling the report: {entry.line}`)
    return Told.make("You're handling it. Other staff see your name on it.")
end

-- Someone leaving lets go of what they were handling.
local function forget(player: ServerPlayer)
    local hadAny = false
    for id, held in claims do
        if held.matchId == player.matchId then
            claims[id] = nil
            hadAny = true
        end
    end
    if hadAny then
        sendToStaff()
    end
end

-- A waiting report as a staff member reads it in chat, with who's
-- handling it.
local function waitingLine(reader: ServerPlayer, entry: Report): Told.Said
    local about = entry.about
    local held = claims[entry.id]
    if not about then
        return if held then Told.make("{line}  ({by} is handling this)", { line = entry.line, by = held.name }) else entry.line
    end
    local isAbove = Ranks.levelOf(reader) > about.level
    local values: { [string]: Told.Value } = {
        when = about.when,
        reporter = if isAbove then about.reporter else Told.make("Someone"),
        name = about.name,
        said = about.said,
    }
    if not held then
        return Told.make("{when}, {reporter} about {name}: {said}", values)
    end
    values.by = held.name
    return Told.make("{when}, {reporter} about {name}: {said}  ({by} is handling this)", values)
end

-- Lines with "; " between, as the parts of one Told.
local function withSemicolons(lines: { Told.Said }): { Told.Said }
    local parts: { Told.Said } = {}
    for index, line in lines do
        local isLast = index == #lines
        table.insert(parts, if isLast then line elseif type(line) == "string" then line .. ";" else Told.make("{line};", { line = line }))
    end
    return parts
end

local function listWaiting(caller: ServerPlayer?): Telling.Said
    if caller and not Telling.isStaff(caller) then
        return Told.make("Only admins see reports. Type /report <player> <what happened> to send one.")
    end
    local lines: { Told.Said } = {}
    for _, entry in reports do
        local isReadable = caller == nil or mayRead(caller, entry.about)
        if entry.dealtBy == "" and isReadable and #lines < 5 then
            table.insert(lines, if caller then waitingLine(caller, entry) else entry.line .. stateOf(entry))
        end
    end
    if #lines == 0 then
        return Told.make("No reports are waiting.")
    elseif not caller then
        return `{waiting(caller)} waiting. Newest: {table.concat(lines :: { any }, "\n")}`
    end
    local parts = withSemicolons(lines)
    table.insert(parts, 1, Told.make("{number} waiting. Newest:", { number = waiting(caller) }))
    return Told.join(parts)
end

-- An admin joining hears how many are waiting.
local function remind(player: ServerPlayer)
    local count = waiting(player)
    if count > 0 and Telling.isStaff(player) then
        Telling.tellLine(player, Told.make("reports.waiting", { count = count }))
    end
end

local function listen()
    Net.listen(Shared.Send, function(reporter, sent)
        local target = if sent.matchId ~= "" then Players.get(sent.matchId) else nil
        Telling.tell(reporter, report(reporter, target, sent.text))
    end)
    Net.listen(Shared.DealtWith, function(actor, asked)
        if Telling.isStaff(actor) then
            Telling.tell(actor, dealWith(actor, asked.id))
            sendToStaff()
        end
    end)
    Net.listen(Shared.Claim, function(actor, asked)
        if Telling.isStaff(actor) then
            Telling.tell(actor, claim(actor, asked.id, asked.claim))
            sendToStaff()
        end
    end)
end

return table.freeze({
    report = report,
    appeal = appeal,
    sendList = sendList,
    listWaiting = listWaiting,
    remind = remind,
    listen = listen,
    forget = forget,
})
