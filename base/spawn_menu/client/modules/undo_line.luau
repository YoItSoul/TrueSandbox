--!strict

-- ============================================================
-- The spawn menu: undo
-- ============================================================
-- Z asks the server to undo. The game tells your own game what's
-- on your undo list (Undo.entriesOf), so the menu can say what Z
-- will take away before you press it, and nothing while there's
-- nothing to undo. The client only ever says
-- "undo": it can never pick what goes, so it can never remove
-- someone else's things.
--
-- In Sandbox it starts with how many things you have out and how
-- many you may: "12 of 150 props." The count is a value Sandbox's
-- server keeps for your game alone ("sandbox:propsOut"), and the
-- most is your limit, "sandbox:props" (LocalPlayer:limit). It says
-- nothing in a game mode without that limit, or with no real one.
-- ============================================================

local Layout = require("./layout")
local Shared = require("../../shared/undo")

local SHOWN_NEXT = 3
local OUT_KEY = "sandbox:propsOut"
local PROPS_LIMIT = "sandbox:props"
-- A limit this high is a host saying "no limit".
local NO_LIMIT = 1e9

-- "12 of 150 props. ", or "" when there's nothing to say.
local function propsLine(): string
    local count = LocalPlayer:getValue(OUT_KEY)
    if type(count) ~= "number" then
        return ""
    end
    local found, most = pcall(function()
        return LocalPlayer:limit(PROPS_LIMIT)
    end)
    return if found and most < NO_LIMIT then `{count} of {most} props. ` else ""
end

-- The line starts a little in from the window's edge, like the
-- boxes above it: a sliver of a spacer, and the row's own gap.
local SPACER = 1

local function build(parent: UIParent, isOpen: () -> boolean)
    UI.panel({ parent = parent, width = SPACER, height = 1, box = "none" })
    local label = UI.label({
        parent = parent,
        text = "",
        width = Layout.UNDO_WIDTH - SPACER - Layout.BOTTOM_GAP,
        height = Layout.STATUS_HEIGHT,
        verticalAlign = "center",
    })
    Layout.onRefresh(function()
        label.height = Layout.STATUS_HEIGHT
        label.width = Layout.UNDO_WIDTH - SPACER - Layout.BOTTOM_GAP
    end)

    local undo = Input.action("undo", {
        keys = { "Z" },
        title = "Undo what you made",
        category = "Building",
    })
    undo.pressed:connect(function()
        Net.send(Shared.Undo, {})
    end)

    local function update()
        if not isOpen() or not LocalPlayer:isValid() then
            return
        end
        local names = {}
        for _, entry in Undo.entriesOf(LocalPlayer) do
            if #names == SHOWN_NEXT then
                break
            end
            table.insert(names, entry.text)
        end
        local list = table.concat(names, ", then ")
        local undoText = if #names == 0 then ""
            elseif undo.keyText then `{undo.keyText} undoes {list}.`
            else `Undo takes back {list}.`
        label.text = propsLine() .. undoText
    end

    Events.Update:connect(update)
end

return table.freeze({ build = build })
