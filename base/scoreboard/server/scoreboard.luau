--!strict

-- ============================================================
-- The scoreboard: keeping count
-- ============================================================
-- Kills, deaths, and ping for every player, kept as player values
-- everyone can read ("scoreboard:kills", "scoreboard:deaths",
-- "scoreboard:ping"), so the scoreboard on every screen shows the
-- same numbers. Killing yourself counts as a death, not a kill.
--
-- A game mode can count its own way (points for a goal, say) by
-- setting these values itself, and pick the columns with
-- "scoreboard:columns" (see client/scoreboard.luau). When no column
-- shows kills or deaths, they aren't counted at all, so a mode that
-- keeps deaths secret doesn't hand them to every player's game.
-- ============================================================

local EVERYONE: ValueOptions = { visibleTo = "everyone" }
local counted = { ["scoreboard:kills"] = true, ["scoreboard:deaths"] = true }
local MILLISECONDS_PER_SECOND = 1000

-- The ping column shows whole milliseconds, the way players are used to reading it.
local function pingMilliseconds(player: ServerPlayer): number
    return math.round(player.pingSeconds * MILLISECONDS_PER_SECOND)
end

Messages.listen("scoreboard:columns", function(data: any)
    if type(data) ~= "table" or type(data.columns) ~= "table" then
        return
    end
    local shown: { [string]: boolean } = {}
    for _, column in data.columns do
        if type(column) == "table" and type(column.value) == "string" then
            shown[column.value] = true
        end
    end
    for key in counted do
        counted[key] = shown[key] == true
        if not counted[key] then
            for _, player in Players.all() do
                player:setValue(key, nil)
            end
        end
    end
end)

local function bump(player: ServerPlayer, key: string)
    if not counted[key] then
        return
    end
    player:setValue(key, player:getValue(key, 0) + 1, EVERYONE)
end

Events.PlayerJoined:connect(function(player)
    for key, isCounted in counted do
        if isCounted then
            player:setValue(key, 0, EVERYONE)
        end
    end
    player:setValue("scoreboard:ping", pingMilliseconds(player), EVERYONE)
end)

Events.PlayerDied:connect(function(player, hit)
    bump(player, "scoreboard:deaths")
    -- The attacker can be a player or a character a mod runs; only
    -- players are on the scoreboard.
    local attacker: any = if hit then hit.attacker else nil
    local killer: ServerPlayer? = if attacker and typeof(attacker) ~= "Character" then attacker else nil
    if killer and killer.matchId ~= player.matchId then
        bump(killer, "scoreboard:kills")
    end
end)

-- Ping changes all the time; once a second is plenty.
Timers.every(1, function()
    for _, player in Players.all() do
        player:setValue("scoreboard:ping", pingMilliseconds(player), EVERYONE)
    end
end)
