--!strict

-- ============================================================
-- The main menu: the server you're pointing at
-- ============================================================
-- Under the list, a sunken strip (box = "inset") says more about
-- the row the pointer or the controller is on: the server's own
-- description, then whether it's off the public list (a favorite
-- asked directly), its tags, the age rating its host gave it, its
-- version, and the address it's joined at. A Copy address button
-- under them puts that address on the clipboard, for sending to a
-- friend. It copies only when pressed, and stays greyed out in
-- streamer mode, when the address isn't shown.
--
-- With streamer mode on in the game's settings, the address is
-- left out, so nobody watching learns where you play. Long text is
-- cut short with "…" (UI.fit), so the strip never grows.
-- ============================================================

local Layout = require("./layout")
local MenuKeys = require("./menu_keys")

local sizes = UI.getTheme().sizes
local MIDDLE_DOT = " · "
local USUAL_PORT = 27020
local DESCRIPTION_LINES = 2
local JOIN = "Press a server to join it."
local NO_DESCRIPTION = "Its host hasn't written a description yet."
local NOT_LISTED = "Not on the public list right now"
local TAG_SEPARATOR = ", "
local COPY_WIDTH = 180
local COPY_HELP = "Copies this server's address, so you can send it to a friend."

export type Details = {
    show: (server: ListedServer?) -> (),
    setVisible: (isVisible: boolean) -> (),
}

-- What friends would type: the port only when it isn't the usual one.
local function joinAddress(server: ListedServer): string
    if server.port == USUAL_PORT then
        return server.address
    end
    return `{server.address}:{server.port}`
end

local function listed(words: { string }): string
    if #words < 2 then
        return words[1] or ""
    end
    return `{table.concat(words, TAG_SEPARATOR, 1, #words - 1)} and {words[#words]}`
end

local function factsOf(server: ListedServer): string
    local facts: { string } = {}
    if not server.isListed then
        table.insert(facts, NOT_LISTED)
    end
    if #server.tags > 0 then
        table.insert(facts, `Tagged {listed(server.tags)}`)
    end
    if server.rating then
        table.insert(facts, `Rated {server.rating} by its host`)
    end
    if server.version then
        table.insert(facts, `Running version {server.version}`)
    end
    if not Accessibility.current().streamerMode then
        table.insert(facts, joinAddress(server))
    end
    return table.concat(facts, MIDDLE_DOT)
end

local function hint(): string
    local how = MenuKeys.markOn("it")
    return if how then `{JOIN} {how} to add it to your favorites.` else JOIN
end

local function build(parent: UIParent): Details
    local strip = UI.panel({
        parent = parent,
        box = "inset",
        gap = Layout.TINY_GAP,
        width = Layout.PAGE_WIDTH,
    })
    local inside = Layout.DETAILS_WIDTH
    local description = UI.label({ parent = strip, text = hint(), role = "small", width = inside })
    local facts = UI.label({ parent = strip, text = "", role = "small", width = inside })
    local copy = UI.button({
        parent = strip,
        text = "Copy address",
        style = "quiet",
        align = "center",
        enabled = false,
        width = COPY_WIDTH,
        tooltip = COPY_HELP,
    })
    local pointed: ListedServer? = nil
    local small: UIFitOptions = { textSize = sizes.smallText, lines = DESCRIPTION_LINES }

    local function show(server: ListedServer?)
        pointed = server
        copy.enabled = server ~= nil and not Accessibility.current().streamerMode
        if not server then
            description.text = hint()
            facts.text = ""
            return
        end
        local said = server.description or NO_DESCRIPTION
        description.text = UI.fit(said, inside, small)
        facts.text = UI.fit(factsOf(server), inside, { textSize = sizes.smallText })
    end

    Events.InputDeviceChanged:connect(function()
        if not pointed then
            description.text = hint()
        end
    end)

    copy.pressed:connect(function()
        if pointed and not Accessibility.current().streamerMode then
            UI.copy(joinAddress(pointed))
        end
    end)

    local function setVisible(isVisible: boolean)
        strip.visible = isVisible
    end

    return { show = show, setVisible = setVisible }
end

return table.freeze({ build = build, joinAddress = joinAddress })
