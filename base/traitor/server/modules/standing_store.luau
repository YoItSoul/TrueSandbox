--!strict

-- ============================================================
-- Traitor: where standing is kept between matches
-- ============================================================
-- Standing is remembered by who a player is, not by this match, so
-- leaving, a new map, or the server restarting doesn't wipe it. It's
-- kept in Traitor's own SQL table on the server (Sql: the server's
-- data/traitor-sql.sqlite), which the host can open with any SQLite
-- tool. Players are keyed by their account (the same on every server),
-- or their id on this server when they have no account. Players with
-- neither, like bots, are never kept.
-- ============================================================

local StandingStore = {}

local isReady = false

local function ready(): boolean
    if isReady then
        return true
    end
    local made = Sql.run([[
        CREATE TABLE IF NOT EXISTS standing (
            player TEXT PRIMARY KEY,
            value REAL NOT NULL
        )
    ]])
    if made.problem then
        Log.warn(`Traitor can't keep standing between matches: {made.problem}`)
        return false
    end
    isReady = true
    return true
end

-- Who a player is for keeping their standing, or nil when they can't
-- be kept (no account and no id on this server).
function StandingStore.keyOf(player: ServerPlayer): string?
    if player.accountId then
        return `account:{player.accountId}`
    end
    return if player.serverId then `server:{player.serverId}` else nil
end

-- Whether a key is one keyOf gave, so it can be kept (a bot's matchId
-- can't).
function StandingStore.canKeep(key: string): boolean
    return string.sub(key, 1, 8) == "account:" or string.sub(key, 1, 7) == "server:"
end

-- The standing kept for this key, or nil when there's none.
function StandingStore.load(key: string): number?
    if not ready() then
        return nil
    end
    local found = Sql.run("SELECT value FROM standing WHERE player = ?", { key })
    local row = found.rows[1]
    local value = if row then row.value else nil
    return if type(value) == "number" then value else nil
end

-- Keeps each key's standing, all at once. Gives back the keys it
-- couldn't keep (another server writing the same file at that moment
-- answers "busy"), for the next save to try again.
function StandingStore.save(values: { [string]: number }): { string }
    local failed: { string } = {}
    if not next(values) then
        return failed
    end
    if not ready() then
        for key in values do
            table.insert(failed, key)
        end
        return failed
    end
    Sql.transaction(function()
        for key, value in values do
            local saved = Sql.run(
                "INSERT INTO standing (player, value) VALUES (?, ?) ON CONFLICT(player) DO UPDATE SET value = excluded.value",
                { key, value }
            )
            if saved.problem then
                table.insert(failed, key)
            end
        end
    end)
    return failed
end

return StandingStore
