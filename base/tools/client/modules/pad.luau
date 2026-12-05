--!strict

-- ============================================================
-- The tool gun on a controller: the D-pad's second layer
-- ============================================================
-- A controller has few buttons free while the tool gun is out: the
-- D-pad, LB, and the right stick's click. The tools give their arrow
-- keys to the D-pad directly (each action's `buttons`). Holding LB
-- gives the D-pad a second set: up and down for Page Up and Page
-- Down, left and right for Home and End. A tool asks for one of those
-- with `layered`, and its own D-pad actions wait while LB is held
-- (`isLayering`), so one press never does both.
--
-- Hints draw a layered key as LB and the D-pad button side by side
-- (`iconsFor`). On a keyboard those icons take no room, since these
-- actions have no keys; on a controller the keyboard's do.
-- ============================================================

export type Slot = "up" | "down" | "left" | "right"

local BUTTONS: { [Slot]: ControllerButton } = { up = "DpadUp", down = "DpadDown", left = "DpadLeft", right = "DpadRight" }

local LAYER = Input.action("tool_pad_layer", {
    buttons = { "LeftShoulder" },
    title = "Tool gun: hold for the D-pad's second set (controller)",
    category = "Tool gun",
})

local SLOT_ACTIONS: { [Slot]: InputAction } = {}
for slot, button in BUTTONS do
    SLOT_ACTIONS[slot] = Input.action(`tool_pad_{slot}`, {
        buttons = { button },
        title = `Tool gun: {slot} on the D-pad's second set (controller)`,
        category = "Tool gun",
    })
end

type Binding = { slot: Slot, isActive: () -> boolean, act: () -> () }

local bindings: { Binding } = {}
-- Which slot each keyboard action has on the second set, for hints.
local slotOf: { [string]: Slot } = {}

for slot, action in SLOT_ACTIONS do
    action.pressed:connect(function()
        if not LAYER:isDown() then
            return
        end
        for _, binding in bindings do
            if binding.slot == slot and binding.isActive() then
                binding.act()
            end
        end
    end)
end

-- Puts `act` on LB with the D-pad's `slot`, for the keyboard action
-- named `actionName` (its hint shows both), while `isActive` says yes.
local function layered(actionName: string, slot: Slot, isActive: () -> boolean, act: () -> ())
    table.insert(bindings, { slot = slot, isActive = isActive, act = act })
    slotOf[actionName] = slot
end

-- True while LB is held: a tool's own D-pad actions wait then.
local function isLayering(): boolean
    return LAYER:isDown()
end

-- The controller's icons for an action on the second set, for a rich
-- hint, or "" when it has none.
local function iconsFor(actionName: string): string
    local slot = slotOf[actionName]
    return if slot then `<key=tool_pad_layer><key=tool_pad_{slot}>` else ""
end

return table.freeze({ BUTTONS = BUTTONS, layered = layered, isLayering = isLayering, iconsFor = iconsFor })
