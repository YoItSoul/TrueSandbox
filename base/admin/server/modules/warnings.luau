--!strict

-- ============================================================
-- Admin: warnings
-- ============================================================
--   warn <player> <reason>   a note on their account they always see
--   warnings <player>        everything they've been warned for
--   unwarn <player>          takes back the newest one
--
-- Warnings are kept by account (Storage), so leaving doesn't wipe
-- them, and a warning given while someone is away (by id, or just
-- after they left) is shown the next time they join.
--
-- The warned player gets a card they have to close with "I
-- understand", and closing it marks the warning as seen, so admins
-- can tell it reached them.
--
-- [warnings] in admin.toml can kick or ban after enough of them.
-- That's off unless the host turns it on: a warning is a person's
-- judgment, and automatic punishment should be the host's choice.
-- Warnings older than forget_after_days (7 by default) stop
-- counting toward that, but stay in the history.
-- ============================================================

local Actions = require("./actions")
local AdminLog = require("./admin_log")
local Ranks = require("./ranks")
local Telling = require("./telling")
local Told = require("../../shared/told")
local Shared = require("../../shared/warnings")

export type Warning = { reason: string, by: string, when: number, seen: boolean }
type Record = { name: string, list: { Warning } }

local STORAGE_KEY = "warnings"
local LONGEST_REASON = 200
local DAY = 86400

-- ============================================================
-- 1. Keeping them
-- ============================================================

local function readWarning(entry: any): Warning?
    if type(entry) ~= "table" or type(entry.reason) ~= "string" or type(entry.when) ~= "number" then
        return nil
    end
    return {
        reason = entry.reason,
        by = if type(entry.by) == "string" then entry.by else "",
        when = entry.when,
        seen = entry.seen == true,
    }
end

local function readRecord(entry: any): Record?
    if type(entry) ~= "table" or type(entry.list) ~= "table" then
        return nil
    end
    local list: { Warning } = {}
    for _, item in entry.list do
        local warning = readWarning(item)
        if warning then
            table.insert(list, warning)
        end
    end
    return { name = if type(entry.name) == "string" then entry.name else "", list = list }
end

local function readAll(): { [string]: Record }
    local records: { [string]: Record } = {}
    for account, entry in Storage.get(STORAGE_KEY, {} :: { [any]: any }) do
        local record = if type(account) == "string" then readRecord(entry) else nil
        if record then
            records[account] = record
        end
    end
    return records
end

local records = readAll()

