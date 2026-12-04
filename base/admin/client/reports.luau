--!strict

-- ============================================================
-- Admin: "Report to admins", for everyone
-- ============================================================
-- Right-click someone on the scoreboard, then Report to admins...:
--
--   Report Bea to this server's admins
--   [What happened? .................................]
--   Reporting staff? It goes only to staff above them. Something
--   unsafe, or a server breaking True Sandbox's rules? That goes to
--   the True Sandbox safety team instead.
--   [Send to admins]   [Report to True Sandbox]   Cancel
--
-- Two kinds of report, kept apart: this one reaches the admins of
-- this server (on now, or when they're back). The game's own report
-- window (UI.report) goes to the True Sandbox safety team, and the card's
-- second button opens it about the same player. /report in chat
-- does the same as Send to admins.
--
-- Admins also get a card here whenever a report arrives.
-- ============================================================

local Shared = require("../shared/reports")

local CARD_WIDTH = 900
local BUTTON_WIDTH = 330
local TOAST_SECONDS = 8

local sizes = UI.getTheme().sizes
local inside = CARD_WIDTH - 2 * sizes.gapHuge

local card = UI.panel({
    anchor = "center",
    level = "popup",
    box = "window",
    gap = sizes.gapMedium,
    width = CARD_WIDTH,
    visible = false,
})
local title = UI.label({ parent = card, text = "", role = "heading", width = inside })
local field = UI.textField({ parent = card, placeholder = Translations.text("What happened?"), width = inside })
UI.label({
    parent = card,
    text = Translations.text("Reporting staff, even the owner? It goes only to staff above them, never to them, and the admin log counts reports about each staff member for everyone, never naming you. Something unsafe, like a threat or a child at risk, or a server breaking True Sandbox's rules? That goes to the True Sandbox safety team instead."),
    role = "small",
    width = inside,
})
local row = UI.panel({ parent = card, layout = "row", gap = sizes.gapSmall })
local send =
    UI.button({ parent = row, text = Translations.text("Send to admins"), style = "primary", width = BUTTON_WIDTH })
local safety = UI.button({ parent = row, text = Translations.text("Report to True Sandbox"), width = BUTTON_WIDTH })
local cancel = UI.button({ parent = row, text = Translations.text("Cancel"), width = sizes.control * 3 })

local reportedId = ""

local function close()
    card.visible = false
    field.text = ""
end

local function open(player: Player)
    reportedId = player.matchId
    title.text = Translations.text("Report {name} to this server's admins", { name = player.shownName })
    card.visible = true
    field:focus()
end

local function sendIt()
    if field.text ~= "" then
        Net.send(Shared.Send, { matchId = reportedId, text = field.text })
        close()
    end
end

send.pressed:connect(sendIt)
field.submitted:connect(sendIt)
cancel.pressed:connect(close)
safety.pressed:connect(function()
    local player = Players.get(reportedId)
    close()
    UI.report(player)
end)
Input.action("ui_cancel").pressed:connect(function()
    if card.visible then
        close()
    end
end)

-- The scoreboard's menu gets the item for everyone.
Messages.post("scoreboard:add_action", { id = "admin_report", label = Translations.text("Report to admins...") })
Messages.listen("scoreboard:action", function(data: any)
    if type(data) == "table" and data.id == "admin_report" and type(data.matchId) == "string" then
        local player = Players.get(data.matchId)
        if player then
            open(player)
        end
    end
end)

-- ============================================================
-- For admins: a card when a report comes in
-- ============================================================

local toast = UI.panel({
    anchor = "top_right",
    offset = { x = -32, y = 32 },
    box = "card",
    gap = 2,
    clickThrough = true,
    visible = false,
})
UI.label({ parent = toast, text = Translations.text("Report to admins"), role = "caption" })
local toastText = UI.label({ parent = toast, text = "", width = 640 })
UI.label({
    parent = toast,
    text = Translations.text("Open the admin menu (F3, or type admin in the console), then Reports."),
    role = "small",
})
local shownCount = 0
local isMenuOpen = false

-- The admin menu says when it covers the screen; the card waits
-- under it rather than peeking out from behind.
Messages.listen("base:hud_covered", function(data: any)
    if type(data) == "table" and data.by == "admin" then
        isMenuOpen = data.covered == true
        toast.visible = toast.visible and not isMenuOpen
    end
end)

Net.listen(Shared.Arrived, function(arrived)
    toastText.text = Players.shownText(arrived.text)
    toast.visible = not isMenuOpen
    shownCount += 1
    local shown = shownCount
    Timers.after(TOAST_SECONDS, function()
        if shown == shownCount then
            toast.visible = false
        end
    end)
end)
