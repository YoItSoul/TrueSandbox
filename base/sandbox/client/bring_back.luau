--!strict

-- ============================================================
-- Sandbox: "Bring back what was built here?"
-- ============================================================
-- When a Sandbox game starts on a map with an autosave, the server
-- asks the host (server/autosave.luau), and this card asks them:
--
--   Bring back what was built here?
--   48 things were saved here 3 minutes ago.
--   [Bring back]   Start fresh
--
-- The answer goes back to the server, which brings the build back or
-- leaves the map as it is.
-- ============================================================

local Shared = require("../shared/autosave")

local CARD_WIDTH = 760
local BUTTON_WIDTH = 220

local function count(number: number, one: string, many: string): string
    return if number == 1 then `1 {one}` else `{number} {many}`
end

-- "just now", "3 minutes ago", "2 hours ago", "4 days ago".
local function ago(seconds: number): string
    if seconds < 60 then
        return "just now"
    elseif seconds < 3600 then
        return `{count(math.floor(seconds / 60), "minute", "minutes")} ago`
    elseif seconds < 86400 then
        return `{count(math.floor(seconds / 3600), "hour", "hours")} ago`
    end
    return `{count(math.floor(seconds / 86400), "day", "days")} ago`
end

local sizes = UI.getTheme().sizes
local card = UI.panel({
    anchor = "center",
    level = "popup",
    box = "window",
    gap = sizes.gapMedium,
    width = CARD_WIDTH,
    visible = false,
})
UI.label({ parent = card, text = "Bring back what was built here?", role = "heading" })
local saved = UI.label({ parent = card, text = "", width = CARD_WIDTH - 2 * sizes.gapHuge })
local row = UI.panel({ parent = card, layout = "row", gap = sizes.gapSmall })
local bring = UI.button({ parent = row, text = "Bring back", style = "primary", width = BUTTON_WIDTH })
local fresh = UI.button({ parent = row, text = "Start fresh", width = BUTTON_WIDTH })

local function answer(isBrought: boolean)
    card.visible = false
    Net.send(Shared.Answer, { bring = isBrought })
end

bring.pressed:connect(function()
    answer(true)
end)
fresh.pressed:connect(function()
    answer(false)
end)

Net.listen(Shared.Ask, function(ask)
    saved.text = `{count(ask.things, "thing was", "things were")} saved here {ago(ask.secondsAgo)}.`
    card.visible = true
    bring:focus()
end)
