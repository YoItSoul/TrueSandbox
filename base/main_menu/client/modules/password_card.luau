--!strict

-- ============================================================
-- The main menu: asking for a server's password
-- ============================================================
-- Picking a server with a lock opens this card where the server's
-- details were: its name, a password box, Join and Cancel. The
-- menu asks, never the server: a server's own mods can't draw a
-- password box over the menu, so a box here is always the game's.
-- B or Escape cancels.
--
-- The password goes to Session.join with the address and port,
-- the same way as typing it on Join a game. It's never kept.
-- ============================================================

local Layout = require("./layout")

local sizes = UI.getTheme().sizes
local BUTTON_WIDTH = 180
local FIELD_WIDTH = Layout.DETAILS_WIDTH - 2 * BUTTON_WIDTH - 2 * Layout.GAP

export type PasswordCard = {
    open: (server: ListedServer) -> (),
    close: () -> (),
    isOpen: () -> boolean,
    onClosed: (callback: () -> ()) -> (),
}

local function build(
    parent: UIParent,
    join: (server: ListedServer, password: string) -> ()
): PasswordCard
    local card = UI.panel({
        parent = parent,
        box = "inset",
        gap = Layout.SMALL_GAP,
        width = Layout.PAGE_WIDTH,
        visible = false,
    })
    local asking = UI.label({ parent = card, text = "", width = Layout.DETAILS_WIDTH })
    local row = UI.panel({ parent = card, layout = "row", gap = Layout.GAP })
    local field = UI.textField({
        parent = row,
        placeholder = "Password",
        secret = true,
        width = FIELD_WIDTH,
    })
    local joinButton = UI.button({
        parent = row,
        text = "Join",
        style = "primary",
        align = "center",
        width = BUTTON_WIDTH,
    })
    local cancel =
        UI.button({ parent = row, text = "Cancel", align = "center", width = BUTTON_WIDTH })
    local picked: ListedServer? = nil
    local whenClosed: () -> () = function() end

    local function close()
        picked = nil
        field.text = ""
        card.visible = false
        whenClosed()
    end

    local function submit(password: string)
        local server = picked
        if server and password ~= "" then
            join(server, password)
        end
    end

    local function open(server: ListedServer)
        picked = server
        local name = UI.fit(server.title, Layout.DETAILS_WIDTH / 2, { textSize = sizes.bodyText })
        asking.text = `{name} needs a password.`
        field.text = ""
        card.visible = true
        field:focus()
    end

    joinButton.pressed:connect(function()
        submit(field.text)
    end)
    field.submitted:connect(submit)
    cancel.pressed:connect(close)
    return {
        open = open,
        close = close,
        isOpen = function()
            return card.visible
        end,
        onClosed = function(callback)
            whenClosed = callback
        end,
    }
end

return table.freeze({ build = build })
