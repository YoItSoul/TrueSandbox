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
-- ============================================================

local Layout = require("./layout")
local Shared = require("../../shared/undo")

local SHOWN_NEXT = 3

local function build(parent: UIParent, isOpen: () -> boolean)
    local label = UI.label({
        parent = parent,
        text = "",
        width = Layout.UNDO_WIDTH,
        height = Layout.STATUS_HEIGHT,
        verticalAlign = "center",
    })
    Layout.onRefresh(function()
        label.height = Layout.STATUS_HEIGHT
    end)

    local undo = Input.action("undo", {
        keys = { "Z" },
        label = "Undo what you made",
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
        label.text = if #names == 0 then ""
            elseif undo.keyText then `{undo.keyText} undoes {list}.`
            else `Undo takes back {list}.`
    end

    Events.Update:connect(update)
end

return table.freeze({ build = build })
