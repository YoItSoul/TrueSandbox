--!strict

-- ============================================================
-- The tool gun: the Share row on a tool's card
-- ============================================================
-- On the cards of the tools that make things worth trading (Pose,
-- Finger, Face, Camera, Timeline), under the presets, laid out as
-- the presets are, so it fits the card's width:
--
--   Share  [ paste a code here     ]
--   [ Copy code      ] [ Put on      ]
--
-- Copy code asks the server for a share code of what the tool has
-- picked, and it shows in the field with the button now saying Copy:
-- a press puts it on your clipboard (the game copies only straight
-- after a press, so no mod can fill your clipboard by itself). Pasting a code and pressing
-- Put on (or Enter) sends it to the server, which checks it and puts
-- it on (server/modules/sharing.luau). What happened shows in a line
-- under the row. Other mods and tests can do the same with the
-- messages "tools:copy_code" { tool = name } and "tools:paste_code"
-- { tool = name, code = text }; each answer is posted as
-- "tools:code_said" { code, said }.
-- ============================================================

local Shared = require("../../shared/tools")

export type Look = { width: number, nameWidth: number }

local SHARING: { [string]: boolean } = { Pose = true, Finger = true, Face = true, Camera = true, Timeline = true }

local sizes = UI.getTheme().sizes
type Row = { field: UITextField, copy: UIButton, said: UILabel, code: string? }

local rows: { [string]: Row } = {}
local asking: string? = nil

local function copyCode(tool: string)
    asking = tool
    Net.send(Shared.ShareCopy, { tool = tool })
end

-- The Copy button: a code the server gave goes on the clipboard, if
-- the field still holds it; otherwise it asks for a new one.
local function copyPressed(tool: string, row: Row)
    if row.code and row.field.text == row.code then
        UI.copy(row.code)
        row.said.text = "Copied. Paste it anywhere to share it."
        row.code = nil
        row.copy.text = "Copy code"
        row.field.text = ""
    else
        copyCode(tool)
    end
end

local function pasteCode(tool: string, code: string)
    local trimmed = string.match(code, "^%s*(.-)%s*$") or ""
    if trimmed == "" then
        return
    end
    asking = tool
    Net.send(Shared.SharePaste, { tool = tool, code = string.sub(trimmed, 1, 16000) })
end

Net.listen(Shared.ShareSaid, function(answer)
    local code: string = answer.code
    local row = if asking then rows[asking] else nil
    if row then
        row.said.text = answer.said
        row.said.visible = answer.said ~= ""
        row.code = if #code > 0 then code else nil
        row.copy.text = if #code > 0 then "Copy" else "Copy code"
        if #code > 0 then
            row.field.text = code
        end
    end
    Messages.post("tools:code_said", { code = answer.code, said = answer.said })
end)

Messages.listen("tools:copy_code", function(data)
    local tool = (data :: any).tool
    if type(tool) == "string" and SHARING[tool] then
        copyCode(tool)
    end
end)

Messages.listen("tools:paste_code", function(data)
    local asked = data :: any
    if type(asked.tool) == "string" and SHARING[asked.tool] and type(asked.code) == "string" then
        pasteCode(asked.tool, asked.code)
    end
end)

-- Gives back the code field, the first thing a controller reaches,
-- and the line of buttons under it, the last; or nil for a tool that
-- has no share code.
local function build(parent: UIPanel, tool: string, look: Look): (UIWidget?, { UIWidget }?)
    if not SHARING[tool] then
        return nil, nil
    end
    local line = UI.panel({ parent = parent, layout = "row", gap = sizes.gapSmall })
    UI.label({
        parent = line,
        text = "Share",
        width = look.nameWidth,
        verticalAlign = "center",
        tooltip = "Copy what this tool has picked as a share code, or paste someone's code to put it on.",
    })
    local field = UI.textField({
        parent = line,
        width = look.width - look.nameWidth - sizes.gapSmall,
        placeholder = "Paste a code here",
    })
    local buttons = UI.panel({ parent = parent, layout = "row", gap = sizes.gapSmall })
    local half = (look.width - sizes.gapSmall) / 2
    local copy = UI.button({ parent = buttons, text = "Copy code", width = half, tooltip = "Copy what this tool has picked as a share code." })
    local put = UI.button({ parent = buttons, text = "Put on", width = half })
    local said = UI.label({ parent = parent, text = "", role = "small", width = look.width, visible = false })
    local row: Row = { field = field, copy = copy, said = said, code = nil }
    rows[tool] = row
    copy.pressed:connect(function()
        copyPressed(tool, row)
    end)
    local function submit()
        if field.text ~= row.code then
            pasteCode(tool, field.text)
        end
        field.text = ""
        row.code = nil
        copy.text = "Copy code"
    end
    put.pressed:connect(submit)
    field.submitted:connect(submit)
    return field, { copy, put }
end

return table.freeze({ build = build })
