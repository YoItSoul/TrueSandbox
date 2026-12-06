--!strict

-- ============================================================
-- Chat: what you see and type
-- ============================================================
-- Press T (change it in the settings window) to type, Enter to
-- send, Escape to stop. When there are teams, Y talks to your team
-- only, and team lines start with (Team). The last few lines show above your health
-- and fade after a while; while you're typing, they all stay.
--
-- Muting is yours alone: a muted player's lines don't show on your
-- screen. The scoreboard mutes and unmutes by posting
-- "chat:mute" { matchId, muted }, and asks whose lines are hidden
-- with Messages.ask("chat:mutes", { matchIds = {} }). The list is
-- saved on your computer, by serverId (see Muting below).
--
-- While you type, we post "chat:opened", and "chat:closed" when
-- you stop, so the pause menu leaves Escape to us.
--
-- Another mod on this game posts "chat:show" { text } to put a line
-- from the game in this player's chat, like one the server said. The
-- admin mod does, with lines it translated into the player's own
-- language first.
--
-- With streamer mode on in the game's settings, lines say who sent
-- them as "Player 3", or "You" for your own (Players.shownNameOf), and
-- any player's name in a line shows the same way (Players.shownText),
-- in lines from players, from the game, and from other mods. Turning
-- it on or off shows the lines already there the new way.
-- ============================================================

local Shared = require("../shared/chat")

