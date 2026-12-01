--!strict

-- ============================================================
-- Admin: how many kicks, bans, and slays an hour
-- ============================================================
-- Each staff member may kick, ban, or slay as many people in an hour
-- as their limits say (admin:kicks_per_hour, bans_per_hour,
-- slays_per_hour, from their rank's or roles' limits in admin.toml).
-- Nobody is limited until a rank or role says so. The server window
-- is never limited. Counts are kept by account, so leaving and coming
-- back doesn't start them over, and they go when the server stops.
-- ============================================================

local Told = require("../../shared/told")

local HOUR_SECONDS = 3600

local LIMIT_OF: { [string]: string } = table.freeze({
    kick = `{Mod.id}:kicks_per_hour`,
    ban = `{Mod.id}:bans_per_hour`,
    slay = `{Mod.id}:slays_per_hour`,
} :: { [string]: string })

-- "You can kick 5 times an hour here", by action, with its plural.
local REACHED: { [string]: string } = table.freeze({
    kick = "limit.kicks",
    ban = "limit.bans",
    slay = "limit.slays",
} :: { [string]: string })

-- When each counted action was, by action and account.
local done: { [string]: { number } } = {}

local function keyOf(actor: ServerPlayer, what: string): string
    return `{what}:{actor.accountId or actor.matchId}`
end

-- The times within the last hour, older ones dropped.
local function recent(key: string): { number }
    local now = os.time()
    local kept: { number } = {}
    for _, at in done[key] or {} do
        if now - at < HOUR_SECONDS then
            table.insert(kept, at)
        end
    end
    done[key] = kept
    return kept
end

-- Why the actor can't do this now, or nil.
local function problem(actor: ServerPlayer?, what: string): Told.Said?
    local limit = LIMIT_OF[what]
    if not actor or not limit then
        return nil
    end
    local most = actor:limit(limit)
    if #recent(keyOf(actor, what)) < most then
        return nil
    end
    return Told.make(REACHED[what], { count = most })
end

local function note(actor: ServerPlayer?, what: string)
    if actor and LIMIT_OF[what] then
        table.insert(recent(keyOf(actor, what)), os.time())
    end
end

return table.freeze({ problem = problem, note = note })
