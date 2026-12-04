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
UI.label({ parent = card, text = Translations.text("You've been warned"), role = "title" })
local reason = UI.label({ parent = card, text = "", role = "heading", width = inside })
local from = UI.label({ parent = card, text = "", role = "small", width = inside })
local after = UI.label({ parent = card, text = "", width = inside, color = UI.getTheme().colors.yellow })
local understood = UI.button({ parent = card, text = Translations.text("I understand"), style = "primary", width = BUTTON_WIDTH })
local shownWhen = ""

-- What happens next, if the server kicks or bans after enough.
local function nextStep(warned: Shared.Warned): string
    local count = if warned.forgetDays > 0
        then Translations.text("This is warning number {count} in {days} days.", { count = warned.count, days = warned.forgetDays })
        else Translations.text("This is warning number {count}.", { count = warned.count })
    if warned.kickAt > warned.count then
        return Translations.text("{count} At {limit} warnings, you'll be kicked.", { count = count, limit = warned.kickAt })
    elseif warned.banAt > warned.count then
        return Translations.text("{count} At {limit} warnings, you'll be banned.", { count = count, limit = warned.banAt })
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
    from.text = Translations.text("From {name}, {when}", { name = Players.shownText(warned.by), when = warned.when })
    after.text = nextStep(warned)
    card.visible = true
    understood:focus()
end)
