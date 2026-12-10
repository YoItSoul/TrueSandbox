--!strict

-- ============================================================
-- Admin: the Ranks page
-- ============================================================
-- Two views, picked at the top:
--
-- People: everyone with a rank, here or not, highest first, a page
-- at a time with a search box (pager.luau).
--
--   Change a rank to [moderator]
--   Sam        Superadmin · admin.toml          (change it there)
--   Bea        Moderator · given by Sam · here   Change   Take away
--
-- People listed in admin.toml can only be changed in the file: the
-- game never writes to it, so the host always knows what it says.
-- Ranks given in the game can be changed here, even for someone
-- who isn't on, by anyone whose rank is higher and has the ranks
-- power. To give a rank to someone new, pick them on the Players
-- page.
--
-- Anything touching a rank that can give ranks (like superadmin) gets
-- an "Are you sure?" from the server before it happens.
--
-- Ranks: what each rank is, and changing it (rank_definitions).
--
-- Roles: every role and who holds which, and giving or taking one
-- from the player picked on the Players page (roles_view).
-- ============================================================

local Pager = require("./pager")
local RankDefinitions = require("./rank_definitions")
local RolesView = require("./roles_view")
local Shared = require("../../shared/admin")

local BUTTON_WIDTH = 200
local PICK_WIDTH = 280
local VIEW_WIDTH = 220

export type RankRow = {
    accountId: string,
    name: string,
    title: string,
    source: string,
    canChange: boolean,
    isHere: boolean,
}

export type Handlers = {
    setRank: (accountId: string, rank: string) -> (),
    editRank: RankDefinitions.Edit,
    changeRole: RolesView.Change,
    browse: (search: string, from: number) -> (),
}

export type Page = {
    show: (rows: { RankRow }, total: number, from: number) -> (),
    setRanks: (ranks: { string }, titles: { string }) -> (),
    showDefinitions: (facts: RankDefinitions.Facts) -> (),
    showRoles: (facts: RolesView.Facts) -> (),
}

type Card = { card: UIPanel, name: UILabel, about: UILabel, change: UIButton, takeAway: UIButton, accountId: string }

local function build(parent: UIPanel, width: number, height: number, handlers: Handlers): Page
    local sizes = UI.getTheme().sizes
    local views = UI.panel({ parent = parent, layout = "row", gap = sizes.gapSmall })
    local peopleButton = UI.button({ parent = views, text = Translations.text("People"), style = "quiet", selected = true, width = VIEW_WIDTH })
    local ranksButton = UI.button({ parent = views, text = Translations.text("Ranks"), style = "quiet", width = VIEW_WIDTH })
    local rolesButton = UI.button({ parent = views, text = Translations.text("Roles"), style = "quiet", width = VIEW_WIDTH })
    local viewHeight = height - sizes.control - sizes.gapMedium
    local people = UI.panel({ parent = parent, gap = sizes.gapMedium, width = width })
    local ranks = UI.panel({ parent = parent, gap = sizes.gapMedium, width = width, visible = false })
    local roles = UI.panel({ parent = parent, gap = sizes.gapMedium, width = width, visible = false })
    local shown = { { button = peopleButton, panel = people }, { button = ranksButton, panel = ranks }, { button = rolesButton, panel = roles } }

    for _, each in shown do
        each.button.pressed:connect(function()
            for _, other in shown do
                other.panel.visible = other == each
                other.button.selected = other == each
            end
        end)
    end

    local top = UI.panel({ parent = people, layout = "row", gap = sizes.gapSmall })
    UI.label({ parent = top, text = Translations.text("Change a rank to"), verticalAlign = "center" })
    local rankPick =
        UI.dropdown({ parent = top, options = { Translations.text("(none you can give)") }, width = PICK_WIDTH })
    local pager = Pager.build(people, width, Shared.RANKS_PER_PAGE, handlers.browse)
    local list = UI.scroll({
        parent = people,
        width = width,
        height = viewHeight - 3 * sizes.control - 3 * sizes.gapMedium,
        gap = sizes.gapSmall,
    })
    local nobody = UI.label({ parent = list, text = "", role = "small", visible = false })
    local inside = width - 2 * (sizes.focusRing + sizes.focusGap) - sizes.gapMedium
    local textWidth = inside - 2 * BUTTON_WIDTH - 4 * sizes.gapLarge
    local givable: { string } = {}
    local definitions = RankDefinitions.build(ranks, width, viewHeight, handlers.editRank)
    local rolesView = RolesView.build(roles, width, viewHeight, handlers.changeRole)

    -- The cards are made once and show each new page.
    local function newCard(): Card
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
            about = UI.label({ parent = words, text = "", role = "small", width = textWidth }),
            change = UI.button({ parent = card, text = Translations.text("Change"), width = BUTTON_WIDTH }),
            takeAway = UI.button({ parent = card, text = Translations.text("Take away"), width = BUTTON_WIDTH }),
            accountId = "",
        }
        each.change.pressed:connect(function()
            local rank = givable[rankPick.selected]
            if rank and each.accountId ~= "" then
                handlers.setRank(each.accountId, rank)
            end
        end)
        each.takeAway.pressed:connect(function()
            if each.accountId ~= "" then
                handlers.setRank(each.accountId, "")
            end
        end)
        return each
    end

    local cards: { Card } = {}
    for _ = 1, Shared.RANKS_PER_PAGE do
        table.insert(cards, newCard())
    end

    local function dress(each: Card, row: RankRow?)
        each.card.visible = row ~= nil
        each.accountId = if row then row.accountId else ""
        if not row then
            return
        end
        each.name.text = Players.shownText(row.name)
        local here = if row.isHere then Translations.text(" · here") else Translations.text(" · not on now")
        local fileNote = if row.source == "admin.toml" then Translations.text(" (change it there)") else ""
        each.about.text = Translations.text("{title} · {source}{fileNote}{here}", {
            title = Players.shownText(row.title),
            source = row.source,
            fileNote = fileNote,
            here = here,
        })
        each.change.visible = row.canChange
        each.change.enabled = #givable > 0
        each.takeAway.visible = row.canChange
    end

    local function show(rows: { RankRow }, total: number, from: number)
        local search = pager.searchText()
        nobody.visible = total == 0
        nobody.text = if search ~= "" then Translations.text('Nobody with a rank has "{search}" in their name.', { search = search }) else Translations.text("Nobody has a rank yet.")
        for index, each in cards do
            dress(each, rows[index])
        end
        pager.show(from, #rows, total)
    end

    -- Shown by their titles. The lowest rank is picked to start
    -- with, so a slip never makes anyone a superadmin. Every answer
    -- brings them, so the dropdown only changes when they do.
    local function setRanks(names: { string }, titles: { string })
        local options = if #titles > 0 then titles else { Translations.text("(none you can give)") }
        if table.concat(options, "\n") ~= table.concat(rankPick.options, "\n") then
            rankPick.options = options
            rankPick.selected = math.max(1, #names)
        end
        givable = names
        for _, each in cards do
            each.change.enabled = #names > 0
        end
    end

    return { show = show, setRanks = setRanks, showDefinitions = definitions.show, showRoles = rolesView.show }
end

return table.freeze({ build = build })
