--!strict

-- ============================================================
-- The main menu: your name
-- ============================================================
-- "Playing as", at the bottom of the right column on each page:
-- what other players see when you join or host, and the title of a
-- game you host ("Alex's game"). It starts with the name the game
-- remembers (Session.playerName): until you type one, a friendly
-- random one like "Swift Otter 42". Each page has its own box, and
-- typing in one changes them all.
-- ============================================================

local Layout = require("./layout")

local DEFAULT_NAME = "Player"
local NAME_HELP = "What other players see, and the title of a game you host."

local fields: { UITextField } = {}
local name = Session.playerName() or ""

local function row(parent: UIParent)
    local line = UI.panel({ parent = parent, layout = "row", gap = 0, height = Layout.NAME_HEIGHT })
    UI.panel({ parent = line, box = "none", width = Layout.TEXT_EDGE, height = 1 })
    UI.label({
        parent = line,
        text = "Playing as",
        role = "small",
        verticalAlign = "center",
        width = Layout.LABEL_WIDTH,
        height = Layout.NAME_HEIGHT,
    })
    local field = UI.textField({
        parent = line,
        text = name,
        placeholder = DEFAULT_NAME,
        tooltip = NAME_HELP,
        width = Layout.CONTROL_WIDTH - Layout.TEXT_EDGE,
    })
    field.changed:connect(function(text)
        name = text
        for _, other in fields do
            if other ~= field then
                other.text = text
            end
        end
    end)
    table.insert(fields, field)
end

-- The name to join or host with: the typed one, or "Player".
local function current(): string
    return if name ~= "" then name else DEFAULT_NAME
end

-- The title other people see on the server list: "Alex's game".
local function gameTitle(): string?
    return if name ~= "" then `{name}'s game` else nil
end

return table.freeze({ row = row, current = current, gameTitle = gameTitle })
