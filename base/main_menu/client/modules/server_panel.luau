--!strict

-- ============================================================
-- The main menu: the server you picked
-- ============================================================
-- The right column of Servers: the map's picture (when you have the
-- map), the server's name, its own description, what it plays and
-- how full it is, then its tags, rating, version and address, a
-- Copy address button, its password box if it has one, JOIN, and
-- your name. With nothing picked, it says so.
--
-- With streamer mode on in the game's settings, the address is left
-- out and Copy address is greyed out, so nobody watching learns
-- where you play. Long text is cut short with "…" (UI.fit), so the
-- column never grows.
-- ============================================================

local Layout = require("./layout")
local Library = require("./library")
local OptionRows = require("./option_rows")
local Picture = require("./picture")
local PlayerName = require("./player_name")
local ServerTable = require("./server_table")

local MIDDLE_DOT = " · "
local USUAL_PORT = 27020
local DESCRIPTION_LINES = 2
local NO_DESCRIPTION = "Its host hasn't written a description yet."
local NOTHING_PICKED = "Pick a server"
local NOT_LISTED = "Not on the public list right now"
local COPY_HELP = "Copies this server's address, so you can send it to a friend."
local MILLISECONDS = 1000

export type ServerPanel = {
    show: (entry: ServerTable.Entry?) -> (),
    join: UIButton,
    password: () -> string,
    focusPassword: () -> (),
}

-- What friends would type: the port only when it isn't the usual one.
local function joinAddress(server: ListedServer): string
    if server.port == USUAL_PORT then
        return server.address
    end
    return `{server.address}:{server.port}`
end

local function addressOf(entry: ServerTable.Entry): string?
    local server, recent = entry.server, entry.recent
    if server then
        return joinAddress(server)
    end
    return if recent then recent.address else nil
end

local function playingLine(server: ListedServer): string
    local parts: { string } = {}
    for _, part in { server.gameMode, server.subName, server.map } do
        if part then
            table.insert(parts, part)
        end
    end
    table.insert(parts, `{server.players}/{server.maxPlayers}`)
    local ping = server.pingSeconds
    if ping then
        table.insert(parts, `{math.max(1, math.floor(ping * MILLISECONDS + 0.5))} ms`)
    end
    return table.concat(parts, MIDDLE_DOT)
end

local function factsLine(entry: ServerTable.Entry): string
    local facts: { string } = {}
    local server = entry.server
    if server then
        if not server.isListed then
            table.insert(facts, NOT_LISTED)
        end
        if #server.tags > 0 then
            table.insert(facts, table.concat(server.tags, ", "))
        end
        if server.rating then
            table.insert(facts, `Rated {server.rating} by its host`)
        end
        if server.version then
            table.insert(facts, `Version {server.version}`)
        end
    end
    local address = addressOf(entry)
    if address and not Accessibility.current().streamerMode then
        table.insert(facts, address)
    end
    return table.concat(facts, MIDDLE_DOT)
end

-- The map's picture when this game has the map: by id, or by name.
local function mapOf(library: Library.Library, server: ListedServer?): MapDescriptor?
    local name = if server then server.map else nil
    if not name then
        return nil
    end
    local found = library.map(name)
    if found then
        return found
    end
    for _, map in library.maps do
        if string.lower(map.name) == string.lower(name) then
            return map
        end
    end
    return nil
end

