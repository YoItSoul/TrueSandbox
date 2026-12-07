--!strict

-- ============================================================
-- Admin: the admin log, for everyone
-- ============================================================
-- Any player can read what staff did here: the scoreboard's Admin
-- log button, or /adminlog in chat, opens it.
--
--   Admin log                                          Close
--   What staff did here, newest first. Nobody can change it,
--   staff included.
--   Everything is open here: ...          (or what's turned off)
--   Reports about staff this week: Bea: 3 reports this week
--   Whose: [Everyone]                           (the owner only)
--   2026-11-29 14:02 UTC  Bea (Moderator) kicked Sam: griefing
--   ...
--   Newer           1 to 12 of 40           Older
--
-- New lines arrive as they happen while it's open, at the top of
-- the first page. The server decides what each player may read
-- (admin.toml's public_log), and the page says when it keeps it
-- back. This side only asks: there is no message that changes a
-- line, for anyone.
-- ============================================================

local Shared = require("../shared/accountability")

local WINDOW_WIDTH = 1400 -- at most: on a smaller screen it keeps SCREEN_EDGE from its sides
local SCREEN_EDGE = 32
local BUTTON_WIDTH = 180
local PICK_WIDTH = 520

local function allOpen(): string
    return Translations.text("Everything is open here: every player reads this log, sees staff noclip and god, and hears about kicks and bans. Staff go on duty for their powers, and nobody acts silently.")
end

local sizes = UI.getTheme().sizes
local screenWidth = UI.screenSize()
local windowWidth = math.min(WINDOW_WIDTH, math.floor(screenWidth - 2 * SCREEN_EDGE))
local inside = windowWidth - 2 * sizes.gapHuge

local window = UI.panel({ anchor = "center", gap = sizes.gapMedium, width = windowWidth, visible = false })
local top = UI.panel({ parent = window, layout = "row", gap = sizes.gapLarge })
UI.label({ parent = top, text = Translations.text("Admin log"), role = "title", grow = true })
local close = UI.button({ parent = top, text = Translations.text("Close"), width = BUTTON_WIDTH })
UI.label({
    parent = window,
    text = Translations.text("What staff did here, newest first. Nobody can change it, staff included."),
    role = "small",
    width = inside,
})
local rules = UI.label({ parent = window, text = "", role = "small", width = inside })
local counts = UI.label({ parent = window, text = "", role = "small", width = inside })
local pickRow = UI.panel({ parent = window, layout = "row", gap = sizes.gapSmall, visible = false })
UI.label({ parent = pickRow, text = Translations.text("Whose:"), role = "small", verticalAlign = "center" })
local pick = UI.dropdown({ parent = pickRow, options = { Translations.text("Everyone") }, width = math.min(PICK_WIDTH, math.floor(inside / 2)) })
local list = UI.panel({ parent = window, gap = sizes.gapTiny, width = inside })
local lines: { UILabel } = {}
for _ = 1, Shared.LINES_PER_PAGE do
    table.insert(lines, UI.label({ parent = list, text = "", width = inside }))
end
local turns = UI.panel({ parent = window, layout = "row", gap = sizes.gapSmall, width = inside })
local newer = UI.button({ parent = turns, text = Translations.text("Newer"), style = "quiet", width = BUTTON_WIDTH })
local place = UI.label({ parent = turns, text = "", role = "small", align = "center", verticalAlign = "center", grow = true })
local older = UI.button({ parent = turns, text = Translations.text("Older"), style = "quiet", width = BUTTON_WIDTH })

local from = 1
local total = 0
local picked = ""
local staffIds: { string } = {}
local shown: { string } = {}

local function ask()
    Net.send(Shared.Ask, { from = from, staff = picked })
end

local function showLines(count: number)
    for index, label in lines do
        label.text = Players.shownText(shown[index] or "")
        label.visible = shown[index] ~= nil
    end
    newer.enabled = from > 1
    older.enabled = from + count - 1 < total
    place.text = if count > 0 then Translations.text("{from} to {last} of {total}", { from = from, last = from + count - 1, total = total }) else ""
end

local function setOpen(isOpen: boolean)
    if window.visible == isOpen then
        return
    end
    window.visible = isOpen
    Messages.post("base:hud_covered", { by = "admin_log", covered = isOpen })
    if isOpen then
        from = 1
        ask()
    else
        Net.send(Shared.Closed, {})
    end
end

-- The owner's list of staff: "Bea (Moderator)=key:..." each.
local function showPicks(staff: { string }, current: string)
    pickRow.visible = #staff > 0
    local options = { Translations.text("Everyone") }
    table.clear(staffIds)
    table.insert(staffIds, "")
    for _, entry in staff do
        local name, id = string.match(entry, "^(.*)=([^=]*)$")
        if name and id then
            table.insert(options, name)
            table.insert(staffIds, id)
        end
    end
    pick.options = options
    pick.selected = table.find(staffIds, current) or 1
end

Net.listen(Shared.Page, function(page)
    from = page.from
    picked = page.picked
    total = page.total
    local why: string = page.why
    shown = if why ~= "" then { why } else page.lines
    showLines(#page.lines)
    rules.text = if #page.rules > 0 then table.concat(page.rules, " ") else allOpen()
    counts.text = if #page.counts > 0 then Translations.text("Reports about staff this week, nobody who reported named: {counts}.", { counts = table.concat(page.counts, ", ") }) else Translations.text("No reports about staff this week.")
    showPicks(page.staff, page.picked)
end)

-- A line as it happens: on top of the first page.
Net.listen(Shared.Line, function(arrived)
    if not window.visible or from ~= 1 then
        return
    end
    table.insert(shown, 1, arrived.line)
    while #shown > Shared.LINES_PER_PAGE do
        table.remove(shown)
    end
    total += 1
    showLines(#shown)
end)

-- /adminlog opens it, or shows the newest again when it's open.
Net.listen(Shared.Open, function()
    if window.visible then
        from = 1
        ask()
    else
        setOpen(true)
    end
end)

newer.pressed:connect(function()
    from = math.max(1, from - Shared.LINES_PER_PAGE)
    ask()
end)
older.pressed:connect(function()
    from += Shared.LINES_PER_PAGE
    ask()
end)
pick.changed:connect(function(index)
    if (staffIds[index] or "") == picked then
        return
    end
    picked = staffIds[index] or ""
    from = 1
    ask()
end)
close.pressed:connect(function()
    setOpen(false)
end)
window.backPressed:connect(function()
    setOpen(false)
end)
Input.action("pause").pressed:connect(function()
    if window.visible then
        Messages.post("base:escape_taken", { by = "admin_log" })
        setOpen(false)
    end
end)

-- The admin menu's Log page opens it too.
Messages.listen("admin:open_log", function()
    setOpen(true)
end)

Messages.post("scoreboard:add_button", { id = "admin_log", label = Translations.text("Admin log") })
Messages.listen("scoreboard:button", function(data: any)
    if type(data) == "table" and data.id == "admin_log" then
        setOpen(true)
    end
end)
