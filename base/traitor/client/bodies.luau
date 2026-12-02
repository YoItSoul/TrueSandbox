--!strict

-- ============================================================
-- Traitor: bodies on screen
-- ============================================================
-- Look at a body and the prompt below the middle of the screen says
-- to search it (the server decides what you find). A found body shows
-- its name and role over it. The inspector's extra findings show for a
-- few seconds.
--
-- The server only sends the bodies that have been found. Any other
-- body is someone this game has been told is dead, which only happens
-- once you could see them lying there.
--
-- From the game's settings: with hints off there's no search prompt;
-- in streamer mode names show as "Player 3"; and in a colour-blind
-- mode the role colors change and the role is written next to the
-- name too.
-- ============================================================

local Shared = require("../shared/traitor")
local KeyPrompt = require("./modules/key_prompt")
local WorldTag = require("./modules/world_tag")

local SEARCH_REACH = 3
-- A person's position is the middle of their body; a body lies this far below it.
local BODY_BELOW_MIDDLE = 0.75
local SEARCH_CONE = math.cos(math.rad(45))
local LABEL_METERS = 12
local CLUE_SECONDS = 6

local phase: string = Shared.WAITING
Net.listen(Shared.Round, function(data)
    phase = data.phase
end)

type Body = { matchId: string, position: vector, name: string, role: string }

local bodies: { Body } = {}
-- Each found body's name floats over it on a small pill
-- (client/modules/world_tag.luau).
local tags: { WorldTag.WorldTag } = {}
-- The inspector's findings: a light card below the search prompt and
-- the carry tool's hint, in the theme's small text.
local clueCard = UI.panel({
    anchor = "center",
    offset = { x = 0, y = 230 },
    box = "card",
    clickThrough = true,
    visible = false,
})
local clue = UI.label({ parent = clueCard, text = "", role = "small", color = UI.getTheme().colors.text })
local use = Input.action("use")

Net.listen(Shared.Bodies, function(data)
    for _, tag in tags do
        WorldTag.destroy(tag)
    end
    table.clear(tags)
    bodies = {}
    for index = 1, #data.positions do
        local body: Body = {
            matchId = data.matchIds[index] or "",
            position = data.positions[index],
            name = data.names[index] or "",
            role = data.roles[index] or "",
        }
        table.insert(bodies, body)
        table.insert(tags, WorldTag.new())
    end
end)

Net.listen(Shared.Clue, function(data)
    clue.text = Players.shownText(data.text)
    clueCard:showFor(CLUE_SECONDS)
end)

-- Found bodies, and the dead this game knows of that nobody has found.
local function knownBodies(): { Body }
    local known = table.clone(bodies)
    local found: { [string]: boolean } = {}
    for _, body in bodies do
        found[body.matchId] = true
    end
    for _, player in Players.all() do
        local isSelf = player.matchId == LocalPlayer.matchId
        if not player.isAlive and not isSelf and not found[player.matchId] then
            table.insert(known, { matchId = player.matchId, position = player.position - vector.create(0, BODY_BELOW_MIDDLE, 0), name = "", role = "" })
        end
    end
    return known
end

local function bodyInSight(): Body?
    if phase ~= Shared.PLAYING or not LocalPlayer.isAlive then
        return nil
    end
    local nearest: Body? = nil
    local nearestDistance = SEARCH_REACH
    for _, body in knownBodies() do
        local toward = body.position - LocalPlayer.eyePosition
        local distance = vector.magnitude(toward)
        local isAhead = distance > 0 and vector.dot(toward / distance, LocalPlayer.lookDirection) >= SEARCH_CONE
        if isAhead and distance < nearestDistance then
            nearest, nearestDistance = body, distance
        end
    end
    return nearest
end

-- What a found body's label says: the name, and the role in words
-- too when colors alone might not tell them apart.
local function labelText(body: Body): string
    local name = Players.shownNameOf(body.matchId, body.name)
    local title = Shared.ROLE_TITLES[body.role]
    return if title and Accessibility.current().colorBlind ~= "off" then `{name}  ·  {title}` else name
end

Events.Update:connect(function()
    local body = if Accessibility.current().hints then bodyInSight() else nil
    if body then
        local whose = if body.name ~= "" then `{Players.shownNameOf(body.matchId, body.name)}'s body` else "the body"
        KeyPrompt.show(use.keyText or "Use", `to search {whose}`)
    else
        KeyPrompt.hide()
    end
    local eye = if LocalPlayer:isValid() then LocalPlayer.eyePosition else vector.zero
    for index, found in bodies do
        local tag = tags[index]
        if not tag then
            continue
        end
        -- Found bodies can be dragged; follow where this game last saw them put down.
        local player = Players.get(found.matchId)
        local lying = if player and not player.isAlive then player.position - vector.create(0, BODY_BELOW_MIDDLE, 0) else found.position
        local above = lying + vector.create(0, 0.9, 0)
        local spot = Cameras.toScreen(above)
        local isNear = vector.magnitude(above - eye) < LABEL_METERS
        if spot and isNear and found.name ~= "" then
            WorldTag.show(tag, labelText(found), found.role)
            WorldTag.place(tag, spot)
        else
            WorldTag.hide(tag)
        end
    end
end)

Events.SettingsClosed:connect(KeyPrompt.repaint)
