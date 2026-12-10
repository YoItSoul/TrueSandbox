--!strict

-- ============================================================
-- Kill feed: the list in the top right
-- ============================================================
-- The newest few deaths, each for a few seconds: "Alex  AR-15  Sam",
-- with "· headshot" after it when it was one, "Alex  took out  Sam"
-- when there was no weapon, or "Sam  died" when nobody did it.
-- You show as "You" ("You  died", "Alex  AR-15  You"), lit up in
-- the theme's highlight color.
--
-- It sits on one of the theme's light "card" boxes, solid so the
-- names read over the game, and only as big as the lines on it. It
-- lets the pointer through, so it never blocks a menu behind it.
--
-- With streamer mode on in the game's settings, players show as
-- "Player 3" and you as "You" (Players.shownNameOf).
-- ============================================================

local Shared = require("../shared/kill_feed")

local MOST_SHOWN = 5
local SHOWN_SECONDS = 6
local GONE_SLACK = 0.05 -- So the timer never lands a hair before the line is due to go.
local EDGE = 32 -- pixels from the screen's right edge
-- Below the game's microphone and the "Heard by" line under it.
local FROM_TOP = 140

type Entry = { panel: UIPanel, at: number }
-- Someone in a line: a player's matchId ("" for a character a mod
-- runs) and their name.
type Person = { matchId: string, name: string }

local feed = UI.panel({
    anchor = "top_right",
    offset = { x = -EDGE, y = FROM_TOP },
    box = "card",
    gap = 8,
    clickThrough = true,
    visible = false,
})
local entries: { Entry } = {}

local function isYou(person: Person): boolean
    return LocalPlayer:isValid() and person.matchId == LocalPlayer.matchId
end

-- Names and the weapon are the game's HUD text, which follows the
-- screen's height (21 pixels at 1080 high), so the feed reads at a
-- glance on any screen. The words between the names are quieter.
local function nameLabel(parent: UIParent, person: Person)
    local colors = UI.getTheme().colors
    UI.label({
        parent = parent,
        text = if isYou(person)
            then "You"
            elseif person.matchId ~= "" then Players.shownNameOf(person.matchId, person.name)
            else person.name,
        role = "hud",
        color = if isYou(person) then colors.accent else colors.text,
    })
end

local function quietLabel(parent: UIParent, text: string)
    UI.label({ parent = parent, text = text, role = "hud", color = UI.getTheme().colors.muted })
end

-- The room between words, and at each line's ends, grows with the
-- text: half its size between words, and three quarters at the ends,
-- like the toasts. The card gives some of that, and a filler at each
-- end the rest; the row's gap sits between the filler and the words,
-- so the filler is only what the card and the gap leave.
local function wordGap(): number
    return math.round(UI.getTheme().sizes.hudText * 0.5)
end

local function endFiller(parent: UIParent)
    local sizes = UI.getTheme().sizes
    local left = math.round(sizes.hudText * 0.75) - sizes.gapMedium - wordGap()
    UI.panel({ parent = parent, box = "none", width = math.max(1, left), height = 1 })
end

local function addRow(killer: Person, victim: Person, weapon: string, isHeadshot: boolean): UIPanel
    local row = UI.panel({ parent = feed, layout = "row", gap = wordGap() })
    endFiller(row)
    if killer.name == "" then
        nameLabel(row, victim)
        quietLabel(row, "died")
    else
        nameLabel(row, killer)
        quietLabel(row, if weapon ~= "" then weapon else "took out")
        nameLabel(row, victim)
    end
    if isHeadshot then
        quietLabel(row, "· headshot")
    end
    endFiller(row)
    return row
end

local function dropOldest()
    local oldest = table.remove(entries, 1)
    if oldest then
        oldest.panel:destroy()
    end
    feed.visible = #entries > 0
end

-- Each line's timer takes away whatever is due, so nothing runs each
-- frame.
local function dropExpired()
    local now = os.clock()
    while entries[1] and now - entries[1].at > SHOWN_SECONDS do
        dropOldest()
    end
end

Net.listen(Shared.Killed, function(death)
    local killer = { matchId = death.killerId, name = death.killer }
    local victim = { matchId = death.victimId, name = death.victim }
    local row = addRow(killer, victim, death.weapon, death.headshot)
    table.insert(entries, { panel = row, at = os.clock() })
    feed.visible = true
    while #entries > MOST_SHOWN do
        dropOldest()
    end
    Timers.after(SHOWN_SECONDS + GONE_SLACK, dropExpired)
end)
