--!strict

-- ============================================================
-- Admin: the card a warned player sees
-- ============================================================
--                You've been warned
--   Spawn killing new players
--   Sam · 2026-11-17 18:02 UTC
--   This is your 2nd warning in 7 days. At 3 you'll be kicked.
--                  [I understand]
--
-- It stays until they press I understand, and while it's up they
-- can't play: a warning that can be missed isn't one. Pressing it
-- tells the server they saw it, so admins can tell too. The words
-- about kicks and bans only show when admin.toml turns them on.
-- ============================================================

local Shared = require("../shared/warnings")

local CARD_WIDTH = 820
local BUTTON_WIDTH = 300

local card = UI.panel({
    anchor = "top_center",
    offset = { x = 0, y = 120 },
    level = "popup",
    box = "window",
    gap = UI.getTheme().sizes.gapMedium,
    width = CARD_WIDTH,
    visible = false,
})
local inside = CARD_WIDTH - 2 * UI.getTheme().sizes.gapHuge
UI.label({ parent = card, text = "You've been warned", role = "title" })
local reason = UI.label({ parent = card, text = "", role = "heading", width = inside })
local from = UI.label({ parent = card, text = "", role = "small", width = inside })
local after = UI.label({ parent = card, text = "", width = inside, color = UI.getTheme().colors.yellow })
local understood = UI.button({ parent = card, text = "I understand", style = "primary", width = BUTTON_WIDTH })
local shownWhen = ""

local function ordinal(count: number): string
    local lastTwo = count % 100
    local suffix = if lastTwo >= 11 and lastTwo <= 13 then "th"
        elseif count % 10 == 1 then "st"
        elseif count % 10 == 2 then "nd"
        elseif count % 10 == 3 then "rd"
        else "th"
    return `{count}{suffix}`
end

-- What happens next, if the server kicks or bans after enough.
local function nextStep(warned: Shared.Warned): string
    local within = if warned.forgetDays > 0 then ` in {warned.forgetDays} days` else ""
    local count = `This is your {ordinal(warned.count)} warning{within}.`
    if warned.kickAt > warned.count then
        return `{count} At {warned.kickAt} warnings, you'll be kicked.`
    elseif warned.banAt > warned.count then
        return `{count} At {warned.banAt} warnings, you'll be banned.`
    end
    return count
end

understood.pressed:connect(function()
    card.visible = false
    Net.send(Shared.Seen, { when = shownWhen })
end)

Net.listen(Shared.Warned, function(warned)
    shownWhen = warned.when
    reason.text = warned.reason
    from.text = `From {Players.shownText(warned.by)}, {warned.when}`
    after.text = nextStep(warned)
    card.visible = true
    understood:focus()
end)
