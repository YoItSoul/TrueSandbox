--!strict

-- ============================================================
-- The spawn menu: the Server tab
-- ============================================================
-- For whoever may change the server's settings (the host, or with
-- Base's admin mod, its map power): one switch per freedom, like
-- "Noclip" and "God". On lets everyone use it, off lets nobody.
-- server.toml can also say staff or a role, which shows after the
-- name; a game mode that locks one for a round greys it out, and
-- resting the pointer on it says why.
--
-- The tab only shows once the server says you may
-- (server/server_tab.luau), and the server checks again with each
-- switch.
-- ============================================================

local Layout = require("./layout")
local Shared = require("../../shared/server_tab")

export type ServerTab = {
    -- Whether the tab shows, from the server's last answer.
    isShown: () -> boolean,
    -- Asks the server again, as the menu opens.
    ask: () -> (),
}

local TITLE = "Server"

local function capitalized(name: string): string
    return string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2)
end

local function lineFor(name: string, who: string): string
    if who == "everyone" or who == "nobody" then
        return capitalized(name)
    end
    return `{capitalized(name)} ({who})`
end

-- changed runs when the server's answer shows or hides the tab.
local function build(panel: UIPanel, changed: () -> ()): ServerTab
    -- In a row, so the card keeps its own width.
    local row = UI.panel({ parent = panel, layout = "row" })
    local card = UI.panel({
        parent = row,
        box = "card",
        gap = Layout.SMALL_GAP,
        width = Layout.TOOLS_ROW_WIDTH,
    })
    local may = false
    local shownNames = ""
    -- Moving a switch from here doesn't fire changed, so the
    -- server's answer never asks the server again.
    local switches: { UICheckbox } = {}

    local function makeSwitches(names: { string })
        card:destroyChildren()
        switches = {}
        for _, name in names do
            local switch = UI.checkbox({ parent = card, text = capitalized(name) })
            switch.changed:connect(function(on: boolean)
                Net.send(Shared.SetFreedom, { name = name, who = if on then "everyone" else "nobody" })
            end)
            table.insert(switches, switch)
        end
    end

    Net.listen(Shared.ServerState, function(state: Shared.ServerState)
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
        if state.may ~= may then
            may = state.may
            changed()
        end
    end)

    -- Only once you're in a game: the menu can open before that,
    -- with no server to ask.
    local function ask()
        if LocalPlayer:isValid() then
            Net.send(Shared.AskServer, {})
        end
    end

    return {
        isShown = function()
            return may
        end,
        ask = ask,
    }
end

return table.freeze({ build = build, TITLE = TITLE })
