--!strict

local GREETING_FILE = "greeting.txt"
local EXPORT_FILE = "visits.csv"
local DEFAULT_GREETING = "Welcome back"
local MOST_EXPORTED = 1000

Sql.run([[
    CREATE TABLE IF NOT EXISTS visits (
        account TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        visits INTEGER NOT NULL,
        last_seen TEXT NOT NULL
    )
]])

local function greeting(): string
    local read = Files.read(GREETING_FILE)
    if read.text == nil then
        return DEFAULT_GREETING
    end
    local firstLine = string.match(read.text, "[^\r\n]+")
    return firstLine or DEFAULT_GREETING
end

local function noteVisit(player: ServerPlayer): number
    local account = player.accountId
    if account == nil then
        return 0
    end
    local noted = Sql.run(
        [[
        INSERT INTO visits (account, name, visits, last_seen) VALUES (:account, :name, 1, :now)
        ON CONFLICT (account) DO UPDATE SET visits = visits + 1, name = :name, last_seen = :now
        RETURNING visits
        ]],
        { account = account, name = player.name, now = os.date("!%Y-%m-%d %H:%M") :: string }
    )
    if noted.problem then
        Log.warn(noted.problem)
        return 0
    end
    local row = noted.rows[1]
    return if row then row.visits :: number else 0
end

Events.PlayerJoined:connect(function(player: ServerPlayer)
    local visits = noteVisit(player)
    Log.info(`{greeting()}, {player.name}! Visit number {visits}.`)
end)

local function csvField(text: string): string
    local escaped = string.gsub(text, '"', '""')
    return `"{escaped}"`
end

Console.command("visits_export", { help = "visits_export: write visits.csv for a spreadsheet" }, function()
    local found = Sql.run(
        "SELECT name, visits, last_seen FROM visits ORDER BY visits DESC LIMIT ?",
        { MOST_EXPORTED }
    )
    local lines = { "name,visits,last_seen" }
    for _, row in found.rows do
        table.insert(lines, `{csvField(row.name :: string)},{row.visits},{row.last_seen}`)
    end
    local written = Files.write(EXPORT_FILE, table.concat(lines, "\n") .. "\n")
    Log.info(written.problem or `Wrote {#found.rows} players to {EXPORT_FILE}.`)
end)
