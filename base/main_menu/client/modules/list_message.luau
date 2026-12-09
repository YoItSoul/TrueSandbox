--!strict

-- ============================================================
-- The main menu: when there's no server to show
-- ============================================================
-- Takes the list's place and says why, with what helps next:
--
--   still finding        "Finding servers…"
--   nothing listed       how to put your own game on the list
--   nothing matches      a button that clears the search and
--                        filters
--   list unreachable     the game's reason, Try again, and Open
--                        the help page (the button, not its address)
--
-- Everything sits in the middle of the page.
--
-- The reasons come from the game (Session.serverList), so they
-- read the same as the game's own messages.
-- ============================================================

local Layout = require("./layout")

export type Message = {
    text: string,
    note: string?,
    helpPage: string?,
    canRetry: boolean,
    canClear: boolean,
}

export type Actions = {
    retry: () -> (),
    clear: () -> (),
}

export type ListMessage = {
    show: (message: Message?) -> (),
}

local BUTTON_WIDTH = 320

local function build(parent: UIParent, actions: Actions): ListMessage
    local box = UI.panel({
        parent = parent,
        gap = Layout.GAP,
        width = Layout.ROW_WIDTH,
        visible = false,
    })
    local text = UI.label({ parent = box, text = "", width = Layout.ROW_WIDTH, align = "center" })
    local note = UI.label({
        parent = box,
        text = "",
        role = "small",
        width = Layout.ROW_WIDTH,
        align = "center",
    })
    -- Empty panels that grow on both sides keep the buttons in the middle.
    local buttons = UI.panel({ parent = box, layout = "row", gap = Layout.GAP })
    UI.panel({ parent = buttons, grow = true })
    local retry =
        UI.button({ parent = buttons, text = "Try again", width = BUTTON_WIDTH, align = "center" })
    local openHelp = UI.button({
        parent = buttons,
        text = "Open the help page",
        width = BUTTON_WIDTH,
        align = "center",
    })
    local clear = UI.button({
        parent = buttons,
        text = "Clear search and filters",
        width = BUTTON_WIDTH,
        align = "center",
    })
    UI.panel({ parent = buttons, grow = true })
    -- Nothing is under the buttons, so Down stays on them instead of
    -- jumping across to the filters.
    for _, button in { retry, openHelp, clear } do
        button:setFocusNext("down", button)
    end
    local helpPage: string? = nil

    retry.pressed:connect(actions.retry)
    clear.pressed:connect(actions.clear)
    openHelp.pressed:connect(function()
        if helpPage then
            UI.openHelp(helpPage)
        end
    end)

    local function show(message: Message?)
        box.visible = message ~= nil
        if not message then
            return
        end
        helpPage = message.helpPage
        text.text = message.text
        note.text = message.note or ""
        note.visible = message.note ~= nil
        retry.visible = message.canRetry
        openHelp.visible = helpPage ~= nil
        clear.visible = message.canClear
        buttons.visible = message.canRetry or message.canClear or helpPage ~= nil
    end

    return { show = show }
end

return table.freeze({ build = build })
