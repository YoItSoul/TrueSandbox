--!strict

-- ============================================================
-- The main menu: Servers
-- ============================================================
-- Every server you can join, in three columns:
--
--   LISTS         | search  Sort Players ...... address [Join] | picture
--   Favorites  2  | SERVER          PLAYING     PLAYERS  PING  | NAME
--   Played on  4  | FAVORITES 2                               | about it
--   All servers   | PLAYED ON 1                               |
--   GAME MODES    | ALL SERVERS 128                           | JOIN
--   HIDE          |                                           |
--
-- Press a server to pick it, then JOIN (or press it again, or
-- Start). A server with a lock asks for its password beside JOIN.
-- To join someone directly, type their address in the box at the
-- top and press its Join: you need the mods they use, and any you
-- don't have download as you join. With streamer mode on, the
-- address box shows dots. The last address you joined stays in the
-- box (this menu's Storage), for coming back to the same game.
--
-- The game finds the list, not this mod: Session.serverList() gives
-- what it found, Events.ServerListChanged says when that changes,
-- and Session.refreshServerList() asks again. It asks each server
-- for its players and ping itself, so this page only decides what
-- to show (server_choice.luau). Favorites are the game's to keep: a
-- right-click or Y asks Session.addFavorite or removeFavorite. The
-- servers you played on come from Session.recentServers().
-- ============================================================

local BrowseText = require("./browse_text")
local Layout = require("./layout")
local Library = require("./library")
local ListMessage = require("./list_message")
local PlayerName = require("./player_name")
local ServerChoice = require("./server_choice")
local ServerPanel = require("./server_panel")
local ServerTable = require("./server_table")
local SideList = require("./side_list")

local MOST_ROWS = 100
local SORTS: { ServerChoice.SortOrder } = { "players", "ping", "name" }
local SORT_NAMES = { "Players", "Ping", "Name" }
local VIEW_NAMES = { "Favorites", "Played on", "All servers" }
local ADDRESS_HELP = "an address, like 192.168.1.20:27020"
local LAST_ADDRESS = "lastAddress"
local JOIN_WIDTH = 72

type View = "favorites" | "played" | "all"
local VIEWS: { View } = { "favorites", "played", "all" }

export type ServersPage = {
    open: () -> (),
    join: () -> (),
    back: () -> boolean,
    focusSearch: () -> (),
    favoritePointed: () -> (),
}

type State = {
    list: ServerList,
    view: View,
    mode: string?,
    sort: number,
    hideFull: boolean,
    hideEmpty: boolean,
    hideLocked: boolean,
    picked: ServerTable.Entry?,
    -- What's typed in the search, from its changed event.
    search: string,
}

local function keyOf(server: ListedServer): string
    return `{server.address} {server.port}`
end

-- The listed server a recent one is, if it's on the list.
local function listedAs(list: ServerList, recent: RecentServer): ListedServer?
    for _, server in list.servers do
        if server.address == recent.address or `{server.address}:{server.port}` == recent.address then
            return server
        end
    end
    return nil
end

-- ============================================================
-- 1. Which rows show, in which sections
-- ============================================================

local function filtersOf(state: State, search: string): ServerChoice.Filters
    return {
        search = search,
        mode = state.mode,
        tag = nil,
        favoritesOnly = false,
        hideFull = state.hideFull,
        hideEmpty = state.hideEmpty,
        hideLocked = state.hideLocked,
    }
end

local function entryOf(server: ListedServer): ServerTable.Entry
    return { key = keyOf(server), server = server, recent = nil }
end

local function playedOn(state: State, search: string): { ServerTable.Entry }
    local entries: { ServerTable.Entry } = {}
    local words = string.lower(search)
    for _, recent in Session.recentServers() do
        local server = listedAs(state.list, recent)
        local title = if server then server.title else recent.title
        if words == "" or string.find(string.lower(title), words, 1, true) then
            table.insert(entries, if server then entryOf(server) else { key = recent.address, server = nil, recent = recent })
        end
    end
    return entries
end

local function sectionsFor(state: State, search: string): ({ ServerTable.Section }, number)
    local matched = ServerChoice.matching(state.list.servers, filtersOf(state, search))
    local ordered = ServerChoice.sorted(matched, SORTS[state.sort])
    local favorites: { ServerTable.Entry } = {}
    local rest: { ServerTable.Entry } = {}
    for _, server in ordered do
        table.insert(if server.isFavorite then favorites else rest, entryOf(server))
    end
    local played = playedOn(state, search)
    local shown: { [string]: boolean } = {}
    for _, entry in favorites do
        shown[entry.key] = true
    end
    local playedOnly: { ServerTable.Entry } = {}
    for _, entry in played do
        if not shown[entry.key] then
            table.insert(playedOnly, entry)
            shown[entry.key] = true
        end
    end
    local others: { ServerTable.Entry } = {}
    for _, entry in rest do
        if not shown[entry.key] and #others < MOST_ROWS then
            table.insert(others, entry)
        end
    end
    local sections: { ServerTable.Section } = {}
    if state.view == "favorites" then
        table.insert(sections, { name = "Favorites", entries = favorites })
    elseif state.view == "played" then
        table.insert(sections, { name = "Played on", entries = played })
    else
        for _, section in {
            { name = "Favorites", entries = favorites },
            { name = "Played on", entries = playedOnly },
            { name = "All servers", entries = others },
        } do
            if #section.entries > 0 then
                table.insert(sections, section)
            end
        end
    end
    return sections, #matched
end

-- ============================================================
-- 2. The top row: search, sort, and an address to join
-- ============================================================

type Tools = {
    search: UITextField,
    sort: UIButton,
    address: UITextField,
    hiddenAddress: UITextField,
    join: UIButton,
    typedAddress: () -> string,
    setAddress: (text: string) -> (),
}

local function buildTools(middle: UIPanel): Tools
    local row = UI.panel({ parent = middle, layout = "row", box = "panel", gap = 0, height = Layout.TOOL_ROW })
    local search = UI.textField({
        parent = row,
        placeholder = "search servers, maps, tags",
        width = math.floor(Layout.MIDDLE_WIDTH * 0.34),
        height = Layout.TOOL_ROW,
    })
    local sort = UI.button({
        parent = row,
        text = `Sort: {SORT_NAMES[1]}`,
        style = "quiet",
        height = Layout.TOOL_ROW,
        width = UI.measure("Sort: Players", { textSize = UI.getTheme().sizes.bodyText }) + 2 * Layout.TEXT_EDGE,
    })
    UI.panel({ parent = row, box = "none", grow = true, height = 1 })
    local addressWidth = math.floor(Layout.MIDDLE_WIDTH * 0.3)
    local function addressField(isSecret: boolean): UITextField
        return UI.textField({
            parent = row,
            placeholder = ADDRESS_HELP,
            secret = isSecret,
            visible = not isSecret,
            width = addressWidth,
            height = Layout.TOOL_ROW,
        })
    end
    local address = addressField(false)
    local hiddenAddress = addressField(true)
    local join = UI.button({ parent = row, text = "Join", align = "center", width = JOIN_WIDTH, height = Layout.TOOL_ROW })
    -- Each address box copies what's typed into the other, and
    -- streamer mode picks which one shows. It can be turned on while
    -- the menu is open, so the menu looks every frame; setting a
    -- widget to what it already is costs little.
    local typed = ""
    address.changed:connect(function(text)
        typed = text
        hiddenAddress.text = text
    end)
    hiddenAddress.changed:connect(function(text)
        typed = text
        address.text = text
    end)
    -- Right from Sort goes on to the address box that shows, and Left
    -- from either box comes back to Sort, not down into the list.
    address:setFocusNext("left", sort)
    hiddenAddress:setFocusNext("left", sort)
    local linkedHidden: boolean? = nil
    Events.Update:connect(function()
        local isHidden = Accessibility.current().streamerMode
        hiddenAddress.visible = isHidden
        address.visible = not isHidden
        if linkedHidden ~= isHidden then
            linkedHidden = isHidden
            sort:setFocusNext("right", if isHidden then hiddenAddress else address)
        end
    end)
    Layout.onRefresh(function()
        search.width = math.floor(Layout.MIDDLE_WIDTH * 0.34)
        address.width = math.floor(Layout.MIDDLE_WIDTH * 0.3)
        hiddenAddress.width = address.width
    end)
    return {
        search = search,
        sort = sort,
        address = address,
        hiddenAddress = hiddenAddress,
        join = join,
        typedAddress = function()
            return typed
        end,
        setAddress = function(text: string)
            typed = text
            address.text = text
            hiddenAddress.text = text
        end,
    }
end

-- ============================================================
-- 3. The page
-- ============================================================

local function joinEntry(entry: ServerTable.Entry, password: string)
    local server = entry.server
    local recent = entry.recent
    if server then
        Session.join({
            address = server.address,
            port = server.port,
            name = PlayerName.current(),
            password = if password ~= "" then password else nil,
        })
    elseif recent then
        Session.join({ address = recent.address, name = PlayerName.current() })
    end
end

local function toggleFavorite(server: ListedServer)
    if server.isFavorite then
        Session.removeFavorite(server)
    else
        Session.addFavorite(server)
    end
end

-- `joining` is told just before this page joins a server.
local function build(body: UIPanel, library: Library.Library, joining: () -> ()): ServersPage
    local state: State = {
        list = Session.serverList(),
        view = "all",
        mode = nil,
        sort = 1,
        hideFull = false,
        hideEmpty = false,
        hideLocked = false,
        picked = nil,
        search = "",
    }
    local left = SideList.build(body)
    local lists = SideList.group(left, "Lists")
    local modes = SideList.group(left, "Game modes")
    local hide = SideList.group(left, "Hide")
    local middle = UI.panel({ parent = body, gap = Layout.LINE, width = Layout.MIDDLE_WIDTH })
    local tools = buildTools(middle)
    ServerTable.buildHeadings(middle)
    local listArea = UI.panel({ parent = middle, gap = 0, height = Layout.LIST_HEIGHT - Layout.ROW - Layout.LINE })
    local scroll = UI.scroll({
        parent = listArea,
        width = Layout.MIDDLE_WIDTH,
        height = Layout.LIST_HEIGHT - Layout.ROW - Layout.LINE,
        gap = 0,
    })
    -- Right from the side list goes into the list (its first server,
    -- or Try again), not up to the search box.
    for _, group in { lists, modes, hide } do
        group.leadRightTo(listArea)
    end
    local panel = ServerPanel.build(body, library)
    local show: () -> ()
    local message: ListMessage.ListMessage

    local function joinPicked()
        local entry = state.picked
        if not entry then
            return
        end
        local server = entry.server
        if server and server.hasPassword and panel.password() == "" then
            panel.focusPassword()
            return
        end
        joining()
        joinEntry(entry, panel.password())
    end

    local rows = ServerTable.build(scroll, {
        pick = function(entry)
            local picked = state.picked
            if picked and picked.key == entry.key then
                joinPicked()
                return
            end
            state.picked = entry
            panel.show(entry)
            show()
        end,
        point = function() end,
        favorite = function(entry)
            local server = entry.server
            if server and (server.isListed or server.isFavorite) then
                toggleFavorite(server)
            end
        end,
    })
    message = ListMessage.build(listArea, {
        retry = Session.refreshServerList,
        clear = function()
            tools.search.text = ""
            state.search = ""
            state.mode = nil
            state.hideFull, state.hideEmpty, state.hideLocked = false, false, false
            show()
        end,
    })

    local function showLeft(counts: { favorites: number, played: number, all: number })
        local values = { counts.favorites, counts.played, counts.all }
        for index, view in VIEWS do
            lists.show(index, {
                text = VIEW_NAMES[index],
                value = tostring(values[index]),
                isPicked = state.view == view,
                press = function()
                    state.view = if state.view == view and view ~= "all" then "all" else view
                    show()
                end,
            })
        end
        local names = ServerChoice.modeNames(state.list.servers)
        for index, name in names do
            local count = 0
            for _, server in state.list.servers do
                if server.gameMode == name then
                    count += 1
                end
            end
            modes.show(index, {
                text = name,
                value = tostring(count),
                isPicked = state.mode == name,
                press = function()
                    state.mode = if state.mode == name then nil else name
                    show()
                end,
            })
        end
        modes.hideFrom(#names + 1)
        modes.setVisible(#names > 0)
        local switches = {
            { "Full", state.hideFull, function() state.hideFull = not state.hideFull end },
            { "Empty", state.hideEmpty, function() state.hideEmpty = not state.hideEmpty end },
            { "Locked", state.hideLocked, function() state.hideLocked = not state.hideLocked end },
        }
        for index, switch in switches do
            local flip = switch[3] :: () -> ()
            hide.show(index, {
                text = switch[1] :: string,
                value = if switch[2] then "on" else "off",
                isPicked = switch[2] :: boolean,
                press = function()
                    flip()
                    show()
                end,
            })
        end
    end

    show = function()
        local search = state.search
        local sections, matched = sectionsFor(state, search)
        local favorites, all = 0, #state.list.servers
        for _, server in state.list.servers do
            if server.isFavorite then
                favorites += 1
            end
        end
        showLeft({ favorites = favorites, played = #Session.recentServers(), all = all })
        local picked = state.picked
        rows.show(sections, if picked then picked.key else nil, state.list.isAsking)
        -- Left from JOIN goes back to the server it joins.
        panel.join:setFocusNext("left", if picked then rows.cardOf(picked.key) else nil)
        local said = BrowseText.messageFor(state.list, matched + #playedOn(state, search), state.view == "favorites")
        message.show(said)
        scroll.visible = said == nil
    end

    local function onListChanged()
        state.list = Session.serverList()
        -- With nothing picked yet, the first server is, so JOIN (or
        -- Start) joins the busiest one with room straight away.
        if not state.picked then
            local best = ServerChoice.bestToJoin(state.list.servers)
            if best then
                state.picked = entryOf(best)
                panel.show(state.picked)
            end
        end
        local picked = state.picked
        if picked and picked.server then
            for _, server in state.list.servers do
                if keyOf(server) == picked.key then
                    state.picked = entryOf(server)
                    panel.show(state.picked)
                end
            end
        end
        show()
    end

    local function joinAddress()
        local address = tools.typedAddress()
        if address ~= "" then
            Storage.set(LAST_ADDRESS, address)
            joining()
            Session.join({ address = address, name = PlayerName.current() })
        end
    end

    tools.search.changed:connect(function(text)
        state.search = text
        show()
    end)
    tools.sort.pressed:connect(function()
        state.sort = state.sort % #SORTS + 1
        tools.sort.text = `Sort: {SORT_NAMES[state.sort]}`
        show()
    end)
    tools.join.pressed:connect(joinAddress)
    tools.address.submitted:connect(joinAddress)
    tools.hiddenAddress.submitted:connect(joinAddress)
    panel.join.pressed:connect(joinPicked)
    Events.ServerListChanged:connect(onListChanged)
    local lastAddress = Storage.get(LAST_ADDRESS)
    if type(lastAddress) == "string" then
        tools.setAddress(lastAddress)
    end
    Layout.onRefresh(function()
        middle.width = Layout.MIDDLE_WIDTH
        listArea.height = Layout.LIST_HEIGHT - Layout.ROW - Layout.LINE
        scroll.width = Layout.MIDDLE_WIDTH
        scroll.height = Layout.LIST_HEIGHT - Layout.ROW - Layout.LINE
    end)
    onListChanged()

    return {
        open = function()
            Session.refreshServerList()
            local picked = state.picked
            if picked and rows.focusKey(picked.key) then
                return
            end
            local first = rows.first()
            if first then
                first:focus()
            elseif Input.lastDevice() == "controller" then
                -- A controller can't type in the search, so it starts
                -- on the lists.
                left:focus()
            else
                tools.search:focus()
            end
        end,
        join = joinPicked,
        -- Escape clears a search first, then goes back to Play.
        back = function()
            if state.search ~= "" then
                tools.search.text = ""
                state.search = ""
                show()
                return true
            end
            return false
        end,
        focusSearch = function()
            tools.search:focus()
        end,
        favoritePointed = function()
            local entry = rows.pointed()
            local server = if entry then entry.server else nil
            if server and (server.isListed or server.isFavorite) then
                toggleFavorite(server)
            end
        end,
    }
end

return table.freeze({ build = build })
