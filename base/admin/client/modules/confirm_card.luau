--!strict

-- ============================================================
-- Admin: "Are you sure?"
-- ============================================================
-- A small card over the admin menu for the changes the server
-- wants confirmed (giving or taking a rank that can give ranks):
--
--   Are you sure?
--   Make Bea Superadmin? They'll be able to give and take ranks too.
--   [Confirm]   Cancel
--
-- Confirm only sends the request again with confirmed set; the
-- server checks everything a second time anyway.
-- ============================================================

local CARD_WIDTH = 760
local BUTTON_WIDTH = 220

export type Card = { ask: (question: string, onConfirm: () -> ()) -> () }

local function build(): Card
    local sizes = UI.getTheme().sizes
    local card = UI.panel({
        anchor = "center",
        level = "popup",
        box = "window",
        gap = sizes.gapMedium,
        width = CARD_WIDTH,
        visible = false,
    })
    UI.label({ parent = card, text = Translations.text("Are you sure?"), role = "heading" })
    local question = UI.label({ parent = card, text = "", width = CARD_WIDTH - 2 * sizes.gapHuge })
    local row = UI.panel({ parent = card, layout = "row", gap = sizes.gapSmall })
    local confirm = UI.button({ parent = row, text = Translations.text("Confirm"), style = "primary", width = BUTTON_WIDTH })
    local cancel = UI.button({ parent = row, text = Translations.text("Cancel"), width = BUTTON_WIDTH })
    local waiting: (() -> ())? = nil

    confirm.pressed:connect(function()
        card.visible = false
        local onConfirm = waiting
        waiting = nil
        if onConfirm then
            onConfirm()
        end
    end)
    cancel.pressed:connect(function()
        card.visible = false
        waiting = nil
    end)

    local function ask(text: string, onConfirm: () -> ())
        question.text = text
        waiting = onConfirm
        card.visible = true
        cancel:focus()
    end

    return { ask = ask }
end

return table.freeze({ build = build })
