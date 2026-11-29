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
-- This is not the game's own report window (UI.report). That one goes to
-- the True Sandbox safety team, for things that are unsafe anywhere,
-- and no mod can change it. Every answer here points to it.
--
-- To stop floods: one report every 30 seconds from each player, and
-- the same person can't be reported by the same player twice in
-- five minutes. The newest 50 are kept.
--
-- Appeals from banned players come here too. A banned player can
-- send one from their ban screen (when server.toml has
-- appeal_form = true); the engine keeps it with the ban in bans.txt
-- and fires Events.BanAppealed. It waits here next to what the ban
-- was, with Unban for admins who can lift bans. The ban's private
-- note only reaches admins who can ban or unban, as on the Bans page.
-- ============================================================

local AdminLog = require("./admin_log")
local Ranks = require("./ranks")
local Telling = require("./telling")
local Shared = require("../../shared/reports")

-- For an appeal, what the ban was.
type BanFacts = { key: string, reason: string, by: string, when: string, ends: string, note: string }

type Report = { id: number, line: string, targetMatchId: string, dealtBy: string, ban: BanFacts? }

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
        saved[#saved + 1] = { id = report.id, line = report.line, dealtBy = report.dealtBy, ban = ban }
    end
    Storage.set(STORAGE_KEY, saved)
end

local function waiting(): number
    local count = 0
    for _, report in reports do
        count += if report.dealtBy == "" then 1 else 0
    end
    return count
end

-- ============================================================
-- 1. Sending one
-- ============================================================

local function floodProblem(reporter: ServerPlayer, target: ServerPlayer?): string?
    local aboutKey = `{reporter.matchId}>{if target then target.matchId else ""}`
    if betweenReports:secondsLeft(reporter) > 0 then
        return "You sent a report a moment ago. The admins have it."
    elseif target and aboutSamePerson:secondsLeft(aboutKey) > 0 then
        return `You reported {target.name} a few minutes ago. The admins have it.`
    end
    betweenReports:take(reporter)
    aboutSamePerson:take(aboutKey)
    return nil
end

local function keep(line: string, target: ServerPlayer?, ban: BanFacts?): Report
    local newest = reports[1]
    local report = {
        id = if newest then newest.id + 1 else 1,
        line = line,
        targetMatchId = if target then target.matchId else "",
        dealtBy = "",
        ban = ban,
    }
    table.insert(reports, 1, report)
    while #reports > MOST_KEPT do
        table.remove(reports)
    end
    save()
    return report
end

local function report(reporter: ServerPlayer?, target: ServerPlayer?, typed: string): string
    local text = string.sub(typed, 1, LONGEST_TEXT)
    if not reporter then
        return "Reports come from players. The server window can just act."
    elseif text == "" then
        return "Say what happened: report <player> <what happened>."
    elseif target == reporter then
        return "You can't report yourself."
    end
    local problem = floodProblem(reporter, target)
    if problem then
        return problem
    end
    local about = if target then ` about {target.name}` else ""
    local line = `{os.date("!%Y-%m-%d %H:%M")} UTC, {reporter.name}{about}: {text}`
    keep(line, target)
    AdminLog.record(`{AdminLog.who(reporter)} reported{if target then " " .. AdminLog.who(target) else ""}: {text}`)
    local reached = 0
    for _, player in Players.all() do
        if Telling.isStaff(player) and player ~= target then
            Messages.post("chat:tell", { matchId = player.matchId, text = `Report from {reporter.name}{about}: {text}` })
            Net.sendTo(Shared.Arrived, player, { text = `{reporter.name}{about}: {text}` })
            reached += 1
        end
    end
    if reached == 0 then
        return `No admins are on right now. Your report waits for them. {SAFETY_TEAM}`
    end
    return `Sent to the {reached} admin{if reached == 1 then "" else "s"} on now. {SAFETY_TEAM}`
end

-- ============================================================
-- 2. Appeals
-- ============================================================

local function appeal(ban: Ban)
    local name = Telling.bannedName(ban)
    local said = ban.appeal or ""
    local line = `{os.date("!%Y-%m-%d %H:%M")} UTC, appeal from {name}: {said}`
    keep(line, nil, {
        key = ban.accountId or "",
        reason = ban.reason,
        by = ban.by or "",
        when = ban.when,
        ends = if ban.expires then Telling.readableTime(ban.expires) else "never",
        note = ban.note or "",
    })
    AdminLog.record(`{name} ({ban.accountId or "banned by address"}) appealed their ban for {ban.reason}: {said}`)
    local told = `Appeal from {name}, banned for {ban.reason}: {said}`
    for _, player in Players.all() do
        if Telling.isStaff(player) then
            Messages.post("chat:tell", { matchId = player.matchId, text = told })
            Net.sendTo(Shared.Arrived, player, { text = told })
        end
    end
end

-- ============================================================
-- 3. For admins
-- ============================================================

-- What an appealed ban was. The note is private, so only admins who
-- can ban or unban see it.
local function detailsOf(ban: BanFacts, asker: ServerPlayer): string
    local by = if ban.by ~= "" then ` by {ban.by}` else ""
    local seesNote = Ranks.has(asker, "ban") or Ranks.has(asker, "unban")
    local note = if seesNote and ban.note ~= "" then `. Note: {ban.note}` else ""
    return `Banned on {ban.when}{by} for {ban.reason}, ends {ban.ends}{note}`
end

local function sendList(asker: ServerPlayer)
    local lists = { ids = {}, lines = {}, targetIds = {}, isDealtWith = {}, details = {}, banKeys = {} }
    for _, entry in reports do
        local isHere = entry.targetMatchId ~= "" and Players.get(entry.targetMatchId) ~= nil
        table.insert(lists.ids, entry.id)
        local dealt = if entry.dealtBy ~= "" then `  (dealt with by {entry.dealtBy})` else ""
        table.insert(lists.lines, entry.line .. dealt)
        table.insert(lists.targetIds, if isHere then entry.targetMatchId else "")
        table.insert(lists.isDealtWith, entry.dealtBy ~= "")
        table.insert(lists.details, if entry.ban then detailsOf(entry.ban, asker) else "")
        table.insert(lists.banKeys, if entry.ban then entry.ban.key else "")
    end
    Net.sendTo(Shared.List, asker, lists)
end

local function dealWith(actor: ServerPlayer, id: number): string
    for _, entry in reports do
        if entry.id == id and entry.dealtBy == "" then
            entry.dealtBy = actor.name
            save()
            AdminLog.record(`{AdminLog.who(actor)} dealt with the report: {entry.line}`)
            return "Marked as dealt with."
        end
    end
    return "That report is gone, or already dealt with."
end

local function listWaiting(caller: ServerPlayer?): string
    if caller and not Telling.isStaff(caller) then
        return "Only admins see reports. Type /report <player> <what happened> to send one."
    end
    local lines = {}
    for _, entry in reports do
        if entry.dealtBy == "" and #lines < 5 then
            table.insert(lines, entry.line)
        end
    end
    if #lines == 0 then
        return "No reports are waiting."
    end
    return `{waiting()} waiting. Newest: {table.concat(lines, if caller then "; " else "\n")}`
end

-- An admin joining hears how many are waiting.
local function remind(player: ServerPlayer)
    local count = waiting()
    if count > 0 and Telling.isStaff(player) then
        local plural = if count == 1 then " is" else "s are"
        local text = `{count} report{plural} waiting. Open the admin menu (F3, or type admin in the console), then Reports.`
        Messages.post("chat:tell", { matchId = player.matchId, text = text })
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
            sendList(actor)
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
})
