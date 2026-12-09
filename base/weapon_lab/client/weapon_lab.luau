--!strict

-- ============================================================
-- The Weapon Lab
-- ============================================================
-- Making a gun used to mean guessing numbers: where the gun sits
-- in your hands, where your eye lines up with the sight, where the
-- barrel ends, where casings fly out. Change a number, restart,
-- look, repeat.
--
-- The Lab lets you do it live. Take your gun out, open the
-- console (the key under Escape), and type `weapon_lab`:
--
--   1. Pick what to move: the hold (position or turn), the sight,
--      the muzzle, or the casing port.
--   2. Nudge it with the buttons, or close the window and use the
--      arrow keys (left/right, up/down) and Page Up/Page Down
--      (forward/back). You can aim (right mouse) while you nudge,
--      to line up the sight.
--   3. Colored crosses show the sight (blue), muzzle (red), and
--      casing port (yellow) on the gun.
--   4. Press "Copy as code" (it goes on your clipboard) and
--      paste the lines into your Weapons.define.
--
-- Changes only last until you leave the game. They come from
-- Weapons.tune, which only works on your own game (the client).
--
-- The window is made in client/modules/lab_window.luau. B on a
-- controller closes it, like `weapon_lab` again. It's an action
-- too, with no key to start with: put it on one in Settings, Keys
-- ("Mod tools").
-- ============================================================

local LabWindow = require("./modules/lab_window")

-- ============================================================
-- 1. What can be moved, and by how much
-- ============================================================

type Target = { key: string, label: string, isTurn: boolean }

local TARGETS: { Target } = {
    { key = "holdPosition", label = "Hold position", isTurn = false },
    { key = "holdRotation", label = "Hold turn", isTurn = true },
    { key = "aimPoint", label = "Sight", isTurn = false },
    { key = "muzzlePoint", label = "Muzzle", isTurn = false },
    { key = "ejectPoint", label = "Casing port", isTurn = false },
}

local MOVE_STEPS = { 0.001, 0.005, 0.01, 0.05 } -- meters
local TURN_STEPS = { 1, 5, 15, 45 } -- degrees
local MOVE_STEP_NAMES = { "1 mm", "5 mm", "10 mm", "50 mm" }
local TURN_STEP_NAMES = { "1 degree", "5 degrees", "15 degrees", "45 degrees" }

local picked = 1
local stepIndex = 2
local isActive = false

-- The lab looks at your gun each frame only while it's on: from the
-- first time you open it until you press Stop (section 6).
local everyFrame: () -> ()
local frameListener: Connection? = nil
local function setActive(on: boolean)
    isActive = on
    if on and not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    elseif not on and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function currentTarget(): Target
    return TARGETS[picked]
end

local function stepSize(): number
    return if currentTarget().isTurn then TURN_STEPS[stepIndex] else MOVE_STEPS[stepIndex]
end

-- ============================================================
-- 2. Reading and changing the gun you hold
-- ============================================================
-- Weapons.positionsOf reads the numbers; Weapons.tune changes them
-- right away and the gun in your hands follows.

local function heldWeaponName(): string?
    if not LocalPlayer:isValid() then
        return nil
    end
    local weapon = LocalPlayer.activeWeapon
    return if weapon then weapon.name else nil
end

local function valueOf(positions: CurrentWeaponPositions, target: Target): vector?
    if target.key == "holdPosition" then
        return positions.holdOffset.position
    elseif target.key == "holdRotation" then
        return positions.holdOffset.rotation
    end
    return (positions :: any)[target.key]
end

local function nudge(axis: vector)
    local name = heldWeaponName()
    if not name then
        return
    end
    local target = currentTarget()
    local positions = Weapons.positionsOf(name)
    local moved = (valueOf(positions, target) or vector.zero) + axis * stepSize()
    if target.key == "holdPosition" then
        local rotation = positions.holdOffset.rotation
        Weapons.tune(name, { holdOffset = { position = moved, rotation = rotation } })
    elseif target.key == "holdRotation" then
        local position = positions.holdOffset.position
        Weapons.tune(name, { holdOffset = { position = position, rotation = moved } })
    else
        local change: any = {}
        change[target.key] = moved
        Weapons.tune(name, change)
    end
end

-- ============================================================
-- 3. Turning the numbers into code you can paste
-- ============================================================

local function round(value: number): string
    local text = string.gsub(string.format("%.3f", value), "%.?0+$", "")
    return if text == "" or text == "-" then "0" else text
end

local function vectorCode(value: vector): string
    return `vector.create({round(value.x)}, {round(value.y)}, {round(value.z)})`
end

local function codeFor(name: string): string
    local positions = Weapons.positionsOf(name)
    local hold = positions.holdOffset
    local where, turn = vectorCode(hold.position), vectorCode(hold.rotation)
    local holdCode = `position = {where}, rotation = {turn}`
    local parts = { `holdOffset = \{ {holdCode} \}` }
    for _, key in { "aimPoint", "muzzlePoint", "ejectPoint" } do
        local value = (positions :: any)[key]
        if value then
            table.insert(parts, `{key} = {vectorCode(value)}`)
        end
    end
    return `positions = \{ {table.concat(parts, ", ")} \},`
end

