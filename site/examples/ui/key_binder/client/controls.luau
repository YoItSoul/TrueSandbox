--!strict

Input.action("lean_left", { keys = { "Z" }, buttons = { "DpadLeft" }, label = "Lean left" })
Input.action("lean_right", { keys = { "C" }, buttons = { "DpadRight" }, label = "Lean right" })

local controls = UI.window({ title = "Controls", width = 640, gap = 12, resizable = false })

local function addRow(action: string, label: string)
    local row = UI.panel({ parent = controls, layout = "row", gap = 12 })
    UI.label({ parent = row, text = label, grow = true, verticalAlign = "center" })
    local keyboard = UI.keyBinder({ parent = row, action = action, width = 200 })
    UI.keyBinder({ parent = row, action = action, device = "controller", width = 200 })
    keyboard.changed:connect(function(input)
        Log.info(`{label} is on {input or "no key"}`)
    end)
end

addRow("lean_left", "Lean left")
addRow("lean_right", "Lean right")
