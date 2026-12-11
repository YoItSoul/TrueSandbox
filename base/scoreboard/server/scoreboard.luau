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
--
-- Every value set for everyone goes to every player's game, so with
-- 500 players, each ping set once a second is 500 values to each of
-- 500 games. Ping wobbles by a few milliseconds all the time, and
-- nobody can tell 42 from 44 on the scoreboard. So a new ping is only
-- sent once it's moved by at least PING_STEP milliseconds and by at
-- least PING_SHARE of what's shown: 40 becomes 46 but not 43, and 200
-- becomes 221 but not 215. That's past the wobble, and the bars,
-- which step at 50, 100, and 150, are never far behind.
--
-- A busy server's pings swing by more than that, though, so at most
-- PINGS_PER_SECOND players are looked at each second, in turns: up to
-- 100 players each ping is looked at every second, at 500 every 5.
-- ============================================================

local EVERYONE: ValueOptions = { visibleTo = "everyone" }
local counted = { ["scoreboard:kills"] = true, ["scoreboard:deaths"] = true }
local MILLISECONDS_PER_SECOND = 1000
local PING = "scoreboard:ping"
local PING_STEP = 5
local PING_SHARE = 0.1
local PINGS_PER_SECOND = 100
local nextTurn = 1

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
    player:setValue(PING, pingMilliseconds(player), EVERYONE)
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

-- Whether the ping moved enough since `shown` to be worth sending.
local function hasMoved(ping: number, shown: any): boolean
    if type(shown) ~= "number" then
        return true
    end
    local moved = math.abs(ping - shown)
    return moved >= PING_STEP and moved >= PING_SHARE * shown
end

local function lookAtPing(player: ServerPlayer)
    local ping = pingMilliseconds(player)
    if hasMoved(ping, player:getValue(PING)) then
        player:setValue(PING, ping, EVERYONE)
    end
end

-- Each second the next PINGS_PER_SECOND players have their ping looked
-- at, and it's sent when it moved enough.
Timers.every(1, function()
    local everyone = Players.all()
    local count = #everyone
    if count == 0 then
        return
    end
    for turn = 0, math.min(PINGS_PER_SECOND, count) - 1 do
        lookAtPing(everyone[(nextTurn - 1 + turn) % count + 1])
    end
    nextTurn = (nextTurn - 1 + PINGS_PER_SECOND) % count + 1
end)