local function build(parent: UIParent, library: Library.Library): ServerPanel
    local column = UI.panel({ parent = parent, gap = Layout.LINE, width = Layout.RIGHT_WIDTH })
    local picture = UI.canvas({
        parent = column,
        width = Layout.PICTURE_WIDTH,
        height = Layout.BIG_PICTURE_HEIGHT,
        draw = function() end,
    })
    local scroll = UI.scroll({
        parent = column,
        width = Layout.RIGHT_WIDTH,
        height = Layout.INFO_HEIGHT + Layout.OPTIONS_HEIGHT,
        gap = 0,
    })
    local holder = UI.panel({ parent = scroll, layout = "row", gap = 0 })
    UI.panel({ parent = holder, box = "none", width = Layout.TEXT_EDGE, height = 1 })
    local words = UI.panel({ parent = holder, gap = Layout.TINY_GAP, width = Layout.RIGHT_INSIDE })
    UI.panel({ parent = words, box = "none", width = 1, height = Layout.SMALL_GAP })
    local title = UI.label({ parent = words, text = "", role = "heading", width = Layout.RIGHT_INSIDE })
    local about = UI.label({ parent = words, text = "", role = "small", width = Layout.RIGHT_INSIDE })
    local playing = UI.label({ parent = words, text = "", role = "number", width = Layout.RIGHT_INSIDE })
    local facts = UI.label({ parent = words, text = "", role = "small", width = Layout.RIGHT_INSIDE })
    local copy = UI.button({ parent = words, text = "Copy address", style = "quiet", tooltip = COPY_HELP, enabled = false })
    local passwordRow = OptionRows.row(scroll, "Password")
    local password = OptionRows.textField(passwordRow, { placeholder = "the server's password", secret = true })
    passwordRow.visible = false
    local typed = ""
    password.changed:connect(function(text)
        typed = text
    end)
    local join = UI.button({
        parent = column,
        text = "JOIN",
        style = "primary",
        role = "title",
        align = "center",
        enabled = false,
        width = Layout.RIGHT_WIDTH,
        height = Layout.PLAY_HEIGHT,
    })
    PlayerName.row(column)

    local shown: ServerTable.Entry? = nil
    local function show(entry: ServerTable.Entry?)
        local sizes = UI.getTheme().sizes
        if not shown or not entry or shown.key ~= entry.key then
            password.text = ""
            typed = ""
        end
        shown = entry
        local server = if entry then entry.server else nil
        local recent = if entry then entry.recent else nil
        local name = if server then server.title elseif recent then recent.title else NOTHING_PICKED
        title.text = UI.fit(string.upper(name), Layout.RIGHT_INSIDE, { textSize = sizes.headingText, bold = true })
        local said = if server then server.description or NO_DESCRIPTION else ""
        about.text = UI.fit(said, Layout.RIGHT_INSIDE, { textSize = sizes.smallText, lines = DESCRIPTION_LINES })
        playing.text = if server then UI.fit(playingLine(server), Layout.RIGHT_INSIDE, { textSize = sizes.smallText }) else ""
        facts.text = if entry then UI.fit(factsLine(entry), Layout.RIGHT_INSIDE, { textSize = sizes.smallText, lines = 2 }) else ""
        copy.visible = entry ~= nil
        copy.enabled = entry ~= nil and not Accessibility.current().streamerMode
        passwordRow.visible = server ~= nil and server.hasPassword
        join.enabled = entry ~= nil
        local map = mapOf(library, server)
        if map then
            picture.draw = Picture.drawing({ picture = map.picture, sky = map.sky, name = map.name })
        else
            picture.draw = function(paint: Painter, width: number, height: number)
                paint:rect({ width = width, height = height, color = UI.getTheme().colors.sunken })
            end
        end
    end
    copy.pressed:connect(function()
        local address = if shown then addressOf(shown) else nil
        if address and not Accessibility.current().streamerMode then
            UI.copy(address)
        end
    end)
    show(nil)

    Layout.onRefresh(function()
        column.width = Layout.RIGHT_WIDTH
        picture.width = Layout.PICTURE_WIDTH
        picture.height = Layout.BIG_PICTURE_HEIGHT
        scroll.width = Layout.RIGHT_WIDTH
        scroll.height = Layout.INFO_HEIGHT + Layout.OPTIONS_HEIGHT
        join.width = Layout.RIGHT_WIDTH
        for _, label in { title, about, playing, facts } do
            label.width = Layout.RIGHT_INSIDE
        end
        show(shown)
    end)

    return {
        show = show,
        join = join,
        password = function()
            return typed
        end,
        focusPassword = function()
            password:focus()
        end,
    }
end

return table.freeze({ build = build, joinAddress = joinAddress, addressOf = addressOf })
