--!strict

-- ============================================================
-- Admin: the Bans page
-- ============================================================
-- Every ban on this server, newest first, one card each, a page at
-- a time with a search box (pager.luau):
--
--   Bea                                                  Unban
--   Griefing · ends in 2 days · by Sam
--   Note: kept building walls round the spawn
--   Appeal, 2026-11-17 21:04 UTC: it wasn't me, it was my brother
--
-- When a ban ends is said as how long is left, worked out on this
-- game, so it reads right wherever the admin is: a joined server's
-- mods only get the time in UTC (os.date), never the admin's own.
--
-- A ban's appeal is what the banned player sent from their ban
-- screen; it's on the Reports page too.
--
-- Notes are private: only admins who can ban or unban get them,
-- and never the banned player. Each card's Unban button sends the
-- ban's key (an account id, or its place in the list for bans by
-- address, so no address ever reaches a player's game).
--
-- The cards are made once and show each new page, so 1,000 bans
-- are as quick as one.
-- ============================================================

local Pager = require("./pager")
local Shared = require("../../shared/admin")

local UNBAN_WIDTH = 180
local MINUTE = 60
local HOUR = Shared.HOUR
local DAY = Shared.DAY

export type BanRow = {
    key: string,
    name: string,
    reason: string,
    endsAt: number,
    bannedBy: string,
    note: string,
    appeal: string,
}

export type Handlers = {
    unban: (key: string) -> (),
    browse: (search: string, from: number) -> (),
}

export type Page = { show: (rows: { BanRow }, total: number, from: number, canUnban: boolean) -> () }

type Card = {
    card: UIPanel,
    name: UILabel,
    line: UILabel,
    note: UILabel,
    appeal: UILabel,
    unban: UIButton,
    key: string,
}

-- How long a ban has left: "ends in 2 days", "ends in 5 hours",
-- "ends in 12 minutes", or "never ends". One just past its end that
-- the server hasn't let go of yet says a minute.
local function endsText(endsAt: number): string
    if endsAt <= 0 then
        return Translations.text("never ends")
    end
    local left = math.max(0, endsAt - os.time())
    if left >= 2 * DAY then
        return Translations.text("ends.days", { count = math.round(left / DAY) })
    elseif left >= 2 * HOUR then
        return Translations.text("ends.hours", { count = math.round(left / HOUR) })
    end
    return Translations.text("ends.minutes", { count = math.max(1, math.ceil(left / MINUTE)) })
end

local function newCard(list: UIScroll, inside: number, textWidth: number, unban: (key: string) -> ()): Card
    local sizes = UI.getTheme().sizes
    local card = UI.panel({
        parent = list,
        box = "card",
        layout = "row",
        gap = sizes.gapLarge,
        width = inside,
        visible = false,
    })
    local words = UI.panel({ parent = card, gap = 2, width = textWidth })
    local each: Card = {
        card = card,
        name = UI.label({ parent = words, text = "" }),
        line = UI.label({ parent = words, text = "", role = "small", width = textWidth }),
        note = UI.label({ parent = words, text = "", role = "small", width = textWidth }),
        appeal = UI.label({ parent = words, text = "", role = "small", width = textWidth }),
        -- In a column of its own, so it keeps a button's height
        -- instead of the card's.
        unban = UI.button({ parent = UI.panel({ parent = card }), text = Translations.text("Unban"), width = UNBAN_WIDTH }),
        key = "",
    }
    each.unban.pressed:connect(function()
        if each.key ~= "" then
            unban(each.key)
        end
    end)
    return each
end

local function dress(each: Card, ban: BanRow?, canUnban: boolean)
    each.card.visible = ban ~= nil
    each.key = if ban then ban.key else ""
    if not ban then
        return
    end
    each.name.text = Players.shownText(ban.name)
    local by = if ban.bannedBy ~= "" then Translations.text(" · by {name}", { name = Players.shownText(ban.bannedBy) }) else ""
    each.line.text = Translations.text("{reason} · {ends}{by}", { reason = ban.reason, ends = endsText(ban.endsAt), by = by })
    each.note.visible = ban.note ~= ""
    each.note.text = if ban.note ~= "" then Translations.text("Note: {note}", { note = ban.note }) else ""
    each.appeal.visible = ban.appeal ~= ""
    each.appeal.text = if ban.appeal ~= "" then Translations.text("Appeal, {appeal}", { appeal = Players.shownText(ban.appeal) }) else ""
    each.unban.enabled = canUnban
end

local function build(parent: UIPanel, width: number, height: number, handlers: Handlers): Page
    local sizes = UI.getTheme().sizes
    local caption = UI.label({ parent = parent, text = Translations.text("Bans"), role = "caption" })
    local pager = Pager.build(parent, width, Shared.BANS_PER_PAGE, handlers.browse)
    local list = UI.scroll({
        parent = parent,
        width = width,
        height = height - 3 * sizes.control - 2 * sizes.gapSmall,
        gap = sizes.gapSmall,
    })
    local inside = width - 2 * (sizes.focusRing + sizes.focusGap) - sizes.gapMedium
    local textWidth = inside - UNBAN_WIDTH - 3 * sizes.gapLarge
    local cards: { Card } = {}
    for _ = 1, Shared.BANS_PER_PAGE do
        table.insert(cards, newCard(list, inside, textWidth, handlers.unban))
    end

    local function show(rows: { BanRow }, total: number, from: number, canUnban: boolean)
        local search = pager.searchText()
        if search ~= "" then
            caption.text = if total == 0
                then Translations.text('No ban has "{search}" in the name.', { search = search })
                else Translations.text('Bans with "{search}" in the name ({total})', { search = search, total = total })
        else
            caption.text = if total == 0
                then Translations.text("Nobody is banned.")
                else Translations.text("Bans ({total})", { total = total })
        end
        for index, each in cards do
            dress(each, rows[index], canUnban)
        end
        pager.show(from, #rows, total)
    end

    return { show = show }
end

return table.freeze({ build = build })
