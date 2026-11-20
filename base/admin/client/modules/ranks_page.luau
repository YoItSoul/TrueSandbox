--!strict

-- ============================================================
-- Admin: the Ranks page
-- ============================================================
-- Two views, picked at the top:
--
-- People: everyone with a rank, here or not, highest first.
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
-- ============================================================

local RankDefinitions = require("./rank_definitions")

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
}

export type Page = {
    show: (rows: { RankRow }) -> (),
    setRanks: (ranks: { string }) -> (),
    showDefinitions: (facts: RankDefinitions.Facts) -> (),
}

local function build(parent: UIPanel, width: number, height: number, handlers: Handlers): Page
    local sizes = UI.getTheme().sizes
    local views = UI.panel({ parent = parent, layout = "row", gap = sizes.gapSmall })
    local peopleButton = UI.button({ parent = views, text = "People", look = "quiet", selected = true, width = VIEW_WIDTH })
    local ranksButton = UI.button({ parent = views, text = "Ranks", look = "quiet", width = VIEW_WIDTH })
    local viewHeight = height - sizes.control - sizes.gapMedium
    local people = UI.panel({ parent = parent, gap = sizes.gapMedium, width = width })
    local ranks = UI.panel({ parent = parent, gap = sizes.gapMedium, width = width, visible = false })

    local function pick(isPeople: boolean)
        people.visible = isPeople
        ranks.visible = not isPeople
        peopleButton.selected = isPeople
        ranksButton.selected = not isPeople
    end
    peopleButton.pressed:connect(function()
        pick(true)
    end)
    ranksButton.pressed:connect(function()
        pick(false)
    end)

    local top = UI.panel({ parent = people, layout = "row", gap = sizes.gapSmall })
    UI.label({ parent = top, text = "Change a rank to", verticalAlign = "center" })
    local rankPick =
        UI.dropdown({ parent = top, options = { "(none you can give)" }, width = PICK_WIDTH })
    local list = UI.scroll({
        parent = people,
        width = width,
        height = viewHeight - sizes.control - sizes.gapMedium,
        gap = sizes.gapSmall,
    })
    local inside = width - 2 * (sizes.focusRing + sizes.focusGap) - sizes.gapMedium
    local textWidth = inside - 2 * BUTTON_WIDTH - 4 * sizes.gapLarge
    local givable: { string } = {}
    local definitions = RankDefinitions.build(ranks, width, viewHeight, handlers.editRank)

    local function addCard(row: RankRow)
        local card = UI.panel({
            parent = list,
            box = "card",
            layout = "row",
            gap = sizes.gapLarge,
            width = inside,
        })
        local words = UI.panel({ parent = card, gap = 2, width = textWidth })
        UI.label({ parent = words, text = Players.shownText(row.name) })
        local here = if row.isHere then " · here" else " · not on now"
        local fileNote = if row.source == "admin.toml" then " (change it there)" else ""
        local about = `{Players.shownText(row.title)} · {row.source}{fileNote}{here}`
        UI.label({ parent = words, text = about, role = "small", width = textWidth })
        if not row.canChange then
            return
        end
        local change = UI.button({
            parent = card,
            text = "Change",
            width = BUTTON_WIDTH,
            enabled = #givable > 0,
        })
        change.pressed:connect(function()
            local rank = givable[rankPick.selected]
            if rank then
                handlers.setRank(row.accountId, rank)
            end
        end)
        local takeAway = UI.button({ parent = card, text = "Take away", width = BUTTON_WIDTH })
        takeAway.pressed:connect(function()
            handlers.setRank(row.accountId, "")
        end)
    end

    local function show(rows: { RankRow })
        list:destroyChildren()
        if #rows == 0 then
            UI.label({ parent = list, text = "Nobody has a rank yet.", role = "small" })
        end
        for _, row in rows do
            addCard(row)
        end
    end

    -- The lowest rank is picked to start with, so a slip never
    -- makes anyone a superadmin.
    local function setRanks(names: { string })
        givable = names
        rankPick.options = if #names > 0 then names else { "(none you can give)" }
        rankPick.selected = math.max(1, #names)
    end

    return { show = show, setRanks = setRanks, showDefinitions = definitions.show }
end

return table.freeze({ build = build })
