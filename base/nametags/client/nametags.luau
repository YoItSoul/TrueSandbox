--!strict

-- ============================================================
-- Name tags
-- ============================================================
-- Other players' names float above their heads while you can see
-- them: close enough (RANGE) and nothing solid in the way. A name
-- hides once they're out of range or behind a wall, so it never
-- gives away where someone is.
--
-- Cameras.toScreen turns a point in the world into a spot on screen
-- (nil when it's behind you), and each name, with its pill, is moved
-- there every frame. Tags draw under the HUD and menus
-- (level = "world"), so a name never covers a HUD card.
--
-- With streamer mode on in the game's settings, tags say "Player 3"
-- instead of the name (player.shownName).
--
-- Muting someone's chat (the scoreboard's "Mute chat") hides what
-- they write, and a name is something they wrote too, so their tag
-- hides as well, until you unmute them. Muting only their voice
-- leaves the tag: you still see who's who.
-- ============================================================

local RANGE = 25 -- meters
local ABOVE_HEAD = vector.create(0, 0.35, 0)
-- How far above the top of the head (the body's head_top point) a tag sits.
local ABOVE_TOP = vector.create(0, 0.15, 0)
-- Each tag is the name on a small dark pill, so it reads against a
-- bright sky or a white wall. The pill is a solid canvas under the
-- label. The name is a little smaller than the game's HUD text
-- (sizes.hudText, which grows with the screen's height): 18 pixels at
-- 1080 high, so ten names over a crowd stay out of each other's way.
-- The pill and the room round the name grow with it.
-- Never under 13 pixels, the smallest the game's text gets.
local LEAST_TEXT = 13

type Sizes = { text: number, pill: number, sides: number, label: number }

local function sized(): Sizes
    local text = math.max(LEAST_TEXT, math.round(UI.getTheme().sizes.hudText * 0.85))
    return { text = text, pill = math.round(text * 1.45), sides = math.round(text * 0.6), label = text * 18 }
end

local size = sized()

-- ============================================================
-- In a crowd
-- ============================================================
-- Fifty people in a square would be fifty names on top of each
-- other. So only the nearest CLEAR show clearly, the next FADED
-- show faded, and the rest hide. A tag that would cover one already
-- shown hides too: nearer people go first, so it's always the
-- farther one that gives way. Ten names is about what you can take
-- in at a glance, and the nearest are the ones you'd talk to.
--
-- Each frame, the cheap checks go first and the costly ones only to
-- the few that can show:
--   1. Players.inRadius asks the game who's near (it knows where
--      everyone is, and checks them all at once)
--   2. for those: how far, whether they're in front of you, alive,
--      in sight, and not muted; the nearest MOST_CHECKED are kept
--   3. for those, nearest first: where on screen, whether the tag
--      would cover one already placed, and only then a raycast for
--      walls, until CLEAR + FADED tags are up
-- So a server with 500 players costs about what one with 20 does.
--
-- There are only CLEAR + FADED tags, made as they're first needed.
-- Someone who keeps showing keeps their tag, so its name isn't set
-- again every frame.
local CLEAR = 5
local FADED = 5
local FADED_ALPHA = 0.45
local MOST_CHECKED = 2 * (CLEAR + FADED)
-- Players.inRadius goes by where people stand, so it reaches a
-- little past RANGE to take in eyes up to that far.
local FEET_TO_EYES = 2
-- About 70 degrees each side of where you look: wider than a 16:9
-- screen shows, so nobody on screen is left out.
local IN_FRONT = 0.34
local GAP_BETWEEN = 2 -- pixels kept between two pills
local MOST_KEPT_WIDTHS = 256

type Tag = {
    pill: UICanvas,
    name: UILabel,
    shownText: string,
    pillWidth: number,
    alpha: number,
    matchId: string?,
}

type Seen = { player: Player, distance: number, eyes: vector }
type Box = { x: number, y: number, width: number }

local tags: { Tag } = {}
local tagOf: { [string]: Tag } = {}
local widths: { [string]: number } = {}
local widthCount = 0

local function pillWidthOf(text: string): number
    local kept = widths[text]
    if kept then
        return kept
    end
    if widthCount >= MOST_KEPT_WIDTHS then
        table.clear(widths)
        widthCount = 0
    end
    local width = UI.measure(text, { textSize = size.text }) + size.sides * 2
    widths[text] = width
    widthCount += 1
    return width
end

local function newTag(): Tag
    local tag: Tag = {
        pill = UI.canvas({
            anchor = "top_left",
            level = "world",
            width = size.pill,
            height = size.pill,
            visible = false,
            draw = function() end,
        }),
        name = UI.label({
            anchor = "top_left",
            level = "world",
            text = "",
            role = "small",
            textSize = size.text,
            color = UI.getTheme().colors.text,
            align = "center",
            verticalAlign = "center",
            width = size.label,
            height = size.pill,
            visible = false,
        }),
        shownText = "",
        pillWidth = size.pill,
        alpha = 1,
        matchId = nil :: string?,
    }
    tag.pill.draw = function(paint: Painter, width: number, height: number)
        local raised = UI.getTheme().colors.raised
        local color = Color.new(raised.r, raised.g, raised.b, (raised.a or 1) * tag.alpha)
        -- A pill in a look with rounded corners, square in the sharp look.
        local round = if UI.getTheme().sizes.corner > 0 then height / 2 else 0
        paint:rect({ width = width, height = height, color = color, corners = round })
    end
    return tag
end

-- The name changes rarely (streamer mode going on or off), so the
-- pill is only measured again when it does.
local function setName(tag: Tag, text: string)
    if tag.shownText == text then
        return
    end
    tag.shownText = text
    tag.name.text = text
    tag.pillWidth = pillWidthOf(text)
    tag.pill.width = tag.pillWidth
end

-- Clear or faded. The pill is painted again only when that changes.
local function setAlpha(tag: Tag, alpha: number)
    if tag.alpha == alpha then
        return
    end
    tag.alpha = alpha
    local text = UI.getTheme().colors.text
    tag.name.color = Color.new(text.r, text.g, text.b, (text.a or 1) * alpha)
    tag.pill:redraw()
end

local function place(tag: Tag, box: Box)
    tag.pill.offset = { x = box.x, y = box.y }
    tag.name.offset = { x = box.x + box.width / 2 - size.label / 2, y = box.y }
    tag.pill.visible = true
    tag.name.visible = true
end

local function hide(tag: Tag)
    if tag.matchId then
        tag.matchId = nil
        tag.pill.visible = false
        tag.name.visible = false
    end
end

-- Whether nothing solid stands between your eyes and theirs.
local function canSee(player: Player, from: vector, seen: Seen): boolean
    if seen.distance < 0.05 then
        return true
    end
    local toward = (seen.eyes - from) / seen.distance
    local hit = Physics.raycast(from, toward, { range = seen.distance, ignore = { LocalPlayer, player } })
    return hit == nil
end

-- ============================================================
-- Whose chat you muted
-- ============================================================
-- Base's chat mod keeps that list, saved on your computer by
-- serverId so it outlasts the match. We ask it ("chat:mutes") as we
-- start and just after anyone joins (the chat mod puts their saved
-- mute back as they join), and hear each mute and unmute as the
-- scoreboard posts it ("chat:mute").

local chatMuted: { [string]: boolean } = {}

local function askWhoIsMuted()
    local answer = Messages.ask("chat:mutes", { matchIds = {} })
    local matchIds = if answer then answer.matchIds else nil
    table.clear(chatMuted)
    if type(matchIds) ~= "table" then
        return
    end
    for _, matchId in matchIds :: { any } do
        if type(matchId) == "string" then
            chatMuted[matchId] = true
        end
    end
end

Messages.listen("chat:mute", function(data: any)
    if type(data) == "table" and type(data.matchId) == "string" then
        chatMuted[data.matchId] = if data.muted == true then true else nil
    end
end)

-- However many join at once, one ask after them is enough.
local isAskWaiting = false

Events.PlayerJoined:connect(function()
    if isAskWaiting then
        return
    end
    isAskWaiting = true
    Timers.after(0, function()
        isAskWaiting = false
        askWhoIsMuted()
    end)
end)

askWhoIsMuted()

-- ============================================================
-- Each frame
-- ============================================================

-- Someone else, alive, in sight, and not muted. Cheap: no raycast.
local function mayHaveTag(player: Player, me: string): boolean
    return player.matchId ~= me and player.isAlive and not player.isOutOfSight and not chatMuted[player.matchId]
end

-- Puts `seen` into the list, nearest first, keeping at most MOST_CHECKED.
local function keepNearest(nearest: { Seen }, seen: Seen)
    if #nearest >= MOST_CHECKED and seen.distance >= nearest[#nearest].distance then
        return
    end
    local at = #nearest + 1
    while at > 1 and nearest[at - 1].distance > seen.distance do
        at -= 1
    end
    table.insert(nearest, at, seen)
    if #nearest > MOST_CHECKED then
        table.remove(nearest)
    end
end

-- The nearest few in front of you who may have a tag.
local function nearestInFront(eyes: vector): { Seen }
    local nearest: { Seen } = {}
    local look = LocalPlayer.lookDirection
    local me = LocalPlayer.matchId
    for _, player in Players.inRadius(eyes, RANGE + FEET_TO_EYES) do
        local theirEyes = player.eyePosition
        local toward = theirEyes - eyes
        local distance = vector.magnitude(toward)
        local isInFront = distance < 0.05 or vector.dot(toward, look) >= IN_FRONT * distance
        if distance <= RANGE and isInFront and mayHaveTag(player, me) then
            keepNearest(nearest, { player = player, distance = distance, eyes = theirEyes })
        end
    end
    return nearest
end

local function overlaps(box: Box, placed: { Box }): boolean
    for _, other in placed do
        local apartX = math.abs((box.x + box.width / 2) - (other.x + other.width / 2))
        local isApartX = apartX >= (box.width + other.width) / 2 + GAP_BETWEEN
        if not isApartX and math.abs(box.y - other.y) < size.pill + GAP_BETWEEN then
            return true
        end
    end
    return false
end

type Showing = { player: Player, box: Box, text: string, alpha: number }

-- Who gets a tag this frame, and where, nearest first.
-- Just above their head: the top of the body as it's drawn, so a tall
-- or short body, or a crouch, moves the tag with it. A body with no
-- head_top point, like a creature's, gets it above the eyes.
local function aboveHead(seen: Seen): vector
    local found, top = pcall(function()
        return seen.player:pointPosition("head_top")
    end)
    return if found then top + ABOVE_TOP else seen.eyes + ABOVE_HEAD
end

local function tagsToShow(eyes: vector): { Showing }
    local showing: { Showing } = {}
    local placed: { Box } = {}
    for _, seen in nearestInFront(eyes) do
        local spot = Cameras.toScreen(aboveHead(seen))
        if not spot then
            continue
        end
        local text = seen.player.shownName
        local width = pillWidthOf(text)
        local box = { x = spot.x - width / 2, y = spot.y - size.pill, width = width }
        if not overlaps(box, placed) and canSee(seen.player, eyes, seen) then
            table.insert(placed, box)
            local alpha = if #showing < CLEAR then 1 else FADED_ALPHA
            table.insert(showing, { player = seen.player, box = box, text = text, alpha = alpha })
        end
        if #showing >= CLEAR + FADED then
            break
        end
    end
    return showing
end

-- A tag for each one shown: the one they had last frame if they had
-- one, otherwise a free one.
local function giveTags(showing: { Showing })
    local wanted: { [string]: boolean } = {}
    for _, each in showing do
        wanted[each.player.matchId] = true
    end
    local free: { Tag } = {}
    for _, tag in tags do
        local matchId = tag.matchId
        if not matchId or not wanted[matchId] then
            hide(tag)
            table.insert(free, tag)
        end
    end
    table.clear(tagOf)
    for _, tag in tags do
        if tag.matchId then
            tagOf[tag.matchId] = tag
        end
    end
    for _, each in showing do
        local matchId = each.player.matchId
        local tag = tagOf[matchId] or table.remove(free) or newTag()
        if not table.find(tags, tag) then
            table.insert(tags, tag)
        end
        tag.matchId = matchId
        setName(tag, each.text)
        setAlpha(tag, each.alpha)
        place(tag, each.box)
    end
end

-- Playing alone, there's nobody to tag, so nothing runs each frame.
-- Someone joining starts the frames, and the first frame after the
-- last of them leaves puts the tags away and stops.
local function isAnyoneElse(): boolean
    for _, player in Players.all() do
        if not LocalPlayer:isValid() or player.matchId ~= LocalPlayer.matchId then
            return true
        end
    end
    return false
end

local frameListener: Connection? = nil

local function everyFrame()
    local isTagging = isAnyoneElse()
    local showing: { Showing } = if isTagging and LocalPlayer.isAlive then tagsToShow(LocalPlayer.eyePosition) else {}
    giveTags(showing)
    if not isTagging and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function followPlayers()
    if isAnyoneElse() and not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
end

Events.PlayerJoined:connect(followPlayers)
Events.LocalPlayerSpawned:connect(followPlayers)
followPlayers()

-- The pills are painted once, so paint them again when the player
-- may have turned high contrast on or off. Tags put away forget their
-- names, in case streamer mode just went on.
Events.SettingsClosed:connect(function()
    for _, tag in tags do
        if not tag.matchId then
            tag.shownText = ""
            tag.name.text = ""
        end
        tag.pill:redraw()
    end
end)

-- A new screen size means a new HUD text size: every tag takes the new
-- size, and is measured again when it next shows.
Events.ScreenResized:connect(function()
    size = sized()
    table.clear(widths)
    widthCount = 0
    for _, tag in tags do
        tag.name.textSize = size.text
        tag.name.width = size.label
        tag.name.height = size.pill
        tag.pill.height = size.pill
        tag.shownText = ""
        tag.name.text = ""
        tag.pill:redraw()
    end
end)
