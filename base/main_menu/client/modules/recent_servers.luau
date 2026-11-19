--!strict

-- ============================================================
-- The main menu: servers you joined lately
-- ============================================================
-- Under Join, a row for each of the last few servers this game
-- joined, newest first: the server's name, and the address you
-- typed for it. Pressing a row puts that address in the Address
-- box, so all that's left is Join (and the password, if the
-- server has one: passwords are never kept).
--
-- The game keeps the list, not this mod. Session.recentServers()
-- only works in menu mods, so no server's mods can find out
-- where else you play. With streamer mode on, the rows show
-- names only, never addresses.
-- ============================================================

local Layout = require("./layout")

local sizes = UI.getTheme().sizes
local ROW_INSIDE = Layout.JOIN_WIDTH - 2 * Layout.COLUMN_GAP
local ADDRESS_WIDTH = 280
local TITLE_WIDTH = ROW_INSIDE - ADDRESS_WIDTH - Layout.GAP

export type RecentServers = {
    showAddresses: (isShown: boolean) -> (),
}

local function addRow(parent: UIParent, server: RecentServer): (UICard, UILabel)
    local row = UI.card({
        parent = parent,
        look = "quiet",
        layout = "row",
        gap = Layout.GAP,
        width = Layout.JOIN_WIDTH,
        height = Layout.ROW_HEIGHT,
        tooltip = server.title,
    })
    UI.label({
        parent = row,
        text = UI.fit(server.title, TITLE_WIDTH, { size = sizes.bodyText }),
        width = TITLE_WIDTH,
        verticalAlign = "center",
    })
    local address = UI.label({
        parent = row,
        text = UI.fit(server.address, ADDRESS_WIDTH, { size = sizes.smallText }),
        role = "small",
        align = "end",
        verticalAlign = "center",
        width = ADDRESS_WIDTH,
    })
    return row, address
end

-- Gives back nil when this game hasn't joined a server yet, so a
-- new player's Join page stays as simple as it can be.
local function build(parent: UIParent, pick: (address: string) -> ()): RecentServers?
    local servers = Session.recentServers()
    if #servers == 0 then
        return nil
    end
    local section = UI.panel({ parent = parent, gap = Layout.SMALL_GAP })
    UI.label({ parent = section, text = "Recent servers", role = "caption" })
    local list = UI.panel({ parent = section, gap = Layout.TINY_GAP })
    local addresses: { UILabel } = {}
    for _, server in servers do
        local row, address = addRow(list, server)
        row.pressed:connect(function()
            pick(server.address)
        end)
        table.insert(addresses, address)
    end

    local function showAddresses(isShown: boolean)
        for _, address in addresses do
            address.visible = isShown
        end
    end
    return { showAddresses = showAddresses }
end

return table.freeze({ build = build })
