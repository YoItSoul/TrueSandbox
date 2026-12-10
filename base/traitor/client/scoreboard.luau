--!strict

-- ============================================================
-- Traitor: what the scoreboard shows
-- ============================================================
-- Base's scoreboard (Tab) takes its columns, groups, tags, and note
-- from messages (the scoreboard's README lists them). Traitor sends:
--
--   - Columns: Standing (with a bar out of 100) and Ping during a
--     round; kills, deaths, and ping while warming up.
--   - Groups during a round, from each player's "traitor:status":
--     Alive, Missing, Confirmed dead, and Watching (joined mid-round).
--     Nobody is listed as dead until their body is found. Missing is
--     only for the dead: they hear of every death, so they see who's
--     dead but not found yet. The living never do.
--   - Tags: a role beside a name, only once this game may know it:
--     found bodies, the inspector (everyone knows them), your own
--     role, your fellow traitors if you're one, and everyone's at the
--     end of the round. And on your own row only, during a round in
--     which your standing changed, what it will be from the next round
--     on, like "55 next round" (server/standing.luau).
--   - The note: what the round is doing and its clock.
--
-- Role colors follow the player's colour-blind setting
-- (client/modules/role_colors.luau), and the role is always written
-- as a word too.
--
-- A game loads its mods a frame or more apart, and Base's scoreboard
-- may load after Traitor, so whatever Traitor posts before then never
-- reaches it. Every mod is loaded before the server adds this game's
-- player, so it all goes out again once LocalPlayer is there, and the
-- columns and groups go out again with every phase.
-- ============================================================

local Shared = require("../shared/traitor")
local RoleColors = require("./modules/role_colors")

local TAG_SET = "traitor_roles"
local NEXT_STANDING_TAG_SET = "traitor_next_standing"

local phase: string? = nil
local foundRoles: { [string]: string } = {}
local allyNames: { string } = {}
local revealedTraitors: { string } = {}
local revealedInspector = ""
local noteText, noteEndsAt = "", 0

local function showColumnsAndGroups(isWarmingUp: boolean)
    if isWarmingUp then
        Messages.post("scoreboard:columns", { columns = Shared.WARM_UP_COLUMNS })
        Messages.post("scoreboard:groups", { groups = {} })
        return
    end
    Messages.post("scoreboard:columns", { columns = Shared.ROUND_COLUMNS })
    Messages.post("scoreboard:groups", {
        value = "traitor:status",
        groups = {
            { id = "Alive", title = "Alive" },
            { id = "Missing", title = "Missing", from = "Alive" },
            { id = "Dead", title = "Confirmed dead" },
            { id = "Watching", title = "Watching" },
        },
    })
end

local function textOf(player: Player, key: string): string?
    local value = player:getValue(key)
    return if type(value) == "string" then value else nil
end

-- What this game may know of everyone's role, by matchId.
local function knownRoles(): { [string]: string }
    local roles: { [string]: string } = {}
    for _, player in Players.all() do
        if player:getValue("traitor:inspector") == true or player.name == revealedInspector then
            roles[player.matchId] = "inspector"
        elseif table.find(allyNames, player.name) or table.find(revealedTraitors, player.name) then
            roles[player.matchId] = "traitor"
        end
    end
    if LocalPlayer:isValid() then
        roles[LocalPlayer.matchId] = textOf(LocalPlayer, "traitor:role") or roles[LocalPlayer.matchId]
    end
    for matchId, role in foundRoles do
        roles[matchId] = role
    end
    return roles
end

local function showTags()
    local tags: { [string]: { text: string, color: Color } } = {}
    for matchId, role in knownRoles() do
        local title = Shared.ROLE_TITLES[role]
        if title then
            tags[matchId] = { text = title, color = RoleColors.forText(role) }
        end
    end
    Messages.post("scoreboard:tags", { id = TAG_SET, tags = tags })
end

-- Your own row only: the standing that counts from the next round, while
-- the one this round started with is still in effect.
local function showNextStanding()
    local tags: { [string]: { text: string, color: string } } = {}
    if LocalPlayer:isValid() then
        local now = LocalPlayer:getValue("traitor:standing")
        local nextRound = LocalPlayer:getValue("traitor:next_standing")
        if type(now) == "number" and type(nextRound) == "number" and nextRound ~= now then
            tags[LocalPlayer.matchId] = { text = `{nextRound} next round`, color = "muted" }
        end
    end
    Messages.post("scoreboard:tags", { id = NEXT_STANDING_TAG_SET, tags = tags })
end

local function startOver()
    table.clear(allyNames)
    table.clear(revealedTraitors)
    revealedInspector = ""
end

Net.listen(Shared.Round, function(data)
    showColumnsAndGroups(data.phase == Shared.WARM_UP)
    if data.phase == Shared.PREPARING or data.phase == Shared.WAITING or data.phase == Shared.WARM_UP then
        startOver()
    end
    phase = data.phase
    noteText, noteEndsAt = Shared.PHASE_NAMES[data.phase] or "", data.endsAt
    Messages.post("scoreboard:note", { text = noteText, endsAt = noteEndsAt })
    showTags()
end)

Net.listen(Shared.Bodies, function(data)
    table.clear(foundRoles)
    for index = 1, #data.matchIds do
        foundRoles[data.matchIds[index]] = data.roles[index] or ""
    end
    showTags()
end)

Net.listen(Shared.Allies, function(data)
    allyNames = table.clone(data.names)
    showTags()
end)

Net.listen(Shared.Reveal, function(data)
    revealedTraitors = table.clone(data.traitors)
    revealedInspector = data.inspector
    showTags()
end)

-- Roles arrive as values a moment after play starts.
local function watchValues(player: Player)
    player.valueChanged:connect(function(key: string)
        if key == "traitor:inspector" or key == "traitor:role" then
            showTags()
        elseif key == "traitor:standing" or key == "traitor:next_standing" then
            showNextStanding()
        end
    end)
end

Players.each(watchValues)
-- A new colour-blind choice changes the role colors.
Events.SettingsClosed:connect(showTags)

local function showAll()
    showColumnsAndGroups(phase == Shared.WARM_UP)
    Messages.post("scoreboard:note", { text = noteText, endsAt = noteEndsAt })
    showTags()
    showNextStanding()
end

local waitForPlayer: Connection? = nil
waitForPlayer = Events.Update:connect(function()
    local waiting = waitForPlayer
    if waiting and LocalPlayer:isValid() then
        waiting:disconnect()
        waitForPlayer = nil
        showAll()
    end
end)

showColumnsAndGroups(false)
