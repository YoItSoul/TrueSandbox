--!strict

-- ============================================================
-- The main menu: asking before the game closes
-- ============================================================
-- Quit at the right end of the top bar asks first, and so do B on
-- a controller and Escape on Play, the top of the menu. A small
-- card over the dimmed menu:
--
--   Done for now?
--   The game will close.
--   [Quit]   Keep playing
--
-- Keep playing has the focus, so pressing B twice never closes
-- the game. Keep playing, B, or Escape closes the card with
-- nothing changed. Quit calls Session.quit, which only a menu can
-- call, and only here: it refuses during a game, so no server can
-- close your game.
-- ============================================================

local Layout = require("./layout")

local CARD_WIDTH = Layout.scaled(560)
local BUTTON_WIDTH = Layout.scaled(220)
local WHAT_QUIT_DOES = "The game will close."

export type QuitCard = {
    open: (returnTo: UIWidget) -> (),
    close: () -> (),
    isOpen: () -> boolean,
}

-- `changed` runs as the card opens and closes, so the hint bar
-- can say what B does now.
local function build(changed: () -> ()): QuitCard
    local sizes = UI.getTheme().sizes
    local shade = UI.panel({ anchor = "fill", box = "shade", level = "popup", visible = false })
    local card = UI.panel({
        anchor = "center",
        level = "popup",
        box = "window",
        gap = sizes.gapMedium,
        width = CARD_WIDTH,
        visible = false,
    })
    UI.label({ parent = card, text = "Done for now?", role = "heading" })
    local line = UI.label({
        parent = card,
        text = WHAT_QUIT_DOES,
        width = CARD_WIDTH - 2 * sizes.gapHuge,
    })
    local row = UI.panel({ parent = card, layout = "row", gap = sizes.gapSmall })
    local quit = UI.button({
        parent = row,
        text = "Quit",
        style = "primary",
        align = "center",
        width = BUTTON_WIDTH,
    })
    local keepPlaying =
        UI.button({ parent = row, text = "Keep playing", align = "center", width = BUTTON_WIDTH })
    local focusAfter: UIWidget? = nil

    local function close()
        shade.visible = false
        card.visible = false
        local widget = focusAfter
        focusAfter = nil
        if widget then
            widget:focus()
        end
        changed()
    end

    local function open(returnTo: UIWidget)
        focusAfter = returnTo
        line.text = WHAT_QUIT_DOES
        shade.visible = true
        card.visible = true
        keepPlaying:focus()
        changed()
    end

    quit.pressed:connect(function()
        local ok, problem = pcall(Session.quit)
        if not ok then
            line.text = tostring(problem)
        end
    end)
    keepPlaying.pressed:connect(close)

    return {
        open = open,
        close = close,
        isOpen = function()
            return card.visible
        end,
    }
end

return table.freeze({ build = build })
