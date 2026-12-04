--!strict

-- ============================================================
-- Admin: a search box and pages, over a list
-- ============================================================
-- The Players, Bans, and Ranks pages show their list a page at a
-- time, so a server with 500 players or 1,000 bans is as quick to
-- browse as one with five:
--
--   [ Search names ........................ ]
--   Previous     11 to 20 of 500      Next
--
-- Typing asks the server for the first page of what fits; Previous
-- and Next ask for the page before or after. The server sends the
-- page (server/modules/menu_lists.luau), and show() says where it is.
-- ============================================================

local BUTTON_WIDTH = 140

export type Pager = {
    show: (from: number, count: number, total: number) -> (),
    searchText: () -> string,
}

local function build(
    parent: UIPanel,
    width: number,
    perPage: number,
    browse: (search: string, from: number) -> ()
): Pager
    local sizes = UI.getTheme().sizes
    local box = UI.panel({ parent = parent, gap = sizes.gapSmall, width = width })
    local search = UI.textField({ parent = box, placeholder = Translations.text("Search names"), width = width })
    local turns = UI.panel({ parent = box, layout = "row", gap = sizes.gapSmall, width = width })
    local before = UI.button({ parent = turns, text = Translations.text("Previous"), style = "quiet", width = BUTTON_WIDTH })
    local place = UI.label({
        parent = turns,
        text = "",
        role = "small",
        align = "center",
        verticalAlign = "center",
        grow = true,
    })
    local after = UI.button({ parent = turns, text = Translations.text("Next"), style = "quiet", width = BUTTON_WIDTH })
    local typed = ""
    local first = 1

    search.changed:connect(function(text)
        typed = text
        browse(typed, 1)
    end)
    before.pressed:connect(function()
        browse(typed, math.max(1, first - perPage))
    end)
    after.pressed:connect(function()
        browse(typed, first + perPage)
    end)

    local function show(from: number, count: number, total: number)
        first = from
        before.enabled = from > 1
        after.enabled = from + count - 1 < total
        turns.visible = total > perPage
        place.text = if count > 0 then Translations.text("{from} to {last} of {total}", { from = from, last = from + count - 1, total = total }) else ""
    end

    return {
        show = show,
        searchText = function()
            return typed
        end,
    }
end

return table.freeze({ build = build })
