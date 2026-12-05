--!strict

-- ============================================================
-- The spawn menu: what you've done
-- ============================================================
-- A section in the side list with your newest steps, newest first,
-- each with how long ago it was:
--
--   What you've done
--   Weld                    now
--   Small crate           2 min
--
-- Click a step to undo it and everything you did after it. The
-- menu sends only the step's id; the server checks it's one of your
-- own newest steps and undoes them one by one, newest first, as Z
-- would (server/undo.luau). With nothing on your list it says so.
-- Your game is told your newest 10 steps (Undo.entriesOf).
-- ============================================================

local Layout = require("./layout")
local ListRow = require("./list_row")
local Shared = require("../../shared/undo")

local SHOWN = 10
local REFRESH_SECONDS = 0.5
local EMPTY = "Nothing to undo yet. What you spawn and make shows up here."
local ROW_TIP = "Undo this, and everything you did after it"

-- "now", "4 min", "2 h", "3 d".
local function ago(seconds: number): string
    if seconds < 60 then
        return "now"
    elseif seconds < 3600 then
        return `{math.floor(seconds / 60)} min`
    elseif seconds < 86400 then
        return `{math.floor(seconds / 3600)} h`
    end
    return `{math.floor(seconds / 86400)} d`
end

local function build(column: UIParent, isOpen: () -> boolean)
    local section = UI.section({
        parent = column,
        title = "What you've done",
        expanded = true,
        gap = Layout.TINY_GAP,
    })
    local empty = UI.label({ parent = section, text = EMPTY, role = "small", width = Layout.SIDE_ROW_WIDTH })
    local rows: { ListRow.Row } = {}
    local ids: { number } = {}
    for index = 1, SHOWN do
        local row = ListRow.build({
            parent = section,
            text = "",
            note = "",
            width = Layout.SIDE_ROW_WIDTH,
            isPicked = false,
            tooltip = ROW_TIP,
        })
        row.card.visible = false
        row.card.pressed:connect(function()
            local id = ids[index]
            if id then
                Net.send(Shared.UndoTo, { id = id })
            end
        end)
        table.insert(rows, row)
    end
    Layout.onRefresh(function()
        empty.width = Layout.SIDE_ROW_WIDTH
        for _, row in rows do
            row.card.width = Layout.SIDE_ROW_WIDTH
        end
    end)

    local function show()
        if not isOpen() or not LocalPlayer:isValid() then
            return
        end
        local entries = Undo.entriesOf(LocalPlayer)
        local now = Timers.now()
        for index, row in rows do
            local entry = entries[index]
            row.card.visible = entry ~= nil
            ids[index] = if entry then entry.id else nil
            if entry then
                ListRow.change(row, entry.text, ago(now - entry.addedAt), false)
            end
        end
        empty.visible = #entries == 0
    end

    show()
    Timers.every(REFRESH_SECONDS, show)
end

return table.freeze({ build = build })
