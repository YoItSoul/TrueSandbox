--!strict

-- ============================================================
-- Traitor: bodies
-- ============================================================
-- Nobody is told who died. A body lies where its player fell, and
-- whoever searches it (look at it and press use) tells everyone who
-- it was, their role, and how they died. The inspector also learns
-- how long ago, and with what. Until a body is found, the scoreboard
-- still says "Alive".
--
-- Deaths are kept secret during a round (Players.setSecrets, set
-- by round.luau; the warm-up doesn't hide them): a player's game
-- only hears of a death once that player could see the body, so a
-- cheat can't list the dead. Finding a body tells everyone
-- (player:revealDeath), and so does the end of the round. Only found
-- bodies are sent to everyone, with their names and roles.
-- "traitor:body_found" { matchId, finder } is posted on the server, and
-- "traitor:search" { player } searches for another mod's player.
-- ============================================================

local Shared = require("../shared/traitor")
local Roles = require("./modules/roles")
local BodySearch = require("../shared/body_search")
local WeaponWords = require("./modules/weapon_words")

-- A person's position is the middle of their body; a body lies this far below it.
local BODY_BELOW_MIDDLE = 0.75
local EVERYONE: ValueOptions = { visibleTo = "everyone" }

local ROLE_WORDS = { crew = "crew", traitor = "a traitor", inspector = "the inspector" }
local HOW: { [string]: string } = {
    bullet = "shot",
    projectile = "shot",
    explosion = "blown up",
    melee = "beaten or cut down",
    prop = "crushed",
}

type Body = {
    matchId: string,
    name: string,
    role: string,
    position: vector,
    diedAt: number,
    how: string,
    weapon: string,
    found: boolean,
}

local bodies: { Body } = {}
local isPlaying = false

local function setStatus(player: ServerPlayer, text: string)
    player:setValue("traitor:status", text, EVERYONE)
end

-- Where a body is now: bodies can be dragged (the carry tool).
local function spotOf(body: Body): vector
    local player = Players.get(body.matchId)
    if not player or player.isAlive then
        return body.position
    end
    local handle = player.bodyAnchor
    return if handle then handle.position else player.position - vector.create(0, BODY_BELOW_MIDDLE, 0)
end

local function publish()
    local matchIds, positions, names, roles = {}, {}, {}, {}
    for _, body in bodies do
        if body.found then
            table.insert(matchIds, body.matchId)
            table.insert(positions, spotOf(body))
            table.insert(names, body.name)
            table.insert(roles, body.role)
        end
    end
    Net.broadcast(Shared.Bodies, { matchIds = matchIds, positions = positions, names = names, roles = roles })
end

Messages.listen("traitor:phase", function(data: any)
    isPlaying = data.phase == Shared.PLAYING
    if data.phase == Shared.PREPARING or data.phase == Shared.WAITING or data.phase == Shared.WARM_UP then
        bodies = {}
        publish()
        for _, player in Players.all() do
            setStatus(player, "Alive")
        end
    elseif data.phase == Shared.OVER then
        -- Everything comes out at the end.
        for _, body in bodies do
            local player = Players.get(body.matchId)
            if player then
                setStatus(player, "Dead")
                player:revealDeath()
            end
        end
    end
end)

Events.PlayerJoined:connect(function(player)
    setStatus(player, if isPlaying then "Watching" else "Alive")
    publish()
end)

-- A body goes with its player when they leave: their ragdoll does, so
-- nobody searches an empty floor and no name hangs over nothing.
Events.PlayerLeft:connect(function(player)
    for index, body in bodies do
        if body.matchId == player.matchId then
            table.remove(bodies, index)
            publish()
            return
        end
    end
end)

Events.PlayerDied:connect(function(player, hit)
    local role = Roles.of(player.matchId)
    if not isPlaying or not role then
        return
    end
    local weapon = if hit and hit.weapon then hit.weapon.name else ""
    local body: Body = {
        matchId = player.matchId,
        name = player.name,
        role = role,
        position = player.position - vector.create(0, BODY_BELOW_MIDDLE, 0),
        diedAt = Timers.now(),
        how = if hit then HOW[hit.kind] or "killed" else "killed",
        weapon = weapon,
        found = false,
    }
    table.insert(bodies, body)
end)

-- The body the player looks at, close enough to reach, with nothing
-- solid in between (shared/body_search.luau).
local function bodyInSight(player: ServerPlayer): Body?
    local nearest: Body? = nil
    local nearestDistance = BodySearch.REACH
    for _, body in bodies do
        local dead = Players.get(body.matchId)
        local distance = BodySearch.distance(player, spotOf(body), if dead and not dead.isAlive then dead else nil)
        if distance and distance < nearestDistance then
            nearest, nearestDistance = body, distance
        end
    end
    return nearest
end

-- The inspector's game is told; "traitor:clue" says the same on the
-- server, for a bot inspector, which has no game.
-- "4 seconds", "1 minute": how long ago, the way a person says it.
local function agoText(seconds: number): string
    local count, unit = seconds, "second"
    if seconds >= 60 then
        count, unit = math.floor(seconds / 60), "minute"
    end
    return if count == 1 then `1 {unit}` else `{count} {unit}s`
end

local function tellInspector(inspector: ServerPlayer, body: Body)
    local seconds = math.floor(Timers.now() - body.diedAt)
    local weapon = WeaponWords.aWeapon(body.weapon)
    local with = if weapon then `, by {weapon}` else ""
    Net.sendTo(Shared.Clue, inspector, { text = `{body.name} died {agoText(seconds)} ago{with}.` })
    Messages.post("traitor:clue", {
        player = inspector.matchId,
        matchId = body.matchId,
        seconds = seconds,
        weapon = body.weapon,
    })
end

local function search(player: ServerPlayer)
    if not isPlaying or not player.isAlive then
        return
    end
    local body = bodyInSight(player)
    if not body then
        return
    end
    -- Who it was comes first, then what only the inspector learns.
    if not body.found then
        body.found = true
        local dead = Players.get(body.matchId)
        if dead then
            setStatus(dead, "Dead")
            dead:revealDeath()
        end
        publish()
        Messages.post("chat:say", { text = `{player.name} found {body.name}'s body: {ROLE_WORDS[body.role] or body.role}, {body.how}.` })
        Messages.post("traitor:body_found", { matchId = body.matchId, finder = player.matchId })
    end
    if Roles.of(player.matchId) == Roles.INSPECTOR then
        tellInspector(player, body)
    end
end

Events.PlayerUsed:connect(function(player, used)
    if not used then
        search(player)
    end
end)

-- Another mod's player (a bot, say) searches the body they look at:
-- "traitor:search" { player = matchId }.
Messages.listen("traitor:search", function(data: any)
    local player = if type(data) == "table" and type(data.player) == "string" then Players.get(data.player) else nil
    if player then
        search(player)
    end
end)

-- The scoreboard shows who's alive (as far as anyone knows) instead of
-- kills and deaths, which would give the dead away.
-- The warm-up shows kills and deaths instead.
local function showColumns(isWarmingUp: boolean)
    Messages.post("scoreboard:columns", { columns = if isWarmingUp then Shared.WARM_UP_COLUMNS else Shared.ROUND_COLUMNS })
end

showColumns(false)
Messages.listen("traitor:phase", function(data: any)
    showColumns(data.phase == Shared.WARM_UP)
end)
