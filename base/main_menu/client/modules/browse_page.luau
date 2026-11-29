--!strict

-- ============================================================
-- The main menu: the Find a server page
-- ============================================================
-- Every server on the public list, ready to join with one press.
--
--   Search, a game mode, a tag, Refresh, and Quick join on top,
--   then sorting and three filters, then the Every server and
--   Favorites tabs with a line saying how many servers there are
--   (browse_controls.luau)
--   The list (server_rows.luau), or why it's empty
--   The pointed-at server's details, or its password box
--
-- The game finds the list, not this mod: Session.serverList()
-- gives what it found, Events.ServerListChanged says when that
-- changes, and Session.refreshServerList() asks again. All three
-- only work in menu mods. The game asks each server itself for
-- its players and ping, so this page only decides what to show.
--
-- Rows keep their order while pings arrive, so nothing jumps
-- under the pointer. They're put in order again when a new list
-- arrives, when the game has finished asking, and when you change
-- the search, the sort, or a filter.
--
-- Joining goes through Session.join, the same as typing an
-- address, so mods download as usual.
--
-- Favorites are the game's to keep, like recent servers: a
-- right-click or Y on a row asks Session.addFavorite or
-- removeFavorite, and the list comes back with the star. Your
-- favorites come first, and the game asks the ones that aren't
-- listed right now directly, so they're here even then.
-- ============================================================

local BrowseControls = require("./browse_controls")
local BrowseText = require("./browse_text")
local Layout = require("./layout")
local ListMessage = require("./list_message")
local PasswordCard = require("./password_card")
local ServerChoice = require("./server_choice")
local ServerDetails = require("./server_details")
local ServerRows = require("./server_rows")

local DEFAULT_NAME = "Player"
local MOST_ROWS = 100

export type BrowsePage = {
    page: UIPanel,
    open: () -> (),
    back: () -> boolean,
}

type View = {
    controls: BrowseControls.Controls,
    scroll: UIScroll,
    rows: ServerRows.Rows,
    message: ListMessage.ListMessage,
    details: ServerDetails.Details,
    password: PasswordCard.PasswordCard,
    status: UILabel,
}

type State = {
    list: ServerList,
    signature: string,
    matched: { ListedServer },
}

type Join = (server: ListedServer, password: string?) -> ()

-- ============================================================
-- 1. Showing the list
-- ============================================================

local function shownOf(view: View, state: State): BrowseText.Shown
    return {
        matched = #state.matched,
        mostRows = MOST_ROWS,
        isShowingFavorites = BrowseControls.isShowingFavorites(view.controls),
    }
end