-- ============================================================
-- 4. The window
-- ============================================================
-- The window shows the numbers again whenever something changes
-- them: a press, a nudge key, or taking out another gun.

local targetNames: { string } = {}
for _, target in TARGETS do
    table.insert(targetNames, target.label)
end
local view = LabWindow.build(targetNames, MOVE_STEP_NAMES)
local shownWeapon: string? = nil

local function describe(value: vector?): string
    if not value then
        return "not set yet: nudge to place it"
    end
    return `{round(value.x)}, {round(value.y)}, {round(value.z)}`
end

local function refreshWindow(name: string)
    shownWeapon = name
    view.weaponName.text = `Holding {name}`
    for index, button in view.targets do
        button.selected = index == picked
    end
    local target = currentTarget()
    view.value.text = `{target.label}: {describe(valueOf(Weapons.positionsOf(name), target))}`
    view.step.options = if target.isTurn then TURN_STEP_NAMES else MOVE_STEP_NAMES
    view.step.selected = stepIndex
end

local function refreshIfOpen()
    local name = heldWeaponName()
    if name and view.window.visible then
        refreshWindow(name)
    end
end

local function nudgeAndShow(axis: vector)
    nudge(axis)
    refreshIfOpen()
end

for index, button in view.targets do
    button.pressed:connect(function()
        picked = index
        refreshIfOpen()
    end)
end

for _, each in view.nudges do
    each.button.pressed:connect(function()
        nudgeAndShow(each.direction)
    end)
end

view.step.changed:connect(function(index)
    stepIndex = index
end)

view.copy.pressed:connect(function()
    local name = heldWeaponName()
    if name then
        view.code.text = codeFor(name)
        UI.copy(view.code.text)
        Log.info(`{name}: {view.code.text}`)
    end
end)

view.stop.pressed:connect(function()
    setActive(false)
    view.window.visible = false
end)

-- ============================================================
-- 5. Markers on the gun
-- ============================================================
-- A small cross at each point, redrawn every frame with short
-- lines. Weapons.viewModelPoint turns a point on the gun model
-- into a place in the world. The colors are the theme's.

local colors = UI.getTheme().colors
local MARKERS = {
    { key = "aimPoint", color = colors.blue },
    { key = "muzzlePoint", color = colors.red },
    { key = "ejectPoint", color = colors.yellow },
}
local CROSS_SIZE = 0.012
local CROSS_AXES = { vector.create(1, 0, 0), vector.create(0, 1, 0), vector.create(0, 0, 1) }

local function drawCross(center: vector, color: Color)
    for _, axis in CROSS_AXES do
        local from = Weapons.viewModelPoint(center - axis * CROSS_SIZE)
        local to = Weapons.viewModelPoint(center + axis * CROSS_SIZE)
        if from and to then
            Lines.draw(from, to, { width = 0.003, color = color, onTop = true })
        end
    end
end

local function drawMarkers(name: string)
    local positions = Weapons.positionsOf(name)
    for _, marker in MARKERS do
        local point = (positions :: any)[marker.key]
        if point then
            drawCross(point, marker.color)
        end
    end
end

-- ============================================================
-- 6. Keys and every frame
-- ============================================================

local CATEGORY = "Mod tools"

local function toggle()
    if not heldWeaponName() then
        Log.info("Take out a gun first: the Weapon Lab lines up the one you hold.")
        return
    end
    setActive(true)
    view.window.visible = not view.window.visible
    if view.window.visible then
        refreshIfOpen()
        view.targets[picked]:focus()
    end
end

local labKey = Input.action("weapon_lab", { title = "Open Weapon Lab", category = CATEGORY })
labKey.pressed:connect(toggle)
Console.command(
    "weapon_lab",
    { help = "weapon_lab: opens or closes the Weapon Lab for the gun you hold" },
    toggle
)

-- B, the menus' back key, closes the window (backPressed); the
-- nudge keys keep working. Escape is the back key too, but it's
-- also the pause key, so backPressed leaves Escape to the pause
-- menu.
view.window.backPressed:connect(function()
    view.window.visible = false
end)

-- The nudges are named actions on the arrow keys and Page Up/Down,
-- so players can move them in the settings window.
local NUDGES: { { name: string, key: KeyName, axis: vector } } = {
    { name = "right", key = "Right", axis = vector.create(1, 0, 0) },
    { name = "left", key = "Left", axis = vector.create(-1, 0, 0) },
    { name = "up", key = "Up", axis = vector.create(0, 1, 0) },
    { name = "down", key = "Down", axis = vector.create(0, -1, 0) },
    { name = "away", key = "PageUp", axis = vector.create(0, 0, -1) },
    { name = "closer", key = "PageDown", axis = vector.create(0, 0, 1) },
}

for _, step in NUDGES do
    local action = Input.action(`weapon_lab_{step.name}`, {
        keys = { step.key },
        title = `Weapon Lab: nudge {step.name}`,
        category = CATEGORY,
    })
    action.pressed:connect(function()
        if isActive then
            nudgeAndShow(step.axis)
        end
    end)
end

function everyFrame()
    local name = heldWeaponName()
    if not isActive or not name then
        view.window.visible = false
        return
    end
    drawMarkers(name)
    if view.window.visible and name ~= shownWeapon then
        refreshWindow(name)
    end
end
