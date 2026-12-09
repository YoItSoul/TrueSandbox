--!strict

-- ============================================================
-- Voice: talking and hearing
-- ============================================================
-- Hold V (change it in the settings window) to talk, or turn on
-- voice activation in the game's Voice and audio window. The game
-- shows its own microphone in the top-right corner while yours is
-- sending, glowing green, yellow, or red with how loud you are.
--
-- Who hears you is the server's call: everyone, your team, the
-- people near you, or whatever a game mode decides with its
-- VoiceHearing hook. While you talk, a line under the microphone
-- says who that is.
--
-- People talking get a sign over their heads while you can see
-- them, and are listed on the right. Muting is yours alone, from
-- the scoreboard, and saved on your computer.
--
-- Two choices from the game's settings change this: with toggle
-- talk on, V starts talking and V again stops, and with streamer
-- mode on, people show as "Player 3" instead of their names
-- (player.shownName).
-- ============================================================

local MUTED_STORAGE = "mutedServerIds"
local MATCH_ID_MUTES_STORAGE = "mutedVoices"
local SHOWN_TALKERS = 6
local SHOWN_HEARERS = 4
local SIGN_RANGE = 40 -- meters
local ABOVE_NAME = vector.create(0, 0.75, 0)
local SIGN_SIZE = 26
local EDGE = 32 -- pixels from the screen's right edge

-- The green of the theme, for the talking sign. Every place it shows
-- also says who in words, so the color is never the only clue.
local function speakingColor(): Color
    return UI.getTheme().colors.green
end

-- ============================================================
-- 1. Talking
-- ============================================================

