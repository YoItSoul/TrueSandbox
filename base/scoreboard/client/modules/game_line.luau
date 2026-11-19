--!strict

-- ============================================================
-- The scoreboard: the title and the line under it
-- ============================================================
-- The title is the server's title, the one on the server list
-- ("Bea's Traitor nights"). A game nobody named shows its game
-- mode instead ("Traitor"), or "Players" when there's none to name.
-- Under it: the game mode (when the title didn't already say it),
-- the map, how many players, and the game mode's note with its
-- clock ("Playing · 4:12 left", from "scoreboard:note", see
-- requests.luau).
--
-- What's being played comes from Session.current(), the same names
-- the server list shows. A mode that's part of a bigger one shows
-- both ("Traitor: Classic").
-- ============================================================

local Requests = require("./requests")

local NO_MODE = "Players"
local SEPARATOR = "  ·  "

local function modeName(session: SessionDescriptor): string
    local mode = session.gameMode
    if mode.partOf then
        return `{mode.partOf.name}: {mode.name}`
    elseif mode.subName then
        return `{mode.name}: {mode.subName}`
    end
    return mode.name
end

local function clock(seconds: number): string
    return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function title(): string
    local session = Session.current()
    if not session then
        return NO_MODE
    end
    return session.title or modeName(session)
end

-- What's being played, leaving out what the title already says.
local function addGame(parts: { string })
    local session = Session.current()
    if not session then
        return
    end
    if session.title then
        table.insert(parts, modeName(session))
    end
    table.insert(parts, session.map.name)
end

-- "Traitor · Foundry · 10 players · Playing · 4:12 left", leaving out
-- what's unknown.
local function line(playerCount: number): string
    local parts: { string } = {}
    addGame(parts)
    table.insert(parts, if playerCount == 1 then "1 player" else `{playerCount} players`)
    local note, secondsLeft = Requests.note()
    if note ~= "" then
        table.insert(parts, note)
    end
    if secondsLeft > 0 then
        table.insert(parts, `{clock(secondsLeft)} left`)
    end
    return table.concat(parts, SEPARATOR)
end

return table.freeze({ title = title, line = line })
