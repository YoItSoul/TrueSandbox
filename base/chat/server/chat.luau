--!strict

-- ============================================================
-- Chat: the server side
-- ============================================================
-- Every line goes through here. We trim it, cut it to length, keep
-- anyone from flooding the chat, star out filtered words, and send
-- it to everyone, or only to the speaker's team for team chat (the
-- "team" value Base's teams addon sets).
--
-- Lines that start with / are commands, like "/kick bea". They
-- never show in anyone's chat: we hand them to Console.runCommand,
-- which runs whichever mod's command has that name (Base's admin
-- mod adds kick, ban, and more). "/help" lists them.
--
-- Other server mods can:
--   post "chat:say" { text }     to put a line from the game in
--                                everyone's chat (no name)
--   post "chat:tell" { matchId, text }  the same, for one player only
--   post "chat:speak" { player, text, toTeam? }  says a line as a
--                                bot (only bots: a person's own game
--                                sends their lines), through the same
--                                checks, rooms, and teams as anyone's
--   set a player's "chat:muted"  value (server only) to true to stop
--                                their lines reaching anyone; they're
--                                told they're muted
--   listen "chat:sending"        { player, text, team, allowed } before
--                                each line goes out, asked with
--                                Messages.ask: change text, or set
--                                allowed = false and a reason the
--                                speaker is told. We star out filtered
--                                words after, so changed text is
--                                filtered too. A listener that errors
--                                stops the line.
--   listen "chat:said"           { player, text, team, heardBy } after
--                                each line a player says (team "" for
--                                everyone; heardBy lists the user ids
--                                it reached), for commands or logs
--   set a player's "chat:room"   value (server only) to put them in a
--                                room: their lines reach only players
--                                in the same room, team lines too, and
--                                show the room's name. Everyone else
--                                still reaches everyone, rooms included
--                                (the dead hear the living, not back).
--
-- Each player has a pace (SECONDS_BETWEEN, and MOST_IN_A_ROW lines
-- in FLOOD_SECONDS), and so does each room: everyone with no room,
-- each room, and each team's lines inside a room. A room carries at
-- most ROOM_LINES_PER_SECOND lines a second, with room for a burst
-- of ROOM_BURST at once. A line past that doesn't go out, and the
-- speaker is told chat is busy. Without it, 500 players at their
-- own pace could say 250 lines a second, each sent to all 500: more
-- than anyone can read, and a lot of sending. Five lines a second is
-- about as fast as people can read a chat, and twice what a lively
-- 16-player game says. The burst lets everyone on a 16-player server
-- say "gg" at the same moment, and half of them say a second line
-- straight after, so a server that size never meets it in a game.
-- ============================================================

local Shared = require("../shared/chat")
local FilteredWords = require("./modules/filtered_words")

local SECONDS_BETWEEN = 0.5 -- The shortest gap between two lines from one player.
local COMMAND_START = "/"
local LONGEST_TOLD = 600 -- Lines from the game to one player, like a command's answer, can be longer.
local MUTED_LINE = "You're muted, so nobody sees what you type. You can still use /commands."
local STOPPED_LINE = "That didn't go out: a mod on this server stopped it."
local MOST_IN_A_ROW = 5 -- How many lines fit in FLOOD_SECONDS before the rest are dropped.
local FLOOD_SECONDS = 10
local ROOM_LINES_PER_SECOND = 5
local ROOM_BURST = 25
local BUSY_LINE = "Chat's busy right now, so that line didn't go out. Try again in a moment."

Text.addFilteredWords(FilteredWords)

type Pace = { last: number, recent: { number } }

local pace: { [string]: Pace } = {}

-- Whether this player may say something now, and noting that they did.
-- The gaps go by the game's clock, Timers.now(), so they're as long at
-- any frame rate.
local function mayTalk(matchId: string): boolean
    local now = Timers.now()
    local their = pace[matchId] or { last = -math.huge, recent = {} }
    pace[matchId] = their
    if now - their.last < SECONDS_BETWEEN then
        return false
    end
    local kept = {}
    for _, at in their.recent do
        if now - at < FLOOD_SECONDS then
            table.insert(kept, at)
        end
    end
    if #kept >= MOST_IN_A_ROW then
        their.recent = kept
        return false
    end
    table.insert(kept, now)
    their.recent, their.last = kept, now
    return true
end

-- Each room's pace is a bucket of lines: it holds up to ROOM_BURST,
-- refills at ROOM_LINES_PER_SECOND, and each line takes one out.
-- Rooms are named by what the line reaches: "" is everyone, "dead"
-- a room, and "dead/Traitors" a team inside it.
type Bucket = { lines: number, at: number }

local rooms: { [string]: Bucket } = {}

local function roomFor(room: string, team: string): string
    return if team == "" then room else `{room}/{team}`
end

-- Whether a line fits in the room's pace now, and taking its place if so.
local function roomHasSpace(key: string): boolean
    local now = Timers.now()
    local bucket = rooms[key] or { lines = ROOM_BURST, at = now }
    rooms[key] = bucket
    bucket.lines = math.min(ROOM_BURST, bucket.lines + (now - bucket.at) * ROOM_LINES_PER_SECOND)
    bucket.at = now
    if bucket.lines < 1 then
        return false
    end
    bucket.lines -= 1
    return true
end

