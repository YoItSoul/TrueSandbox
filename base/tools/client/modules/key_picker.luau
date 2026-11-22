--!strict

-- ============================================================
-- The tool gun: picking a key
-- ============================================================
-- A button that shows a key, like "M", or "None". Click it, then
-- press the key you want. Backspace means no key, and Escape keeps
-- the old one. Any tool's settings can use as many as they like.
--
-- Only one picker waits at a time, so this module remembers which
-- one is waiting. client/tool_menu.luau hands it each key that goes
-- down (`take`), and asks `isWaiting` so the same key doesn't also
-- close the menu or fire a contraption.
-- ============================================================

export type Picker = { refresh: () -> () }

export type PickerOptions = {
    parent: UIParent,
    width: number,
    getKey: () -> string,
    setKey: (key: string) -> (),
}

local WAITING_TEXT = "Press a key..."
local HELP = "Click, then press a key. Backspace clears it, and Escape keeps the old one."

local waitingFor: ((key: string) -> ())? = nil

local function make(options: PickerOptions): Picker
    local button = UI.button({
        parent = options.parent,
        text = "",
        width = options.width,
        tooltip = HELP,
    })
    local function onKey(key: string)
        if key ~= "Escape" then
            options.setKey(if key == "Backspace" then "" else key)
        end
    end
    button.pressed:connect(function()
        waitingFor = onKey
    end)
    local function refresh()
        local key = options.getKey()
        button.text = if waitingFor == onKey then WAITING_TEXT elseif key == "" then "None" else key
    end
    return { refresh = refresh }
end

local function isWaiting(): boolean
    return waitingFor ~= nil
end

local function take(key: string)
    local onKey = waitingFor
    waitingFor = nil
    if onKey then
        onKey(key)
    end
end

local function stopWaiting()
    waitingFor = nil
end

return table.freeze({
    make = make,
    isWaiting = isWaiting,
    take = take,
    stopWaiting = stopWaiting,
})
