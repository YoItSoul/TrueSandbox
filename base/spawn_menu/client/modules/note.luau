--!strict

-- ============================================================
-- The spawn menu: saying why something didn't spawn
-- ============================================================
-- Clicking a tile asks the server to spawn it (Spawnlist.request).
-- The server can say no: the game mode doesn't allow spawning
-- right now, the thing was taken off the list, you're asking too
-- fast. Its answer says why, in words meant for players, so the
-- menu shows them on a small card instead of doing nothing.
--
-- The card sits over the tiles, near their bottom, for a few
-- seconds. It draws over the menu (level = "popup") and lets the
-- pointer through (clickThrough), so it never blocks a click. It
-- isn't inside the menu's window: with hold Q, you often let go
-- before the answer comes back, and the note still shows, low in
-- the middle of the screen. A newer note takes the old one's
-- place. Timers wait on the game's clock, so it stays up just as
-- long at any frame rate.
-- ============================================================

local Layout = require("./layout")

local SHOWN_SECONDS = 4

export type Note = {
    say: (text: string) -> (),
}

local function build(): Note
    local card = UI.panel({
        anchor = "center",
        offset = Layout.NOTE_OFFSET,
        box = "card",
        width = Layout.NOTE_WIDTH,
        level = "popup",
        visible = false,
        clickThrough = true,
    })
    Layout.onRefresh(function()
        card.offset = Layout.NOTE_OFFSET
    end)
    local text = UI.label({
        parent = card,
        text = "",
        align = "center",
        width = Layout.NOTE_WIDTH - 2 * Layout.GAP,
    })
    local hiding: Connection? = nil

    local function say(said: string)
        text.text = said
        card.visible = true
        if hiding then
            hiding:disconnect()
        end
        hiding = Timers.after(SHOWN_SECONDS, function()
            card.visible = false
            hiding = nil
        end)
    end

    return { say = say }
end

return table.freeze({ build = build })