-- pushToTalk = true makes V a talk key. The game opens the microphone
-- only while a talk key is held (or right after a click on one of this
-- mod's own buttons), and its Keys page says V opens your microphone.
local talkKey = Input.action("voice", {
    keys = { "V" },
    title = "Talk",
    category = "Communication",
    pushToTalk = true,
})
-- Whether a press of the key (with toggle talk on) has you talking.
local isToggledOn = false

talkKey.pressed:connect(function()
    if isToggledOn then
        isToggledOn = false
        Voice.stopTalking()
    elseif Voice.isAllowed() then
        Voice.startTalking()
        isToggledOn = Accessibility.current().toggleTalk
    end
end)

talkKey.released:connect(function()
    if not isToggledOn then
        Voice.stopTalking()
    end
end)

-- ============================================================
-- 2. Who hears you
-- ============================================================
-- Under the game's microphone while you talk: "Heard by everyone",
-- "Heard by nobody", or the names.

-- A small light card just under the microphone (which sits 14 to 48
-- pixels from the top), in the theme's small grey text.
local heardByCard = UI.panel({
    anchor = "top_right",
    offset = { x = -EDGE, y = 60 },
    box = "card",
    clickThrough = true,
    visible = false,
})
local heardBy = UI.label({ parent = heardByCard, text = "", role = "small" })

local function heardByText(): string
    local hearers = Voice.hearers()
    local others = #Players.all() - 1
    if #hearers == 0 then
        return "Heard by nobody"
    elseif #hearers >= others then
        return "Heard by everyone"
    end
    local names = {}
    for index = 1, math.min(#hearers, SHOWN_HEARERS) do
        table.insert(names, hearers[index].shownName)
    end
    local more = #hearers - #names
    return `Heard by {table.concat(names, ", ")}{if more > 0 then ` and {more} more` else ""}`
end

-- ============================================================
-- 3. Who's talking: a list, and a sign over their heads
-- ============================================================

-- Three arcs, like sound coming out of someone.
local function drawSign(paint: Painter, _width: number, height: number)
    local middleY = height / 2
    local color = speakingColor()
    paint:circle({ x = 7, y = middleY, radius = 4, color = color })
    for wave = 1, 3 do
        local x = 7 + wave * 5
        paint:line({ from = { x = x, y = middleY - wave * 3 }, to = { x = x + 2, y = middleY }, color = color, width = 2 })
        paint:line({ from = { x = x + 2, y = middleY }, to = { x = x, y = middleY + wave * 3 }, color = color, width = 2 })
    end
end

-- The list: a light card on the right, one row per person talking,
-- each the sign and a name. The rows are made once and reused.
type Row = { panel: UIPanel, name: UILabel }

local list = UI.panel({
    anchor = "center_right",
    offset = { x = -EDGE, y = -120 },
    box = "card",
    gap = 8,
    clickThrough = true,
    visible = false,
})
local rows: { Row } = {}
for _ = 1, SHOWN_TALKERS do
    local row = UI.panel({ parent = list, layout = "row", gap = 8, visible = false })
    UI.canvas({ parent = row, width = SIGN_SIZE, height = SIGN_SIZE, draw = drawSign })
    local name = UI.label({ parent = row, text = "", role = "small", color = UI.getTheme().colors.text })
    table.insert(rows, { panel = row, name = name })
end

local signs: { [string]: UICanvas } = {}

local function signFor(player: Player): UICanvas
    local sign = signs[player.matchId]
    if not sign then
        sign = UI.canvas({
            anchor = "top_left",
            level = "world",
            width = SIGN_SIZE,
            height = SIGN_SIZE,
            visible = false,
            draw = drawSign,
        })
        signs[player.matchId] = sign
    end
    return sign
end

-- Only while you could see them anyway, so a sign never gives away
-- where someone is through a wall.
local function canSee(player: Player): boolean
    local from = LocalPlayer.eyePosition
    local toward = player.eyePosition - from
    local distance = vector.magnitude(toward)
    if distance > SIGN_RANGE then
        return false
    elseif distance < 0.05 then
        return true
    end
    local hit = Physics.raycast(from, toward / distance, { range = distance, ignore = { LocalPlayer, player } })
    return hit == nil
end

-- Puts the sign over the player's head, if that's on the screen.
-- Gives back whether it's shown.
local function showSign(player: Player): boolean
    local spot = Cameras.toScreen(player.eyePosition + ABOVE_NAME)
    if not spot then
        return false
    end
    local sign = signFor(player)
    sign.offset = { x = spot.x - SIGN_SIZE / 2, y = spot.y - SIGN_SIZE / 2 }
    sign.visible = true
    return true
end

-- The signs follow heads, so they're placed each frame, but only
-- while someone talks. Someone starting (TalkingChanged) starts the
-- frames, and the first frame with nobody talking hides everything
-- and stops them.
local frameListener: Connection? = nil

local function everyFrame()
    local talking: { string } = {}
    local signed: { [string]: boolean } = {}
    local isPlaying = LocalPlayer.isAlive
    for _, player in Players.all() do
        if Voice.isTalking(player) then
            table.insert(talking, player.shownName)
            if isPlaying and player.matchId ~= LocalPlayer.matchId and player.isAlive and canSee(player) then
                signed[player.matchId] = showSign(player)
            end
        end
    end
    for matchId, sign in signs do
        if not signed[matchId] then
            sign.visible = false
        end
    end
    for index, row in rows do
        local name = talking[index]
        row.panel.visible = name ~= nil
        if name then
            row.name.text = name
        end
    end
    list.visible = #talking > 0
    local isTalking = LocalPlayer:isValid() and Voice.isTalking(LocalPlayer)
    heardByCard.visible = isTalking
    if isTalking then
        heardBy.text = heardByText()
    end
    if #talking == 0 and not isTalking and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function followTalking()
    if not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
end

Events.TalkingChanged:connect(function(_player, isTalking)
    if isTalking then
        followTalking()
    end
end)
-- Anyone already talking as this loads is found on the first frame.
followTalking()

Events.PlayerLeft:connect(function(player)
    local sign = signs[player.matchId]
    if sign then
        sign:destroy()
        signs[player.matchId] = nil
    end
end)

-- ============================================================
-- 4. Muting
-- ============================================================
-- Mutes are saved by serverId: who someone is on this server, the
-- same every time they come back, and different on every other
-- server, so a mute here never follows them anywhere else. (A
-- matchId is new every match, so a mute saved by it could land on
-- someone else next time. Mutes saved that way, by older copies of
-- this mod, are dropped.) Someone with no serverId, like a player
-- a mod made with no game behind them, stays muted until the match
-- ends.

local function savedMutes(): { [string]: JsonValue }
    local mutes: { [string]: JsonValue } = {}
    for serverId, isMuted in Storage.get(MUTED_STORAGE, {} :: { [any]: any }) do
        if type(serverId) == "string" and isMuted == true then
            mutes[serverId] = true
        end
    end
    return mutes
end

Storage.remove(MATCH_ID_MUTES_STORAGE)
local muted = savedMutes()

local function hasSavedMute(player: Player): boolean
    local serverId = player.serverId
    return serverId ~= nil and muted[serverId] == true
end

local function offer()
    local labels = {}
    for _, player in Players.all() do
        if Voice.isMuted(player) then
            labels[player.matchId] = "Unmute voice"
        end
    end
    Messages.post("scoreboard:add_action", { id = "voice_mute", label = "Mute voice", labels = labels })
end

-- Mutes saved from earlier games apply as players join.
Events.PlayerJoined:connect(function(player)
    if hasSavedMute(player) then
        Voice.mute(player)
        offer()
    end
end)

Messages.listen("scoreboard:action", function(data: any)
    if type(data) ~= "table" or data.id ~= "voice_mute" or type(data.matchId) ~= "string" then
        return
    end
    local player = Players.get(data.matchId)
    if not player then
        return
    end
    local isMuting = not Voice.isMuted(player)
    if isMuting then
        Voice.mute(player)
    else
        Voice.unmute(player)
    end
    local serverId = player.serverId
    if serverId then
        muted[serverId] = if isMuting then true else nil
        Storage.set(MUTED_STORAGE, muted)
    end
    offer()
end)

offer()