local function save()
    local saved: { [string]: JsonValue } = {}
    for account, record in records do
        local list: { JsonValue } = {}
        for _, warning in record.list do
            list[#list + 1] = { reason = warning.reason, by = warning.by, when = warning.when, seen = warning.seen }
        end
        saved[account] = { name = record.name, list = list }
    end
    Storage.set(STORAGE_KEY, saved)
end

-- How many still count: newer than forget_after_days (all of them
-- when that's 0).
local function activeCount(accountId: string): number
    local record = records[accountId]
    local forgetDays = Ranks.warningRules().forgetDays
    local since = if forgetDays > 0 then os.time() - forgetDays * DAY else 0
    local count = 0
    for _, warning in if record then record.list else {} do
        if warning.when >= since then
            count += 1
        end
    end
    return count
end

local function countTold(count: number): Told.Told
    local forgetDays = Ranks.warningRules().forgetDays
    if forgetDays > 0 then
        return Told.make("warnings.recent", { count = count, days = forgetDays })
    end
    return Told.make("warnings.count", { count = count })
end

local function timeText(when: number): string
    return os.date("!%Y-%m-%d %H:%M", when) .. " UTC"
end

-- ============================================================
-- 2. Telling the warned player
-- ============================================================

local function showCard(player: ServerPlayer, warning: Warning)
    local rules = Ranks.warningRules()
    Net.sendTo(Shared.Warned, player, {
        reason = warning.reason,
        by = warning.by,
        when = timeText(warning.when),
        count = activeCount(player.accountId or ""),
        kickAt = rules.kickAt,
        banAt = rules.banAt,
        forgetDays = rules.forgetDays,
    })
    Telling.tellLine(player, Told.make("{by} warned you: {reason}", { by = warning.by, reason = warning.reason }))
end

-- The newest warning they haven't seen yet, when they join.
local function showUnseen(player: ServerPlayer)
    local record = if player.accountId then records[player.accountId] else nil
    local list = if record then record.list else {}
    for index = #list, 1, -1 do
        if not list[index].seen then
            showCard(player, list[index])
            return
        end
    end
end

local function markSeen(player: ServerPlayer)
    local record = if player.accountId then records[player.accountId] else nil
    if not record then
        return
    end
    for _, warning in record.list do
        warning.seen = true
    end
    save()
end

-- ============================================================
-- 3. Warning, and what happens after enough
-- ============================================================

local function addWarning(actor: ServerPlayer?, accountId: string, name: string, reason: string): Warning
    local record = records[accountId] or { name = name, list = {} }
    record.name = name
    local warning = { reason = reason, by = Actions.byName(actor), when = os.time(), seen = false }
    table.insert(record.list, warning)
    records[accountId] = record
    save()
    return warning
end

local function actOnCount(target: ServerPlayer, count: number, newest: Warning)
    local rules = Ranks.warningRules()
    if rules.banAt > 0 and count >= rules.banAt then
        local note = `Reached {count} warnings. The newest: {newest.reason}`
        Actions.ban(nil, target, rules.banHours * 3600, "Other", note)
    elseif rules.kickAt > 0 and count >= rules.kickAt then
        Actions.kick(nil, target, `{count} warnings`)
    end
end

local function warn(actor: ServerPlayer?, target: ServerPlayer, typed: string): Telling.Said
    local reason = string.sub(typed, 1, LONGEST_REASON)
    local problem = Actions.gate(actor, "warn", target)
        or (if target == actor then Told.make("You can't warn yourself.") else nil)
        or (if reason == "" then Told.make("Say why: warn <player> <reason>.") else nil)
        or (if not target.accountId
            then Told.make("{name} has no account id, so a warning can't be kept.", { name = target.name })
            else nil)
    if problem then
        return problem
    end
    local account = target.accountId :: string
    local warning = addWarning(actor, account, target.name, reason)
    local count = activeCount(account)
    AdminLog.record(`{AdminLog.who(actor)} warned {AdminLog.who(target)} (warning {count}): {reason}`)
    AdminLog.publish(actor, `warned {target.name}: {reason}`)
    local told = Told.make("{by} warned {name}: {reason}", {
        by = Actions.byWho(actor),
        name = target.name,
        reason = reason,
    })
    Telling.tellOtherStaff(told, { actor, target })
    showCard(target, warning)
    actOnCount(target, count, warning)
    return Told.make("Warned {name}. {warnings}", { name = target.name, warnings = countTold(count) })
end

-- Someone who isn't here: the card waits for their next visit.
local function warnAccount(actor: ServerPlayer?, accountId: string, name: string, typed: string): Telling.Said
    local reason = string.sub(typed, 1, LONGEST_REASON)
    local problem: Telling.Said? = Actions.gate(actor, "warn", nil)
        or (if reason == "" then Told.make("Say why: warn <player> <reason>.") else nil)
    local rank = Ranks.rankOfAccount(accountId)
    if not problem and actor and rank and rank.level >= Ranks.levelOf(actor) then
        local key = "{name}'s rank is the same as yours or higher, so you can't warn them."
        problem = Told.make(key, { name = name })
    end
    if problem then
        return problem
    end
    addWarning(actor, accountId, name, reason)
    AdminLog.record(`{AdminLog.who(actor)} warned {name} ({accountId}), who isn't here: {reason}`)
    AdminLog.publish(actor, `warned {name}: {reason}`)
    return Told.make("Warned {name}. They'll see it when they next join.", { name = name })
end

local function unwarn(actor: ServerPlayer?, accountId: string, name: string): Telling.Said
    local problem = Actions.gate(actor, "warn", nil)
    local record = records[accountId]
    if problem or not record or #record.list == 0 then
        return problem or Told.make("{name} has no warnings.", { name = name })
    end
    local removed = table.remove(record.list) :: Warning
    save()
    AdminLog.record(`{AdminLog.who(actor)} took back {name}'s warning ({accountId}): {removed.reason}`)
    AdminLog.publish(actor, `took back {name}'s warning: {removed.reason}`)
    return Told.make("Took back {name}'s newest warning: {reason}", { name = name, reason = removed.reason })
end

local function newestFirst(accountId: string): { Warning }
    local record = records[accountId]
    local list: { Warning } = {}
    for index = if record then #record.list else 0, 1, -1 do
        table.insert(list, (record :: Record).list[index])
    end
    return list
end

-- Their warnings, newest first, one line each, for the menu and the
-- server window.
local function linesOf(accountId: string): { string }
    local lines: { string } = {}
    for _, warning in newestFirst(accountId) do
        local seen = if warning.seen then "" else " (not seen yet)"
        table.insert(lines, `{timeText(warning.when)}, by {warning.by}: {warning.reason}{seen}`)
    end
    return lines
end

-- The same lines for the warnings command, in each admin's language.
local function toldLinesOf(accountId: string): { Told.Told }
    local lines: { Told.Told } = {}
    for _, warning in newestFirst(accountId) do
        local key = if warning.seen
            then "{time}, by {by}: {reason}"
            else "{time}, by {by}: {reason} (not seen yet)"
        local values = { time = timeText(warning.when), by = warning.by, reason = warning.reason }
        table.insert(lines, Told.make(key, values))
    end
    return lines
end

local function listen()
    Net.listen(Shared.Seen, function(player)
        markSeen(player)
    end)
end

return table.freeze({
    warn = warn,
    warnAccount = warnAccount,
    unwarn = unwarn,
    linesOf = linesOf,
    toldLinesOf = toldLinesOf,
    activeCount = activeCount,
    showUnseen = showUnseen,
    listen = listen,
})
