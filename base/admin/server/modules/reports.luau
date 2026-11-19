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
-- ============================================================

local AdminLog = require("./admin_log")
local Telling = require("./telling")
local Shared = require("../../shared/reports")

type Report = { id: number, line: string, targetMatchId: string, dealtBy: string }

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

local function readReports(): { Report }
    local list: { Report } = {}
    for _, entry in Storage.get(STORAGE_KEY, {} :: { any }) do
        if type(entry) == "table" and type(entry.id) == "number" and type(entry.line) == "string" then
            table.insert(list, {
                id = entry.id,
                line = entry.line,
                targetMatchId = "",
                dealtBy = if type(entry.dealtBy) == "string" then entry.dealtBy else "",
            })
        end
    end
    return list
end

local reports = readReports()

local function save()
    local saved: { JsonValue } = {}
    for _, report in reports do
        saved[#saved + 1] = { id = report.id, line = report.line, dealtBy = report.dealtBy }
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

local function keep(line: string, target: ServerPlayer?): Report
    local newest = reports[1]
    local report = {
        id = if newest then newest.id + 1 else 1,
        line = line,
        targetMatchId = if target then target.matchId else "",
        dealtBy = "",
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
-- 2. For admins
-- ============================================================

local function sendList(asker: ServerPlayer)
    local lists = { ids = {}, lines = {}, targetIds = {}, isDealtWith = {} }
    for _, entry in reports do
        local isHere = entry.targetMatchId ~= "" and Players.get(entry.targetMatchId) ~= nil
        table.insert(lists.ids, entry.id)
        local dealt = if entry.dealtBy ~= "" then `  (dealt with by {entry.dealtBy})` else ""
        table.insert(lists.lines, entry.line .. dealt)
        table.insert(lists.targetIds, if isHere then entry.targetMatchId else "")
        table.insert(lists.isDealtWith, entry.dealtBy ~= "")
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
        local text = `{count} report{plural} waiting. Open the admin menu (type admin in the console), then Reports.`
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
    sendList = sendList,
    listWaiting = listWaiting,
    remind = remind,
    listen = listen,
})
