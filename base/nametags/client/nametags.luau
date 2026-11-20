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
-- Each tag is the name, in the theme's small text (22 pixels), on a
-- small dark pill so it reads against a bright sky or a white wall.
-- The pill is a canvas under the label; it's a touch see-through,
-- and solid with high contrast on in the game's settings.
local LABEL_WIDTH = 320
local PILL_HEIGHT = 36
local PILL_SIDES = 12
local SEE_THROUGH = 0.9

type Tag = { pill: UICanvas, name: UILabel, shownText: string, pillWidth: number }

local tags: { [string]: Tag } = {}

local function drawPill(paint: Painter, width: number, height: number)
    local raised = UI.getTheme().colors.raised
    local alpha = if Accessibility.current().highContrast then 1 else SEE_THROUGH
    local color = Color.new(raised.r, raised.g, raised.b, alpha)
    paint:rect({ width = width, height = height, color = color, corners = height / 2 })
end

local function tagFor(player: Player): Tag
    local tag = tags[player.matchId]
    if not tag then
        tag = {
            pill = UI.canvas({
                anchor = "top_left",
                level = "world",
                width = PILL_HEIGHT,
                height = PILL_HEIGHT,
                visible = false,
                draw = drawPill,
            }),
            name = UI.label({
                anchor = "top_left",
                level = "world",
                text = "",
                role = "small",
                color = UI.getTheme().colors.text,
                align = "center",
                width = LABEL_WIDTH,
                visible = false,
            }),
            shownText = "",
            pillWidth = PILL_HEIGHT,
        }
        tags[player.matchId] = tag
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
    tag.pillWidth = UI.measure(text, { size = UI.getTheme().sizes.smallText }) + PILL_SIDES * 2
    tag.pill.width = tag.pillWidth
end

local function place(tag: Tag, spot: Point2)
    local x, y = spot.x, spot.y - PILL_HEIGHT
    tag.pill.offset = { x = x - tag.pillWidth / 2, y = y }
    tag.name.offset = { x = x - LABEL_WIDTH / 2, y = y + 3 }
    tag.pill.visible = true
    tag.name.visible = true
end

local function hide(tag: Tag)
    tag.pill.visible = false
    tag.name.visible = false
end

local function destroy(tag: Tag)
    tag.pill:destroy()
    tag.name:destroy()
end

-- Whether nothing solid stands between your eyes and theirs.
local function canSee(player: Player): boolean
    local from = LocalPlayer.eyePosition
    local toward = player.eyePosition - from
    local distance = vector.magnitude(toward)
    if distance > RANGE then
        return false
    elseif distance < 0.05 then
        return true
    end
    local hit = Physics.raycast(from, toward / distance, { range = distance, ignore = { LocalPlayer, player } })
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

Events.PlayerJoined:connect(function()
    Timers.after(0, askWhoIsMuted)
end)

askWhoIsMuted()

-- Someone else, alive, in sight, not behind anything, and not muted.
local function canShowTag(player: Player): boolean
    return player.matchId ~= LocalPlayer.matchId
        and player.isAlive
        and not player.isOutOfSight
        and not chatMuted[player.matchId]
        and canSee(player)
end

-- Puts the player's tag over their head, if that's on the screen.
-- Gives back whether it's shown.
local function showTag(player: Player): boolean
    local spot = Cameras.toScreen(player.eyePosition + ABOVE_HEAD)
    if not spot then
        return false
    end
    local tag = tagFor(player)
    setName(tag, player.shownName)
    place(tag, spot)
    return true
end

Events.Update:connect(function()
    local seen: { [string]: boolean } = {}
    if LocalPlayer.isAlive then
        for _, player in Players.all() do
            if canShowTag(player) then
                seen[player.matchId] = showTag(player)
            end
        end
    end
    for matchId, tag in tags do
        if not seen[matchId] then
            hide(tag)
        end
    end
end)

-- The pills are painted once, so paint them again when the player
-- may have turned high contrast on or off.
Events.SettingsClosed:connect(function()
    for _, tag in tags do
        tag.pill:redraw()
    end
end)

Events.PlayerLeft:connect(function(player)
    local tag = tags[player.matchId]
    if tag then
        destroy(tag)
        tags[player.matchId] = nil
    end
end)