local function showInOrder(view: View, state: State)
    local list, controls = state.list, view.controls
    state.matched = ServerChoice.matching(list.servers, BrowseControls.filtersOf(controls))
    local ordered = ServerChoice.sorted(state.matched, BrowseControls.orderOf(controls))
    view.rows.show({ table.unpack(ordered, 1, math.min(#ordered, MOST_ROWS)) }, list.isAsking)
    local isShowingFavorites = BrowseControls.isShowingFavorites(controls)
    local message = BrowseText.messageFor(list, #state.matched, isShowingFavorites)
    view.message.show(message)
    view.scroll.visible = message == nil
    if not view.password.isOpen() then
        view.details.setVisible(message == nil)
    end
    controls.quickJoin.enabled = ServerChoice.bestToJoin(state.matched) ~= nil
    -- With no list, there's nothing to join quickly: the message says why.
    controls.quickJoin.visible = list.state ~= "unreachable" or controls.quickJoin.enabled
    controls.refresh.enabled = list.state ~= "finding"
    view.status.text = BrowseText.statusFor(list, shownOf(view, state))
end

local function repaintPings(view: View, state: State)
    local byKey: { [string]: ListedServer } = {}
    for _, server in state.list.servers do
        byKey[ServerRows.keyOf(server)] = server
    end
    view.rows.repaint(byKey, state.list.isAsking)
    view.status.text = BrowseText.statusFor(state.list, shownOf(view, state))
end

local function onListChanged(view: View, state: State)
    state.list = Session.serverList()
    local signature = BrowseText.signatureOf(state.list)
    if signature == state.signature then
        repaintPings(view, state)
        return
    end
    state.signature = signature
    BrowseControls.fillFilters(view.controls, state.list.servers)
    showInOrder(view, state)
end

-- ============================================================
-- 2. Joining
-- ============================================================
-- A server with a lock asks for its password first; the rest
-- join at once.

local function joinWith(playerName: () -> string): Join
    return function(server, password)
        local name = playerName()
        Session.join({
            address = server.address,
            port = server.port,
            name = if name ~= "" then name else DEFAULT_NAME,
            password = password,
        })
    end
end

local function toggleFavorite(server: ListedServer)
    if server.isFavorite then
        Session.removeFavorite(server)
    else
        Session.addFavorite(server)
    end
end

local function pick(view: View, server: ListedServer, join: Join)
    if server.hasPassword then
        view.details.setVisible(false)
        view.password.open(server)
    else
        join(server)
    end
end

-- ============================================================
-- 3. Following the player and the game
-- ============================================================

local function follow(view: View, state: State, join: Join)
    local controls = view.controls
    BrowseControls.onChanged(controls, function()
        showInOrder(view, state)
    end)
    controls.refresh.pressed:connect(Session.refreshServerList)
    controls.quickJoin.pressed:connect(function()
        local best = ServerChoice.bestToJoin(state.matched)
        if best then
            pick(view, best, join)
        end
    end)
    view.password.onClosed(function()
        view.details.setVisible(true)
        local first = view.rows.first()
        if first then
            first:focus()
        end
    end)
    Events.ServerListChanged:connect(function()
        onListChanged(view, state)
    end)
    Events.InputDeviceChanged:connect(function()
        view.controls.view.tooltip = BrowseControls.viewHelp()
        local message = BrowseText.messageFor(state.list, #state.matched, BrowseControls.isShowingFavorites(view.controls))
        if message then
            view.message.show(message)
        end
    end)
    Events.SettingsClosed:connect(function()
        view.details.show(nil)
    end)
end

-- ============================================================
-- 4. The page
-- ============================================================

local function build(parent: UIParent, playerName: () -> string): BrowsePage
    local page = UI.panel({ parent = parent, gap = Layout.GAP, visible = false })
    local state: State = { list = Session.serverList(), signature = "", matched = {} }
    local join = joinWith(playerName)
    local controls = BrowseControls.build(page)
    local listArea = UI.panel({ parent = page, height = Layout.SERVER_LIST_HEIGHT })
    local scroll = UI.scroll({
        parent = listArea,
        width = Layout.PAGE_WIDTH,
        height = Layout.SERVER_LIST_HEIGHT,
        gap = Layout.TINY_GAP,
    })
    local details = ServerDetails.build(page)
    local view: View
    view = {
        controls = controls,
        scroll = scroll,
        rows = ServerRows.build(scroll, {
            join = function(server)
                pick(view, server, join)
            end,
            point = details.show,
            favorite = toggleFavorite,
        }),
        message = ListMessage.build(listArea, {
            retry = Session.refreshServerList,
            clear = function()
                BrowseControls.clear(controls)
                showInOrder(view, state)
            end,
        }),
        details = details,
        password = PasswordCard.build(page, join),
        status = UI.label({
            parent = controls.viewRow,
            text = "",
            role = "small",
            verticalAlign = "center",
            width = Layout.STATUS_WIDTH,
        }),
    }
    follow(view, state, join)
    onListChanged(view, state)

    return {
        page = page,
        open = function()
            Session.refreshServerList()
            controls.quickJoin:focus()
        end,
        -- B or Escape closes the password box first, then the page.
        back = function()
            if view.password.isOpen() then
                view.password.close()
                return true
            end
            return false
        end,
    }
end

return table.freeze({ build = build })
