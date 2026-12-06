--!strict

-- ============================================================
-- The spawn menu: pages of tiles
-- ============================================================
-- A server can list thousands of things on one tab, and a mod can
-- have at most 2,000 widgets at once (a tile is five to seven). So
-- the grid shows PAGE_SIZE things at a time, a page, and this row
-- under the tiles turns the pages: Previous, where you are ("Page
-- 2 of 24"), and Next. However long the list, the grid never needs
-- more than PAGE_SIZE tiles, and turning a page changes what they
-- show (tiles.luau) instead of making new ones.
--
-- Why pages, and not a list that only keeps the rows you can see
-- and reuses them as you scroll (a scroll's `scrollTop` and
-- `scrolled` tell a mod which rows those are, so it could): the
-- arrow keys and the d-pad reach every tile and the two buttons
-- like anything else, a page is a place you can come back to,
-- and the number of widgets stays the same whatever the list.
--
-- The row only shows when there's more than one page. A new tab,
-- search, or side-list pick starts again at page 1 (`startOver`);
-- a refill of the same list, like a new favorite or a thing the
-- server took away, keeps your page.
-- ============================================================

local Layout = require("./layout")

-- 20 rows of 5: at most 700 widgets for the tiles, which leaves
-- plenty of the 2,000 for everything else.
local PAGE_SIZE = 100
local BUTTON_WIDTH = 200

-- Which of the `total` things are on the page now (`first` to
-- `last`, counted from 1), and which page of how many it is.
export type Page = {
    first: number,
    last: number,
    number: number,
    count: number,
    total: number,
}

export type Pager = {
    show: (total: number, startOver: boolean) -> Page,
}

-- `parent` is the scroll the tiles are in, so the row comes after
-- them, at the end. `turned` hears the new page when a button
-- turns it.
local function build(parent: UIParent, turned: (Page) -> ()): Pager
    local row = UI.panel({ parent = parent, layout = "row", gap = Layout.GAP, visible = false })
    local previous = UI.button({ parent = row, text = "Previous", width = BUTTON_WIDTH })
    local where = UI.label({
        parent = row,
        text = "",
        align = "center",
        verticalAlign = "center",
        width = Layout.SECTION_WIDTH - 2 * (BUTTON_WIDTH + Layout.GAP),
        height = Layout.ROW_HEIGHT,
    })
    local nextButton = UI.button({ parent = row, text = "Next", width = BUTTON_WIDTH })
    Layout.onRefresh(function()
        where.width = Layout.SECTION_WIDTH - 2 * (BUTTON_WIDTH + Layout.GAP)
        where.height = Layout.ROW_HEIGHT
    end)
    local pageNumber = 1
    local total = 0

    local function pageCount(): number
        return math.max(1, math.ceil(total / PAGE_SIZE))
    end

    local function current(): Page
        local first = (pageNumber - 1) * PAGE_SIZE + 1
        return {
            first = first,
            last = math.min(total, first + PAGE_SIZE - 1),
            number = pageNumber,
            count = pageCount(),
            total = total,
        }
    end

    local function redraw(page: Page)
        row.visible = page.count > 1
        where.text = `Page {page.number} of {page.count}`
        previous.enabled = page.number > 1
        nextButton.enabled = page.number < page.count
    end

    -- A list of `total` things to show. A shorter list than before
    -- keeps you on the last page it has.
    local function show(newTotal: number, startOver: boolean): Page
        total = newTotal
        pageNumber = if startOver then 1 else math.clamp(pageNumber, 1, pageCount())
        local page = current()
        redraw(page)
        return page
    end

    local function turn(by: number)
        local wanted = math.clamp(pageNumber + by, 1, pageCount())
        if wanted == pageNumber then
            return
        end
        pageNumber = wanted
        local page = current()
        redraw(page)
        turned(page)
    end

    previous.pressed:connect(function()
        turn(-1)
    end)
    nextButton.pressed:connect(function()
        turn(1)
    end)

    return { show = show }
end

return table.freeze({ build = build, PAGE_SIZE = PAGE_SIZE })
