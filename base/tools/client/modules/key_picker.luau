--!strict

-- ============================================================
-- The tool gun: picking a key
-- ============================================================
-- A button that shows a key, like "M", or "None". Click it, then
-- press the key you want. Backspace means no key, and Escape (or B
-- on a controller) keeps the old one. Any tool's settings can use as many as they like.
--
-- A controller's buttons, triggers and stick pushes are keys too,
-- named with "Pad" in front ("PadY", "PadRightTrigger"). They show
-- in words, like "Pad right trigger", and on a controller its own
-- button is drawn after them (UI.keyIcon). A, B, Start and Back
-- stay the menus' own, so a press of one is never taken.
--
-- Only one picker waits at a time, so this module remembers which
-- one is waiting. client/tool_menu.luau hands it each key that goes
-- down (`take`), and asks `isWaiting` so the same key doesn't also
-- close the menu or fire a contraption.
-- ============================================================

export type Picker = { refresh: () -> (), button: UIButton }

export type PickerOptions = {
    parent: UIParent,
    width: number,
    getKey: () -> string,
    setKey: (key: string) -> (),
}

local WAITING_TEXT = "Press a key..."
local MENU_BUTTONS: { [string]: boolean } = { PadA = true, PadB = true, PadStart = true, PadBack = true }
local sizes = UI.getTheme().sizes
local ICON_ROOM = math.ceil(sizes.control * 1.5) + sizes.gapSmall

local waitingFor: ((key: string) -> ())? = nil

-- "PadRightTrigger" is the button "RightTrigger"; a keyboard key has none.
local function padButtonOf(key: string): string?
    if string.sub(key, 1, 3) == "Pad" and #key > 3 then
        return string.sub(key, 4)
    end
    return nil
end

-- "Y" stays "Pad Y"; "RightTrigger" reads "Pad right trigger",
-- "DpadUp" "Pad D-pad up", and a stick's press "Pad left stick press".
local function padWords(button: string): string
    if #button == 1 or button == "Start" or button == "Back" then
        return `Pad {button}`
    end
    local words = string.lower((string.gsub(button, "(%l)(%u)", "%1 %2")))
    words = string.gsub(words, "^dpad", "D-pad")
    if button == "LeftStick" or button == "RightStick" then
        words ..= " press"
    end
    return `Pad {words}`
end

local function make(options: PickerOptions): Picker
    local row = UI.panel({ parent = options.parent, layout = "row", gap = sizes.gapSmall })
    local button = UI.button({
        parent = row,
        text = "",
        width = options.width,
    })
    local iconSlot = UI.panel({ parent = row, width = ICON_ROOM - sizes.gapSmall, visible = false })
    local icon = UI.keyIcon({ parent = iconSlot, action = "Y" })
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
        local padButton = padButtonOf(key)
        local isIconShown = padButton ~= nil and waitingFor ~= onKey and Input.lastDevice() == "controller"
        if padButton and icon.action ~= padButton then
            icon.action = padButton
        end
        iconSlot.visible = isIconShown
        local width = if isIconShown then options.width - ICON_ROOM else options.width
        if button.width ~= width then
            button.width = width
        end
        button.text = if waitingFor == onKey
            then WAITING_TEXT
            elseif key == ""
            then "None"
            elseif padButton
            then padWords(padButton)
            else key
    end
    return { refresh = refresh, button = button }
end

local function isWaiting(): boolean
    return waitingFor ~= nil
end

local function take(key: string)
    if MENU_BUTTONS[key] then
        return
    end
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