local WIDTH = 600
local EDGE = 32 -- pixels from the screen's left edge
-- Above the health card, and above a game mode's card on top of it
-- (like Traitor's role), so they never overlap.
local FROM_BOTTOM = 232
local SHOWN_LINES = 8
local KEPT_LINES = 50
local FADE_SECONDS = 12
local MUTED_STORAGE = "mutedServerIds"
local MATCH_ID_MUTES_STORAGE = "mutedPlayers"

type Said = { name: string, matchId: string, text: string, team: string }
type Line = { label: UILabel, at: number, said: Said }

-- One card holds the lines and, while you type, the box under them.
-- It's the theme's light "card" box (solid, so lines read over the
-- game) and shrinks to the lines on show. It lets the pointer through
-- while you aren't typing, so it never blocks a menu behind it.
local card = UI.panel({
    anchor = "bottom_left",
    offset = { x = EDGE, y = -FROM_BOTTOM },
    box = "card",
    gap = 12,
    clickThrough = true,
    visible = false,
})
local log = UI.panel({ parent = card, gap = 4, visible = false })
local field = UI.textField({ parent = card, width = WIDTH, visible = false })

-- With hints off in the game's settings, or on a controller, the
-- box drops its key help.
-- The key help is left out too when it wouldn't fit in the box.
local FIELD_PADDING = 32

local function placeholderFor(toTeam: boolean): string
    local words = if toTeam then "Say something to your team" else "Say something"
    local isOnKeyboard = Input.lastDevice() ~= "controller"
    local withKeys = `{words}. Enter sends, Escape closes.`
    local fits = UI.measure(withKeys, { textSize = UI.getTheme().sizes.bodyText }) <= WIDTH - FIELD_PADDING
    return if Accessibility.current().hints and isOnKeyboard and fits then withKeys else words
end

local lines: { Line } = {}
local isTyping = false
local isToTeam = false

-- Mutes are saved by serverId: who someone is on this server, the
-- same every time they come back, and different on every other
-- server. (A matchId is new every match, so a mute saved by it could
-- land on someone else next time. Mutes saved that way, by older
-- copies of this mod, are dropped.)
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
local savedMuted = savedMutes()
-- Whose lines are hidden in this match, by matchId: everyone here
-- with a saved mute, and anyone muted this match, saved or not.
local mutedNow: { [string]: boolean } = {}

-- Only the newest lines show; older ones stay in memory up to a point.
local function showLines()
    local now = os.clock()
    local anyShown = false
    for index, line in lines do
        local isRecent = index > #lines - SHOWN_LINES
        line.label.visible = isRecent and (isTyping or now - line.at < FADE_SECONDS)
        anyShown = anyShown or line.label.visible
    end
    log.visible = anyShown
    card.visible = anyShown or isTyping
end

-- What a line says, with names shown the way the player's settings want.
local function lineText(said: Said): string
    local text = Players.shownText(said.text)
    if said.name == "" then
        return text
    end
    local sender = if said.matchId ~= "" then Players.shownNameOf(said.matchId, said.name) else said.name
    return if said.team ~= "" then `(Team) {sender}: {text}` else `{sender}: {text}`
end

local function add(said: Said)
    local isSystem = said.name == ""
    local colors = UI.getTheme().colors
    -- The game's own lines are blue and team lines green, and both say
    -- so in words too: team lines start with (Team).
    local label = UI.label({
        parent = log,
        text = lineText(said),
        role = "small",
        width = WIDTH,
        color = if isSystem then colors.blue elseif said.team ~= "" then colors.green else colors.text,
    })
    table.insert(lines, { label = label, at = os.clock(), said = said })
    while #lines > KEPT_LINES do
        local oldest = table.remove(lines, 1)
        if oldest then
            oldest.label:destroy()
        end
    end
    showLines()
end

Net.listen(Shared.Line, function(line)
    if line.matchId == "" or not mutedNow[line.matchId] then
        add({ name = line.name, matchId = line.matchId, text = line.text, team = line.team })
    end
end)

-- A line from the game that another mod here put together, like one
-- translated into this player's language.
Messages.listen("chat:show", function(data: any)
    local text = if type(data) == "table" and type(data.text) == "string" then data.text else ""
    if text ~= "" then
        add({ name = "", matchId = "", text = text, team = "" })
    end
end)

-- Streamer mode may have changed: show every line the way it says now.
Events.SettingsClosed:connect(function()
    for _, line in lines do
        line.label.text = lineText(line.said)
    end
end)

-- ============================================================
-- Typing
-- ============================================================

local function setTyping(on: boolean)
    if on == isTyping then
        return
    end
    isTyping = on
    field.visible = on
    card.clickThrough = not on
    if on then
        field.text = ""
        field:focus()
    end
    Messages.post(if on then "chat:opened" else "chat:closed")
    Messages.post("base:hud_covered", { by = "chat", covered = on })
    showLines()
end

local function startTyping(toTeam: boolean)
    if not isTyping then
        isToTeam = toTeam
        field.placeholder = placeholderFor(toTeam)
        setTyping(true)
    end
end

Input.action("chat", { keys = { "T" }, title = "Chat", category = "Communication" }).pressed:connect(function()
    startTyping(false)
end)

-- Without teams, Y is just chat.
Input.action("team_chat", { keys = { "Y" }, title = "Team chat", category = "Communication" }).pressed:connect(function()
    startTyping(LocalPlayer:isValid() and type(LocalPlayer:getValue("team")) == "string")
end)

field.submitted:connect(function(text)
    if string.find(text, "%S") then
        Net.send(Shared.Say, { text = string.sub(text, 1, Shared.MOST_CHARACTERS), toTeam = isToTeam })
    end
    setTyping(false)
end)

Input.action("pause").pressed:connect(function()
    setTyping(false)
end)

Events.Update:connect(showLines)

-- ============================================================
-- Muting
-- ============================================================

-- Someone with no serverId, like a player a mod made with no game
-- behind them, stays muted until the match ends.

Events.PlayerJoined:connect(function(player)
    local serverId = player.serverId
    if serverId and savedMuted[serverId] == true then
        mutedNow[player.matchId] = true
    end
end)

Events.PlayerLeft:connect(function(player)
    mutedNow[player.matchId] = nil
end)

Messages.listen("chat:mute", function(data: any)
    if type(data) ~= "table" or type(data.matchId) ~= "string" then
        return
    end
    local player = Players.get(data.matchId)
    if not player then
        return
    end
    local isMuting = data.muted == true
    mutedNow[player.matchId] = if isMuting then true else nil
    local serverId = player.serverId
    if serverId then
        savedMuted[serverId] = if isMuting then true else nil
        Storage.set(MUTED_STORAGE, savedMuted)
    end
end)

Messages.listen("chat:mutes", function(data: any)
    if type(data) ~= "table" then
        return
    end
    local matchIds = {}
    for matchId in mutedNow do
        table.insert(matchIds, matchId)
    end
    data.matchIds = matchIds
end)
