--!strict

-- ============================================================
-- Admin: the admin log
-- ============================================================
-- Every kick, ban, mute, teleport, clean-up, map change, and rank
-- change is written down with who did it, to whom, and why.
--
-- Two copies, for two readers:
--   * Log.record adds the line to a file in the server folder
--     (logs/admin-2026-11.txt, one file a month). Only the server
--     writes it, nothing in the game can change or delete a line,
--     and the host can read it any time.
--   * The newest lines are also kept with Storage, so admins with
--     the see_log power can read them on the menu's Log page.
--
-- Names and ids go in as written; Log.record turns any line breaks
-- into spaces, so nobody can fake a line by naming themselves
-- "Bea\nSam banned everyone".
--
-- What's done to a person or the world also goes in the log every
-- player can read (publish, in modules/public_log.luau), with names
-- only. A silent action is marked (silent) in both.
-- ============================================================

local PublicLog = require("./public_log")
local Silence = require("./silence")

local STORAGE_KEY = "log"
local MOST_KEPT = 100

local function kept(): { string }
    local lines: { string } = {}
    for _, line in Storage.get(STORAGE_KEY, {} :: { JsonValue }) do
        if type(line) == "string" then
            table.insert(lines, line)
        end
    end
    return lines
end

-- Who did it, in the log: their name and account id, or the server
-- window.
local function who(player: ServerPlayer?): string
    if not player then
        return "The server window"
    end
    return `{player.name} ({player.accountId or "no id"})`
end

local function record(written: string)
    local text = if Silence.isOn() then `{written} (silent)` else written
    Log.record(text)
    local lines = kept()
    table.insert(lines, `{os.date("!%Y-%m-%d %H:%M")} UTC  {text}`)
    local saved: { JsonValue } = {}
    for index = math.max(1, #lines - MOST_KEPT + 1), #lines do
        table.insert(saved, lines[index])
    end
    Storage.set(STORAGE_KEY, saved)
end

-- The newest lines first, at most count of them.
local function recent(count: number): { string }
    local lines = kept()
    local newest = {}
    for index = #lines, math.max(1, #lines - count + 1), -1 do
        table.insert(newest, lines[index])
    end
    return newest
end

-- did is what players read after the name: "kicked Sam: griefing".
local function publish(actor: ServerPlayer?, did: string)
    PublicLog.add(actor, did)
end

return table.freeze({
    who = who,
    record = record,
    recent = recent,
    publish = publish,
})
