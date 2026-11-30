--!strict

-- ============================================================
-- The main menu: the Join a game page
-- ============================================================
-- Type someone's address and press Join. The server tells this
-- game which mods it uses; the game loads its own copies and
-- downloads any it's missing.
--
-- With streamer mode on in the game's settings, the address shows
-- as dots, like a password. There are two boxes in the same place
-- holding the same text, one plain and one with dots, and streamer
-- mode decides which one you see.
--
-- Under Join are the servers you joined lately
-- (recent_servers.luau). Pressing one fills in its address.
-- ============================================================

local Layout = require("./layout")
local RecentServers = require("./recent_servers")

local ADDRESS_HELP = "Like 192.168.1.20"
local DEFAULT_NAME = "Player"
local FIELD_WIDTH = Layout.JOIN_WIDTH - 2 * Layout.GAP - Layout.NAME_WIDTH - Layout.SMALL_GAP

export type JoinPage = {
    page: UIPanel,
    focus: () -> (),
}

local function fieldRow(parent: UIParent, name: string): UIPanel
    local row = UI.panel({ parent = parent, layout = "row", gap = Layout.SMALL_GAP })
    UI.label({ parent = row, text = name, width = Layout.NAME_WIDTH, verticalAlign = "center" })
    return row
end

local function addressField(row: UIPanel, isSecret: boolean): UITextField
    return UI.textField({
        parent = row,
        placeholder = ADDRESS_HELP,
        secret = isSecret,
        visible = not isSecret,
        width = FIELD_WIDTH,
    })
end

-- Each address box copies what's typed into the other.
local function keepSame(typedIn: UITextField, copy: UITextField)
    typedIn.changed:connect(function(text)
        copy.text = text
    end)
end

type Fields = {
    address: UITextField,
    hiddenAddress: UITextField,
    password: UITextField,
}

local function buildFields(column: UIPanel): Fields
    local card = UI.panel({
        parent = column,
        box = "card",
        gap = Layout.SMALL_GAP,
        width = Layout.JOIN_WIDTH,
    })
    UI.label({ parent = card, text = "Server", role = "caption" })
    local addressRow = fieldRow(card, "Address")
    local password = UI.textField({
        parent = fieldRow(card, "Password"),
        placeholder = "If the server has one",
        secret = true,
        width = FIELD_WIDTH,
    })
    return {
        address = addressField(addressRow, false),
        hiddenAddress = addressField(addressRow, true),
        password = password,
    }
end

-- Streamer mode can be turned on while the menu is open, so the
-- menu says every frame which box should show, and whether the
-- recent servers may show their addresses. Setting a widget to
-- what it already is does nothing, so that costs little.
local function followStreamerMode(fields: Fields, recent: RecentServers.RecentServers?)
    local function apply(isHidden: boolean)
        fields.hiddenAddress.visible = isHidden
        fields.address.visible = not isHidden
        if recent then
            recent.showAddresses(not isHidden)
        end
    end
    apply(Accessibility.current().streamerMode)
    Events.Update:connect(function()
        apply(Accessibility.current().streamerMode)
    end)
end

local function build(parent: UIParent, playerName: () -> string): JoinPage
    local page = UI.panel({ parent = parent, layout = "row", visible = false })
    local column = UI.panel({ parent = page, gap = Layout.COLUMN_GAP, width = Layout.JOIN_WIDTH })
    local fields = buildFields(column)
    UI.label({
        parent = column,
        text = "You need the mods the server uses. Any you don't have download as you join.",
        role = "small",
        width = Layout.JOIN_WIDTH,
    })
    local join = UI.button({
        parent = column,
        text = "Join",
        style = "primary",
        align = "center",
        width = Layout.JOIN_WIDTH,
    })

    local function joinGame()
        local address = fields.address.text
        if address ~= "" then
            local name = playerName()
            Session.join({
                address = address,
                name = if name ~= "" then name else DEFAULT_NAME,
                password = fields.password.text,
            })
        end
    end
    join.pressed:connect(joinGame)
    fields.address.submitted:connect(joinGame)
    fields.hiddenAddress.submitted:connect(joinGame)
    keepSame(fields.address, fields.hiddenAddress)
    keepSame(fields.hiddenAddress, fields.address)
    local recent = RecentServers.build(column, function(address)
        fields.address.text = address
        fields.hiddenAddress.text = address
        join:focus()
    end)
    followStreamerMode(fields, recent)

    local function focus()
        local shown = if fields.hiddenAddress.visible then fields.hiddenAddress else fields.address
        shown:focus()
    end
    return { page = page, focus = focus }
end

return table.freeze({ build = build })
