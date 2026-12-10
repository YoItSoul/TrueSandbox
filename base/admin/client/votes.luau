--!strict

-- ============================================================
-- Admin: the vote card, for everyone
-- ============================================================
-- While a vote runs, a card at the top left (it doesn't take the
-- mouse, so nobody has to stop playing to vote):
--
--   Vote: kick Bea for griefing?
--   F1 yes · F2 no · 24 s
--   3 yes, 1 no. It needs 5 yes of the 7 who can vote.
--
-- The keys can be changed in the settings. Players only ever see
-- the totals, never who voted which way. When it ends, the card
-- says how it went for a few seconds.
--
-- Right-click someone on the scoreboard, then Vote to kick..., to
-- start one with a reason (or type /votekick in chat).
-- ============================================================

local Shared = require("../shared/votes")
local Told = require("../shared/told")

local CATEGORY = "Communication"
local YES_ACTION = "vote_yes"
local NO_ACTION = "vote_no"
local CARD_WIDTH = 560
local PICK_WIDTH = 320
local BUTTON_WIDTH = 240

local sizes = UI.getTheme().sizes
local colors = UI.getTheme().colors

local card = UI.panel({
    anchor = "top_left",
    offset = { x = 32, y = 200 },
    box = "card",
    gap = 2,
    clickThrough = true,
    visible = false,
    width = CARD_WIDTH,
})
local textWidth = CARD_WIDTH - 2 * sizes.gapLarge
local question = UI.label({ parent = card, text = "", role = "heading", width = textWidth })
local keys = UI.label({ parent = card, text = "" })
local counts = UI.label({ parent = card, text = "", role = "small", width = textWidth })

local shown: Shared.VoteState? = nil

local yes = Input.action(YES_ACTION, { keys = { "F1" }, title = Translations.text("Vote yes"), category = CATEGORY })
local no = Input.action(NO_ACTION, { keys = { "F2" }, title = Translations.text("Vote no"), category = CATEGORY })
yes.pressed:connect(function()
    if shown and shown.canVote then
        Net.send(Shared.Cast, { choice = "yes" })
    end
end)
no.pressed:connect(function()
    if shown and shown.canVote then
        Net.send(Shared.Cast, { choice = "no" })
    end
end)

-- The keys the player has on voting, or how to vote in chat if
-- they took them away (or play on a controller, with no buttons
-- for voting).
local function howToVote(): string
    local yesKey, noKey = yes.keyText, no.keyText
    if not yesKey or not noKey then
        return Translations.text("Type /vote yes or /vote no in chat")
    end
    return Translations.text("{yes} yes · {no} no", { yes = yesKey, no = noKey })
end

-- A question or result from the server, a Told as JSON, in your
-- language.
local function words(json: string): string
    local decoded: any = if json ~= "" then Json.decode(json) else nil
    return if type(decoded) == "table" and type(decoded.key) == "string" then Told.text(decoded) else json
end

local function keysText(state: Shared.VoteState, secondsLeft: number): string
    if state.result ~= "" then
        return Players.shownText(words(state.result))
    elseif not state.canVote then
        return Translations.text("You can't vote on this one · {seconds} s", { seconds = secondsLeft })
    elseif state.yourVote ~= "" then
        local key = if state.yourVote == "yes" then "You voted yes · {seconds} s" else "You voted no · {seconds} s"
        return Translations.text(key, { seconds = secondsLeft })
    end
    return Translations.text("{how} · {seconds} s", { how = howToVote(), seconds = secondsLeft })
end

local function show(state: Shared.VoteState)
    local secondsLeft = math.max(0, math.ceil(state.endsAt - Timers.now()))
    question.text = Translations.text("Time to vote: {question}", { question = Players.shownText(words(state.question)) })
    keys.text = keysText(state, secondsLeft)
    keys.color = if state.result ~= "" then colors.accent else colors.text
    counts.text = Translations.text("{yes} yes, {no} no. It needs {needed} yes of the {voters} who can vote.", {
        yes = state.yes,
        no = state.no,
        needed = state.needed,
        voters = state.voters,
    })
    card.visible = true
end

-- The seconds left tick down here, once a second, rather than the
-- server sending them: the vote ends at state.endsAt on the game's
-- clock, which this game reads too (Timers.now()). The timer runs
-- only while a vote shows.
local secondsTimer: Connection? = nil

Net.listen(Shared.State, function(state: Shared.VoteState)
    if state.question == "" then
        shown = nil
        card.visible = false
        if secondsTimer then
            secondsTimer:disconnect()
            secondsTimer = nil
        end
        return
    end
    shown = state
    show(state)
    if not secondsTimer then
        secondsTimer = Timers.every(1, function()
            if shown and shown.result == "" then
                show(shown)
            end
        end)
    end
end)

-- ============================================================
-- Starting a vote kick from the scoreboard
-- ============================================================

local starter = UI.panel({
    anchor = "center",
    level = "popup",
    box = "window",
    gap = sizes.gapMedium,
    width = 2 * PICK_WIDTH + 3 * sizes.gapHuge,
    visible = false,
})
local starterTitle = UI.label({ parent = starter, text = "", role = "heading" })
UI.label({
    parent = starter,
    text = Translations.text("Everyone here a few minutes gets a vote. It needs most of them to say yes."),
    role = "small",
    width = 2 * PICK_WIDTH + sizes.gapHuge,
})
local reasonPick = UI.dropdown({
    parent = starter,
    options = Shared.KICK_REASONS,
    selected = 3,
    width = PICK_WIDTH,
})
local starterRow = UI.panel({ parent = starter, layout = "row", gap = sizes.gapSmall })
local startButton = UI.button({
    parent = starterRow,
    text = Translations.text("Start the vote"),
    style = "primary",
    width = BUTTON_WIDTH,
})
local cancelButton = UI.button({ parent = starterRow, text = Translations.text("Cancel"), width = BUTTON_WIDTH })
local aboutId = ""

startButton.pressed:connect(function()
    starter.visible = false
    local reason = Shared.KICK_REASONS[reasonPick.selected]
    Net.send(Shared.Start, { kind = "kick", matchId = aboutId, reason = reason })
end)
cancelButton.pressed:connect(function()
    starter.visible = false
end)

Messages.post("scoreboard:add_action", { id = "admin_vote_kick", label = Translations.text("Vote to kick...") })
Messages.listen("scoreboard:action", function(data: any)
    if type(data) ~= "table" or data.id ~= "admin_vote_kick" or type(data.matchId) ~= "string" then
        return
    end
    local player = Players.get(data.matchId)
    if player then
        aboutId = player.matchId
        starterTitle.text = Translations.text("Start a vote to kick {name}", { name = player.shownName })
        starter.visible = true
        cancelButton:focus()
    end
end)
