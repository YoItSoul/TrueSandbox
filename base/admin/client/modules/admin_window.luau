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
--
-- It's at most WINDOW_WIDTH by BODY_HEIGHT. On a smaller screen it
-- keeps SCREEN_EDGE pixels from the sides, and stays clear of Base's
-- health and ammo cards at the bottom (32 pixels up and 3.2 times
-- the HUD text tall): the side list and the page get narrower, and
-- the page shorter. It's sized for the screen it's made on.
-- ============================================================

local WINDOW_WIDTH = 1500
local SIDE_WIDTH = 280
local LEAST_SIDE_WIDTH = 180
local BODY_HEIGHT = 780
local DUTY_WIDTH = 300
local SCREEN_EDGE = 32
-- The title row, the status line under the body, and the window's own
-- padding and gaps, about.
local AROUND_BODY = 150

type Fit = { width: number, side: number, body: number }

local function fitted(): Fit
    local screenWidth, screenHeight = UI.screenSize()
    local width = math.min(WINDOW_WIDTH, math.floor(screenWidth - 2 * SCREEN_EDGE))
    local side = math.max(LEAST_SIDE_WIDTH, math.floor(SIDE_WIDTH * width / WINDOW_WIDTH))
    local sizes = UI.getTheme().sizes
    local clearOfCards = SCREEN_EDGE + math.round(sizes.hudText * 3.2) + sizes.gapMedium
    local body = math.min(BODY_HEIGHT, math.floor(screenHeight - 2 * clearOfCards - AROUND_BODY))
    return { width = width, side = side, body = body }
end

local PAGE_NAMES = table.freeze({ "Players", "Bans", "Ranks", "Reports", "Server", "Log" })

export type Window = {
    window: UIPanel,
    rankLine: UILabel,
    dutyButton: UIButton,
    pageButtons: { UIButton },
    pages: { UIPanel },
    status: UILabel,
    pageWidth: number,
    pageHeight: number,
}

local function buildSide(parent: UIPanel, sizes: UIThemeSizes, fit: Fit): { UIButton }
    local side = UI.panel({
        parent = parent,
        box = "side",
        gap = sizes.gapTiny,
        width = fit.side,
        height = fit.body,
    })
    local buttons = {}
    for index, name in PAGE_NAMES do
        local button = UI.button({
            parent = side,
            text = Translations.text(name),
            style = "quiet",
            selected = index == 1,
            width = fit.side - 2 * sizes.gapLarge,
        })
        table.insert(buttons, button)
    end
    return buttons
end

local function build(): Window
    local sizes = UI.getTheme().sizes
    local fit = fitted()
    local window = UI.panel({
        anchor = "center",
        gap = sizes.gapMedium,
        width = fit.width,
        visible = false,
    })
    local inside = fit.width - 2 * sizes.gapHuge
    local pageWidth = inside - fit.side - sizes.gapLarge
    local dutyWidth = math.min(DUTY_WIDTH, math.floor(pageWidth / 3))

    local top = UI.panel({ parent = window, layout = "row", gap = sizes.gapLarge })
    UI.label({ parent = top, text = Translations.text("Admin"), role = "title", width = fit.side })
    local rankLine = UI.label({
        parent = top,
        text = "",
        role = "small",
        verticalAlign = "center",
        width = pageWidth - dutyWidth - sizes.gapLarge,
    })
    -- Going on duty unlocks noclip, god, teleports, and the rest;
    -- off duty you play like anyone. Hidden when this server doesn't
    -- use duty.
    local dutyButton = UI.button({ parent = top, text = Translations.text("Go on duty"), width = dutyWidth, visible = false })

    local body = UI.panel({ parent = window, layout = "row", gap = sizes.gapLarge })
    local pageButtons = buildSide(body, sizes, fit)
    local pages = {}
    for index in PAGE_NAMES do
        table.insert(pages, UI.panel({
            parent = body,
            gap = sizes.gapMedium,
            width = pageWidth,
            visible = index == 1,
        }))
    end

    local status = UI.label({
        parent = window,
        text = "",
        role = "small",
        width = inside,
    })
    return {
        window = window,
        rankLine = rankLine,
        dutyButton = dutyButton,
        pageButtons = pageButtons,
        pages = pages,
        status = status,
        pageWidth = pageWidth,
        pageHeight = fit.body,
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
