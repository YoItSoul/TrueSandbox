--!strict

-- ============================================================
-- Chat: what you see and type
-- ============================================================
-- Press T (change it in the settings window) to type, Enter to
-- send, Escape to stop. When there are teams, Y talks to your team
-- only, and team lines start with (Team). A line said in a room, like
-- the dead's, starts with the room's name. The last few lines show above your health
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

local EDGE = 32 -- pixels from the screen's left edge

-- Lines and the box are the game's HUD text (the "hud" role), which
-- grows with the screen's height (21 pixels at 1080 high), and so does
-- everything here: the chat is 28 times the text wide. It sits above
-- Base's health card and a game mode's card on top of it, like
-- Traitor's role, which grow the same way (8.4 times the text, plus
-- the 32 pixels under the health card), so they never overlap.
local function width(): number
    return math.round(UI.getTheme().sizes.hudText * 28)
end

local function fromBottom(): number
    return EDGE + math.round(UI.getTheme().sizes.hudText * 8.4)
end

local function gapOf(share: number): number
    return math.round(UI.getTheme().sizes.hudText * share)
end
local SHOWN_LINES = 8
local KEPT_LINES = 50
local FADE_SECONDS = 12
local FADE_SLACK = 0.05 -- So the timer never lands a hair before the line is due to go.
local MUTED_STORAGE = "mutedServerIds"
local MATCH_ID_MUTES_STORAGE = "mutedPlayers"

type Said = { name: string, matchId: string, text: string, team: string, room: string }
type Line = { label: UILabel, at: number, said: Said }

-- One card holds the lines and, while you type, the box under them.
-- It's the theme's light "card" box (solid, so lines read over the
-- game) and shrinks to the lines on show. It lets the pointer through
-- while you aren't typing, so it never blocks a menu behind it.
-- The words keep three quarters of the text's size from the card's
-- sides, like the toasts: the card gives some, and a filler at each
-- side the rest.
local function sideWidth(): number
    return math.max(1, gapOf(0.75) - UI.getTheme().sizes.gapMedium)
end

local card = UI.panel({
    anchor = "bottom_left",
    offset = { x = EDGE, y = -fromBottom() },
    box = "card",
    layout = "row",
    gap = 0,
    clickThrough = true,
    visible = false,
})
local leftSide = UI.panel({ parent = card, box = "none", width = sideWidth(), height = 1 })
local inside = UI.panel({ parent = card, gap = gapOf(0.5) })
local rightSide = UI.panel({ parent = card, box = "none", width = sideWidth(), height = 1 })
local log = UI.panel({ parent = inside, gap = gapOf(0.2), visible = false })
local field = UI.textField({
    parent = inside,
    width = width(),
    textSize = UI.getTheme().sizes.hudText,
    visible = false,
})

-- The empty box says who hears you: everyone, or your team.
local function placeholderFor(toTeam: boolean): string
    return if toTeam then "Say something to your team" else "Say something"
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

-- Whatever covers the screen (the scoreboard, the pause menu) says so
-- with "base:hud_covered"; the lines step aside until it's gone, so
-- they never show through behind it. Chat's own post is left out.
local coveredBy: { [string]: boolean } = {}
local showLines: () -> ()
Messages.listen("base:hud_covered", function(data: any)
    if type(data) == "table" and type(data.by) == "string" and data.by ~= "chat" then
        coveredBy[data.by] = if data.covered == true then true else nil
        showLines()
    end
end)

-- Only the newest lines show; older ones stay in memory up to a point.
-- They're shown again whenever something changes: a new line, the box
-- opening or closing, something covering the screen, and each line's
-- fading time running out. Nothing runs each frame.
function showLines()
    local now = os.clock()
    local anyShown = false
    for index, line in lines do
        local isRecent = index > #lines - SHOWN_LINES
        line.label.visible = isRecent and (isTyping or now - line.at < FADE_SECONDS)
        anyShown = anyShown or line.label.visible
    end
    log.visible = anyShown
    card.visible = (anyShown or isTyping) and (isTyping or next(coveredBy) == nil)
end

-- What a line says, with names shown the way the player's settings want.
local function lineText(said: Said): string
    local text = Players.shownText(said.text)
    if said.name == "" then
        return text
    end
    local sender = if said.matchId ~= "" then Players.shownNameOf(said.matchId, said.name) else said.name
    local room = if said.room ~= "" then `({string.upper(string.sub(said.room, 1, 1))}{string.sub(said.room, 2)}) ` else ""
    local team = if said.team ~= "" then "(Team) " else ""
    return `{room}{team}{sender}: {text}`
end

local function add(said: Said)
    local isSystem = said.name == ""
    local colors = UI.getTheme().colors
    -- The game's own lines are blue and team lines green, and both say
    -- so in words too: team lines start with (Team).
    local label = UI.label({
        parent = log,
        text = lineText(said),
        role = "hud",
        width = width(),
        color = if isSystem then colors.blue elseif said.team ~= "" then colors.green else colors.text,
    })
    table.insert(lines, { label = label, at = os.clock(), said = said })
    Timers.after(FADE_SECONDS + FADE_SLACK, showLines)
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
        add({ name = line.name, matchId = line.matchId, text = line.text, team = line.team, room = line.room })
    end
end)

-- A line from the game that another mod here put together, like one
-- translated into this player's language.
Messages.listen("chat:show", function(data: any)
    local text = if type(data) == "table" and type(data.text) == "string" then data.text else ""
    if text ~= "" then
        add({ name = "", matchId = "", text = text, team = "", room = "" })
    end
end)

-- A new screen size means a new HUD text size: fit everything to it.
Events.ScreenResized:connect(function()
    card.offset = { x = EDGE, y = -fromBottom() }
    leftSide.width, rightSide.width = sideWidth(), sideWidth()
    inside.gap = gapOf(0.5)
    log.gap = gapOf(0.2)
    field.width = width()
    field.textSize = UI.getTheme().sizes.hudText
    for _, line in lines do
        line.label.width = width()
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

-- B on a controller puts the box away too, as Escape does.
field.backPressed:connect(function()
    setTyping(false)
end)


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
