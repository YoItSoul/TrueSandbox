--!strict

-- ============================================================
-- Traitor: the round's story on screen
-- ============================================================
-- When a round is over, a card near the top of the middle tells how
-- it went, for the few seconds before the next round gets ready. For
-- the dead, Base's "You died" card holds the middle, so the story sits
-- under it instead of running down over it:
--
--   The crew won
--   The crew found every traitor  ·  The round lasted 3:12
--   Bea and Cy were the traitors. Dee was the inspector.
--   0:42  First blood: Bea shot Alex.
--   2:05  Dee shot Bea, a traitor, just in time to save Fay.
--   3:12  Eli blew up Cy, a traitor. That ended the round.
--         Fay made it with 4 health.
--         Bea, a traitor, shot you at 0:42.
--
-- The moments come in one at a time, like someone telling it, and the
-- last line is yours alone: how your round ended. server/story.luau
-- picks the moments; this file only shows them.
--
-- Everything on the card comes from the server once the round is
-- over, never before (shared/traitor.luau: Reveal and Story), so
-- while a round is on there's nothing here to give anyone away.
--
-- It follows the player's choices: names as "Player 3" in streamer
-- mode, colour-blind colors for who won, and the game's text size
-- and high contrast through the theme's card.
-- ============================================================

local Shared = require("../shared/traitor")
local MapVote = require("../shared/map_vote")
local RoleColors = require("./modules/role_colors")

local FROM_TOP = 200 -- pixels, under the row of weapon slots
-- For the dead: this far under the middle, clear of Base's "You died"
-- card, which is centered 80 pixels above the middle.
local UNDER_MIDDLE = 40
local WIDTH = 680
local TIME_WIDTH = 56
-- Seconds between one moment showing and the next.
local MOMENT_STEP = 0.5
local SEPARATOR = "  ·  "

local HEADLINES: { [string]: string } = { crew = "The crew won", traitor = "The traitors won" }

-- ============================================================
-- 1. The card
-- ============================================================

local sizes = UI.getTheme().sizes
local inside = WIDTH - 2 * sizes.gapMedium

local card = UI.panel({
    anchor = "top_center",
    offset = { x = 0, y = FROM_TOP },
    box = "card",
    gap = sizes.gapSmall,
    width = WIDTH,
    clickThrough = true,
    visible = false,
})
local heading = UI.panel({ parent = card, gap = 2 })
local headline = UI.label({ parent = heading, text = "", role = "title", width = inside })
local why = UI.label({ parent = heading, text = "", role = "small", width = inside })
local who = UI.label({ parent = card, text = "", width = inside })
local moments = UI.panel({ parent = card, gap = 4 })
local after = UI.panel({ parent = card, gap = 2 })

-- ============================================================
-- 2. What the server told us
-- ============================================================

type Story = {
    winner: string,
    why: string,
    seconds: number,
    times: { number },
    lines: { string },
    notes: { string },
    you: string,
    names: { string },
    matchIds: { string },
}

local phase = Shared.WAITING
type Reveal = { traitorIds: { string }, traitors: { string }, inspectorId: string, inspector: string }
local reveal: Reveal? = nil
local story: Story? = nil
-- When the moments started coming in, and how many show so far.
local tellingSince = 0
local shownMoments = 0
local momentRows: { UIPanel } = {}
local afterLines: { UILabel } = {}

local function listed(names: { string }): string
    if #names <= 1 then
        return names[1] or ""
    end
    return `{table.concat(names, ", ", 1, #names - 1)} and {names[#names]}`
end

-- The name this player's game shows for someone. In streamer mode
-- that's "Player 3", or "You" for this player, which reads "you"
-- inside a sentence.
local function shownName(matchId: string, name: string, isStartOfSentence: boolean): string
    local shown = if matchId ~= "" then Players.shownNameOf(matchId, name) else name
    return if shown == "You" and not isStartOfSentence then "you" else shown
end

-- A line's {1}, {2}, ... as the names this player's game shows.
local function withNames(line: string, told: Story): string
    local parts: { string } = {}
    local from = 1
    while true do
        local first, last, index = string.find(line, "{(%d+)}", from)
        if not first or not last then
            break
        end
        local before = string.sub(line, from, first - 1)
        local isStart = first == 1 or string.find(before, "[%.:]%s*$") ~= nil
        local place = tonumber(index) or 0
        local name = told.names[place]
        table.insert(parts, before)
        table.insert(parts, if name then shownName(told.matchIds[place] or "", name, isStart) else "someone")
        from = last + 1
    end
    table.insert(parts, string.sub(line, from))
    return table.concat(parts)
end

local function whoLine(): string
    local shown = reveal
    if not shown or #shown.traitors == 0 then
        return ""
    end
    local traitors = {}
    for index, name in shown.traitors do
        table.insert(traitors, shownName(shown.traitorIds[index] or "", name, index == 1))
    end
    local line = if #traitors == 1 and traitors[1] ~= "You"
        then `{traitors[1]} was the traitor.`
        elseif #traitors == 1 then "You were the traitor."
        else `{listed(traitors)} were the traitors.`
    if shown.inspector ~= "" then
        local inspector = shownName(shown.inspectorId, shown.inspector, true)
        local was = if inspector == "You" then "were" else "was"
        line ..= ` {inspector} {was} the inspector.`
    end
    return line
