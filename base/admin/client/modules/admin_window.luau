--!strict

-- ============================================================
-- Admin: the window
-- ============================================================
-- One window in the middle of the screen, in the game's soft look,
-- laid out like the game's own Settings window:
--
--   Admin           Your rank here: Superadmin      [Go on duty]
--   side list  | the page
--   Players    |
--   Bans       |
--   Ranks      |
--   Reports    |
--   Server     |
--   Log        |
--   what the last thing you did did          B closes this
--
-- A panel on its own gets the "window" box. The side list is the
-- darker "side" box, with a quiet button per page that turns into
-- the highlighted pill when its page is open. This file only makes
-- the empty parts; the pages fill them in.
-- ============================================================

local WINDOW_WIDTH = 1500
local SIDE_WIDTH = 280
local BODY_HEIGHT = 780
local KEYS_WIDTH = 640
local DUTY_WIDTH = 300

local PAGE_NAMES = table.freeze({ "Players", "Bans", "Ranks", "Reports", "Server", "Log" })

export type Window = {
    window: UIPanel,
    rankLine: UILabel,
    dutyButton: UIButton,
    pageButtons: { UIButton },
    pages: { UIPanel },
    status: UILabel,
    keys: UILabel,
    pageWidth: number,
    pageHeight: number,
}

local function buildSide(parent: UIPanel, sizes: UIThemeSizes): { UIButton }
    local side = UI.panel({
        parent = parent,
        box = "side",
        gap = sizes.gapTiny,
        width = SIDE_WIDTH,
        height = BODY_HEIGHT,
    })
    local buttons = {}
    for index, name in PAGE_NAMES do
        local button = UI.button({
            parent = side,
            text = Translations.text(name),
            style = "quiet",
            selected = index == 1,
            width = SIDE_WIDTH - 2 * sizes.gapLarge,
        })
        table.insert(buttons, button)
    end
    return buttons
end

local function build(): Window
    local sizes = UI.getTheme().sizes
    local window = UI.panel({
        anchor = "center",
        gap = sizes.gapMedium,
        width = WINDOW_WIDTH,
        visible = false,
    })
    local inside = WINDOW_WIDTH - 2 * sizes.gapHuge
    local pageWidth = inside - SIDE_WIDTH - sizes.gapLarge

    local top = UI.panel({ parent = window, layout = "row", gap = sizes.gapLarge })
    UI.label({ parent = top, text = Translations.text("Admin"), role = "title", width = SIDE_WIDTH })
    local rankLine = UI.label({
        parent = top,
        text = "",
        role = "small",
        verticalAlign = "center",
        width = pageWidth - DUTY_WIDTH - sizes.gapLarge,
    })
    -- Going on duty unlocks noclip, god, teleports, and the rest;
    -- off duty you play like anyone. Hidden when this server doesn't
    -- use duty.
    local dutyButton = UI.button({ parent = top, text = Translations.text("Go on duty"), width = DUTY_WIDTH, visible = false })

    local body = UI.panel({ parent = window, layout = "row", gap = sizes.gapLarge })
    local pageButtons = buildSide(body, sizes)
    local pages = {}
    for index in PAGE_NAMES do
        table.insert(pages, UI.panel({
            parent = body,
            gap = sizes.gapMedium,
            width = pageWidth,
            visible = index == 1,
        }))
    end

    local bottom = UI.panel({ parent = window, layout = "row", gap = sizes.gapLarge })
    local status = UI.label({
        parent = bottom,
        text = "",
        role = "small",
        width = inside - KEYS_WIDTH - sizes.gapLarge,
    })
    local keys = UI.label({
        parent = bottom,
        text = "",
        rich = true,
        role = "small",
        align = "end",
        width = KEYS_WIDTH,
    })
    return {
        window = window,
        rankLine = rankLine,
        dutyButton = dutyButton,
        pageButtons = pageButtons,
        pages = pages,
        status = status,
        keys = keys,
        pageWidth = pageWidth,
        pageHeight = BODY_HEIGHT,
    }
end

-- Shows one page and lights up its button.
local function showPage(view: Window, picked: number)
    for index, page in view.pages do
        page.visible = index == picked
        view.pageButtons[index].selected = index == picked
    end
end

return table.freeze({ build = build, showPage = showPage, PAGE_NAMES = PAGE_NAMES })