-- A full bucket is the same as none, so those are let go now and then.
local function forgetQuietRooms()
    local now = Timers.now()
    for key, bucket in rooms do
        if bucket.lines + (now - bucket.at) * ROOM_LINES_PER_SECOND >= ROOM_BURST then
            rooms[key] = nil
        end
    end
end

Timers.every(FLOOD_SECONDS, forgetQuietRooms)

-- One line, with no runs of spaces.
local function flattened(text: string): string
    local flat = string.gsub(string.gsub(text, "%c", " "), "%s+", " ")
    return string.match(flat, "^%s*(.-)%s*$") or ""
end

-- One line, and no longer than chat allows.
local function tidied(text: string): string
    return string.sub(flattened(text), 1, Shared.MOST_CHARACTERS)
end

-- A line just for one player, from the game (no name).
local function tellOne(player: ServerPlayer, text: string)
    Net.sendTo(Shared.Line, player, { name = "", matchId = "", text = text, team = "", room = "" })
end

-- "/help" lists every command; "/help kick" shows how kick works.
local function showHelp(player: ServerPlayer, asked: string)
    local names = {}
    for _, command in Console.commands() do
        if command.name == asked then
            tellOne(player, `/{command.help}`)
            return
        end
        table.insert(names, `/{command.name}`)
    end
    if #names == 0 then
        tellOne(player, "This server has no commands.")
        return
    end
    tellOne(player, `Commands: {table.concat(names, " ")}. Some need a rank. Type /help <command> for more.`)
end

-- Other mods get their say before a line goes out (chat:sending).
-- What comes back is the text to show, filtered, or nil when a mod
-- stopped it, in which case the speaker is told why.
local function checkedLine(player: ServerPlayer, text: string, team: string): string?
    local answer = Messages.ask("chat:sending", { player = player.matchId, text = text, team = team, allowed = true })
    local changed = if answer then answer.text else nil
    if not answer or answer.allowed ~= true or type(changed) ~= "string" then
        local reason = if answer then answer.reason else nil
        tellOne(player, if type(reason) == "string" and reason ~= "" then tidied(reason) else STOPPED_LINE)
        return nil
    end
    local shown = Text.censor(tidied(changed))
    return if shown == "" then nil else shown
end

local function runCommand(player: ServerPlayer, text: string)
    local line = string.sub(text, #COMMAND_START + 1)
    local name, rest = string.match(line, "^(%S*)%s*(.-)$")
    if string.lower(name or "") == "help" then
        showHelp(player, string.lower(rest or ""))
    elseif not Console.runCommand(line, player) then
        tellOne(player, `There's no /{name or ""} command on this server. Type /help to see them.`)
    end
end

-- A line someone says, after it's tidied and their pace is checked.
local function speak(player: ServerPlayer, text: string, toTeam: boolean)
    if player:getValue("chat:muted") == true then
        tellOne(player, MUTED_LINE)
        return
    end
    local team = player:getValue("team", "")
    local room = player:getValue("chat:room", "")
    local isTeamLine = toTeam and team ~= ""
    if not roomHasSpace(roomFor(room, if isTeamLine then team else "")) then
        tellOne(player, BUSY_LINE)
        return
    end
    local shown = checkedLine(player, text, if isTeamLine then team else "")
    if not shown then
        return
    end
    local heardBy: { string } = {}
    for _, listener in Players.all() do
        local reaches = (room == "" or listener:getValue("chat:room") == room)
            and (not isTeamLine or listener:getValue("team") == team)
        if reaches then
            Net.sendTo(Shared.Line, listener, { name = player.name, matchId = player.matchId, text = shown, team = if isTeamLine then team else "", room = room })
            table.insert(heardBy, listener.matchId)
        end
    end
    team = if isTeamLine then team else ""
    Messages.post("chat:said", { player = player.matchId, text = shown, team = team, heardBy = heardBy })
end

Net.listen(Shared.Say, function(player, said)
    local text = tidied(said.text)
    if text == "" or not mayTalk(player.matchId) then
        return
    end
    if string.sub(text, 1, #COMMAND_START) == COMMAND_START then
        runCommand(player, text)
        return
    end
    speak(player, text, said.toTeam)
end)

-- A bot has no game to type in, so the mod that drives it says its
-- lines: "chat:speak" { player = matchId, text, toTeam? }. Only bots,
-- and never commands.
Messages.listen("chat:speak", function(data: any)
    local player = if type(data) == "table" and type(data.player) == "string" then Players.get(data.player) else nil
    local text = if player and player.isBot and type(data.text) == "string" then tidied(data.text) else ""
    local isCommand = string.sub(text, 1, #COMMAND_START) == COMMAND_START
    if player and text ~= "" and not isCommand and mayTalk(player.matchId) then
        speak(player, text, data.toTeam == true)
    end
end)

Messages.listen("chat:say", function(data: any)
    local text = if type(data) == "table" and type(data.text) == "string" then tidied(data.text) else ""
    if text ~= "" then
        Net.broadcast(Shared.Line, { name = "", matchId = "", text = text, team = "", room = "" })
    end
end)

Messages.listen("chat:tell", function(data: any)
    local player = if type(data) == "table" and type(data.matchId) == "string" then Players.get(data.matchId) else nil
    local text = if player and type(data.text) == "string" then string.sub(flattened(data.text), 1, LONGEST_TOLD) else ""
    if player and text ~= "" then
        tellOne(player, text)
    end
end)

Events.PlayerLeft:connect(function(player)
    pace[player.matchId] = nil
end)
