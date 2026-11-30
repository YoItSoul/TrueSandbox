--!strict

-- ============================================================
-- The scoreboard: buttons other mods add
-- ============================================================
-- A page that belongs to everyone, like the admin mod's admin log,
-- gets a button by the search box:
--
--   Messages.post("scoreboard:add_button", { id = "admin_log", label = "Admin log" })
--
-- Pressing it closes the scoreboard and posts
-- "scoreboard:button" { id }, so the mod opens its page.
-- "scoreboard:remove_button" { id } takes it away again.
--
-- And a line for everyone when Base's admin mod isn't part of this
-- game (server.toml's admin = false, or a game mode with an admin
-- system of its own), so players know who runs things here.
-- ============================================================

local MOST_BUTTONS = 4
local LONGEST_LABEL = 24
local NO_ADMIN = "This server doesn't use True's admin system: it runs its own, or none."

local function build(row: UIPanel, close: () -> ())
    local shown: { [string]: UIButton } = {}
    local count = 0
    Messages.listen("scoreboard:add_button", function(data: any)
        if type(data) ~= "table" or type(data.id) ~= "string" or type(data.label) ~= "string" then
            return
        end
        local label = string.sub(data.label, 1, LONGEST_LABEL)
        local known = shown[data.id]
        if known then
            known.text = label
            return
        elseif count >= MOST_BUTTONS then
            return
        end
        local id = data.id
        local button = UI.button({ parent = row, text = label, style = "quiet" })
        button.pressed:connect(function()
            close()
            Messages.post("scoreboard:button", { id = id })
        end)
        shown[id] = button
        count += 1
    end)
    Messages.listen("scoreboard:remove_button", function(data: any)
        local button = if type(data) == "table" and type(data.id) == "string" then shown[data.id] else nil
        if button then
            button:destroy()
            shown[data.id] = nil
            count -= 1
        end
    end)
end

-- The line about who runs things here, or "" while Base's admin
-- mod does.
local function adminLine(): string
    return if Mod.isLoaded("admin") then "" else NO_ADMIN
end

return table.freeze({ build = build, adminLine = adminLine })
