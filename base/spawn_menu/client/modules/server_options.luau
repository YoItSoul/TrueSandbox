--!strict

-- ============================================================
-- The spawn menu: the Server tab
-- ============================================================
-- A tab of its own, for whoever may change the server's settings (the
-- host, or with Base's admin mod, its map power): one switch per
-- freedom, like "Noclip" and "God". On lets everyone use it, off lets nobody.
-- server.toml can also say staff or a role, which shows after the
-- name; a game mode that locks one for a round greys it out, and
-- resting the pointer on it says why.
--
-- The tab only shows once the server says you may
-- (server/server_tab.luau, which tells `onMay`), and the server
-- checks again with each switch.
--
-- The host's switches are kept on their computer (Storage), and set
-- again the first time the tab hears from the next game they host,
-- so noclip stays off if they turned it off. A switch a game mode
-- locks is left as the mode has it. Staff on someone else's server
-- don't carry theirs over: that server's own settings decide.
-- ============================================================

local Inset = require("./inset")
local Layout = require("./layout")
local Shared = require("../../shared/server_tab")

local STORAGE_KEY = "hostFreedoms"
local SWITCH_WIDTH = 360

-- What the host chose, by freedom name: "everyone" or "nobody".
local function remembered(): { [string]: string }
    local kept: { [string]: string } = {}
    for name, who in Storage.get(STORAGE_KEY, {} :: { [string]: any }) do
        if type(name) == "string" and (who == "everyone" or who == "nobody") then
            kept[name] = who
        end
    end
    return kept
end

local function remember(name: string, who: string)
    local kept = remembered()
    kept[name] = who
    Storage.set(STORAGE_KEY, kept :: any)
end

export type ServerOptions = {
    -- Asks the server again, as the menu opens.
    ask: () -> (),
    -- Shows or hides the page, as the Server tab is picked or left.
    setShown: (isShown: boolean) -> (),
}

local function capitalized(name: string): string
    local words = string.gsub(name, "_", " ")
    return string.upper(string.sub(words, 1, 1)) .. string.sub(words, 2)
end

local function lineFor(name: string, who: string): string
    if who == "everyone" or who == "nobody" then
        return capitalized(name)
    end
    return `{capitalized(name)} ({who})`
end


local function build(page: UIPanel, onMay: (may: boolean) -> ()): ServerOptions
    local holder = UI.panel({ parent = page, gap = Layout.SMALL_GAP, visible = false })
    UI.label({ parent = Inset.column(holder, 0), text = "FREEDOMS", role = "heading" })
    local card = UI.panel({
        parent = holder,
        box = "card",
        gap = Layout.SMALL_GAP,
        width = Layout.PAGE_ROW_WIDTH,
    })
    local shownNames = ""
    local switches: { UICheckbox } = {}
    local isHost = false
    -- The choices from the host's last game are set once a game.
    local hasRestored = false

    local function restore(state: Shared.ServerState)
        hasRestored = true
        for name, who in remembered() do
            local index = table.find(state.names, name)
            local isFree = index ~= nil and (state.locked[index] or "") == ""
            if isFree and state.who[index :: number] ~= who then
                Net.send(Shared.SetFreedom, { name = name, who = who })
            end
        end
    end

    local function makeSwitches(names: { string })
        card:destroyChildren()
        switches = {}
        for _, name in names do
            -- Each switch sits in a row of its own, so its focus ring
            -- isn't as wide as the page. They're all one width, so the
            -- D-pad goes down them in order.
            local row = UI.panel({ parent = card, layout = "row", gap = 0 })
            local switch = UI.checkbox({ parent = row, text = capitalized(name), width = SWITCH_WIDTH })
            switch.changed:connect(function(on: boolean)
                local who = if on then "everyone" else "nobody"
                if isHost then
                    remember(name, who)
                end
                Net.send(Shared.SetFreedom, { name = name, who = who })
            end)
            table.insert(switches, switch)
        end
    end

    Net.listen(Shared.ServerState, function(state: Shared.ServerState)
        isHost = state.isHost
        if state.may and state.isHost and not hasRestored then
            restore(state)
        end
        local names = table.concat(state.names, "|")
        if names ~= shownNames then
            shownNames = names
            makeSwitches(state.names)
        end
        for index, switch in switches do
            local locked = state.locked[index] or ""
            switch.text = lineFor(state.names[index], state.who[index] or "")
            switch.checked = state.who[index] == "everyone"
            switch.enabled = locked == ""
            switch.tooltip = if locked ~= "" then locked else nil
        end
        onMay(state.may)
    end)

    -- Only once you're in a game: the menu can open before that,
    -- with no server to ask.
    local function ask()
        if LocalPlayer:isValid() then
            Net.send(Shared.AskServer, {})
        end
    end

    -- The host's kept choices go back once they're in the game, without
    -- waiting for them to open the menu.
    Events.LocalPlayerSpawned:connect(function()
        if not hasRestored then
            ask()
        end
    end)

    local function setShown(isShown: boolean)
        holder.visible = isShown
    end

    return { ask = ask, setShown = setShown }
end

return table.freeze({ build = build })