end

local function whyLine(told: Story): string
    local parts = {}
    if told.why ~= "" then
        table.insert(parts, told.why)
    end
    if told.seconds > 0 then
        table.insert(parts, `The round lasted {Shared.clock(told.seconds)}`)
    end
    return table.concat(parts, SEPARATOR)
end

-- ============================================================
-- 3. Writing the card
-- ============================================================

local function clearLines()
    moments:destroyChildren()
    after:destroyChildren()
    momentRows, afterLines = {}, {}
    shownMoments = 0
end

local function addMoment(time: number, line: string)
    local row = UI.panel({
        parent = moments,
        layout = "row",
        gap = sizes.gapSmall,
        visible = false,
    })
    UI.label({
        parent = row,
        text = Shared.clock(time),
        role = "small",
        color = UI.getTheme().colors.muted,
        width = TIME_WIDTH,
    })
    UI.label({ parent = row, text = line, width = inside - TIME_WIDTH - sizes.gapSmall })
    table.insert(momentRows, row)
end

local function addAfter(line: string, role: UITextRole, color: Color?)
    local label = UI.label({
        parent = after,
        text = line,
        role = role,
        color = color,
        width = inside,
        visible = false,
    })
    table.insert(afterLines, label)
end

local function write()
    clearLines()
    local told = story
    local colors = UI.getTheme().colors
    headline.text = if told then HEADLINES[told.winner] or "The round is over" else "The round is over"
    local hasWinner = told ~= nil and HEADLINES[told.winner] ~= nil
    headline.color = if told and hasWinner then RoleColors.forText(told.winner) else colors.text
    why.text = if told then whyLine(told) else ""
    why.visible = why.text ~= ""
    who.text = whoLine()
    who.visible = who.text ~= ""
    if not told then
        return
    end
    for index, line in told.lines do
        addMoment(told.times[index] or 0, withNames(line, told))
    end
    for _, line in told.notes do
        addAfter(withNames(line, told), "small", colors.muted)
    end
    if told.you ~= "" then
        addAfter(withNames(told.you, told), "body", nil)
    end
end

-- Shows the moments that are due: one every MOMENT_STEP seconds of the
-- game's clock (Timers.now()), the one the round's end goes by, then
-- the lines after them all at once.
local function showDue()
    local due = math.floor((Timers.now() - tellingSince) / MOMENT_STEP) + 1
    while shownMoments < math.min(due, #momentRows) do
        shownMoments += 1
        momentRows[shownMoments].visible = true
    end
    local isAllTold = due > #momentRows
    for _, line in afterLines do
        line.visible = isAllTold
    end
end

-- The next-map vote (client/map_vote.luau) takes the middle of the
-- screen once the story is told, so the story steps aside for it.
local isVoting = false

local function show()
    local hasSomething = story ~= nil or reveal ~= nil
    card.visible = phase == Shared.OVER and hasSomething and not isVoting
end

Net.listen(MapVote.Open, function()
    isVoting = true
    show()
end)

-- ============================================================
-- 4. Keeping up
-- ============================================================

Net.listen(Shared.Round, function(data)
    phase = data.phase
    if phase ~= Shared.OVER then
        isVoting = false
    end
    if phase ~= Shared.OVER and (story or reveal) then
        story, reveal = nil, nil
        write()
    end
    show()
end)

Net.listen(Shared.Reveal, function(data)
    reveal = {
        traitorIds = table.clone(data.traitorIds),
        traitors = table.clone(data.traitors),
        inspectorId = data.inspectorId,
        inspector = data.inspector,
    }
    who.text = whoLine()
    who.visible = who.text ~= ""
    show()
end)

Net.listen(Shared.Story, function(data)
    story = {
        winner = data.winner,
        why = data.why,
        seconds = data.seconds,
        times = table.clone(data.times),
        lines = table.clone(data.lines),
        notes = table.clone(data.notes),
        you = data.you,
        names = table.clone(data.names),
        matchIds = table.clone(data.matchIds),
    }
    tellingSince = Timers.now()
    write()
    show()
end)

local function place()
    local isDeathCardUp = LocalPlayer:isValid() and not LocalPlayer.isAlive
    local _, height = UI.screenSize()
    local top = if isDeathCardUp then math.floor(height / 2) + UNDER_MIDDLE else FROM_TOP
    if card.offset.y ~= top then
        card.offset = { x = 0, y = top }
    end
end

Events.Update:connect(function()
    if card.visible then
        place()
    end
    if card.visible and story then
        showDue()
    end
end)

-- Streamer mode, colour-blind colors and the text size can change in
-- the game's settings. Writing the card again keeps the moments that
-- were already showing.
Events.SettingsClosed:connect(function()
    if story or reveal then
        write()
    end
end)
