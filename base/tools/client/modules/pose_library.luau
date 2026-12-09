--!strict

-- ============================================================
-- The tool gun: your poses
-- ============================================================
-- P, while Pose holds a ragdoll, opens a window of poses:
--
--   Built in      Sitting, Lying, Arms crossed, Waving
--                 (shared/pose_presets.luau)
--   Yours         the ones you saved, newest last
--   Name, Save    saves the held ragdoll's pose under that name
--
-- "Put on" sends a pose to the server, which puts it on the
-- ragdoll you hold, and lists it on your undo list. A pose fits any
-- ragdoll with bones of the same names, so a pose saved on one body
-- goes on any other with the same skeleton.
--
-- Your poses stay on your computer (Storage), so they're there next
-- time, on any server that runs this mod as it comes.
-- ============================================================

local Shared = require("../../shared/tools")
local Presets = require("../../shared/pose_presets")
local ToolGunFrames = require("./tool_gun_frames")

local STORAGE_KEY = "poses"
local MOST_POSES = 100
local MOST_NAME = 40 -- letters
local MOST_BONES = 256 -- what one message can carry
local WIDTH = 560
local LIST_HEIGHT = 360
local BUTTON_WIDTH = 120

-- A saved pose keeps each turn as three numbers, since Storage
-- keeps text, numbers, true or false, and tables of those.
type Saved = { name: string, bones: { [string]: { number } } }

local sizes = UI.getTheme().sizes

-- ============================================================
-- 1. Your saved poses
-- ============================================================
-- Anything in Storage that isn't a pose (from an older version,
-- or edited by hand) is skipped.

local function isTurn(value: any): boolean
    if type(value) ~= "table" or #value ~= 3 then
        return false
    end
    for _, part in value do
        if type(part) ~= "number" then
            return false
        end
    end
    return true
end

local function isSaved(value: any): boolean
    if type(value) ~= "table" or type(value.name) ~= "string" or type(value.bones) ~= "table" then
        return false
    end
    for name, turn in value.bones do
        if type(name) ~= "string" or not isTurn(turn) then
            return false
        end
    end
    return true
end

local saved: { Saved } = {}
for _, value in Storage.get(STORAGE_KEY, {} :: { any }) do
    if isSaved(value) and #saved < MOST_POSES then
        table.insert(saved, value :: Saved)
    end
end

local function keep(): string?
    return Storage.set(STORAGE_KEY, saved :: any).problem
end

-- ============================================================
-- 2. Putting a pose on, and saving one
-- ============================================================

local function pickedRagdoll(): Entity?
    return if LocalPlayer:isValid() then LocalPlayer:getEntity("toolPicked") else nil
end

local function putOn(name: string, bones: { [string]: vector }, tipsBack: number?)
    local names: { string } = {}
    local turns: { vector } = {}
    for bone in bones do
        table.insert(names, bone)
    end
    table.sort(names)
    for _, bone in names do
        table.insert(turns, bones[bone])
    end
    Net.send(Shared.PoseApply, {
        name = name,
        bones = names,
        turns = turns,
        tipsBack = tipsBack or 0,
    })
end

local function turnsOf(pose: Saved): { [string]: vector }
    local bones = {}
    for name, turn in pose.bones do
        bones[name] = vector.create(turn[1], turn[2], turn[3])
    end
    return bones
end

-- Gives back what went wrong, or nil once it's saved. Saving under
-- a name you already used replaces that pose.
local function saveAs(name: string): string?
    local ragdoll = pickedRagdoll()
    local pose = if ragdoll then ragdoll:getPose() else nil
    if not pose then
        return "Pick a ragdoll with Pose first."
    end
    local bones: { [string]: { number } } = {}
    local count = 0
    for bone, turn in pose do
        bones[bone] = { turn.x, turn.y, turn.z }
        count += 1
    end
    if count > MOST_BONES then
        return `A pose can keep {MOST_BONES} bones, and this one has {count}.`
    end
    for index, other in saved do
        if other.name == name then
            table.remove(saved, index)
            break
        end
    end
    if #saved >= MOST_POSES then
        return `You can keep {MOST_POSES} poses. Remove one first.`
    end
    table.insert(saved, { name = name, bones = bones })
    return keep()
end

-- ============================================================
-- 3. The window
-- ============================================================

local panel = UI.panel({ anchor = "center", gap = sizes.gapMedium, visible = false })
UI.label({ parent = panel, text = "Poses", role = "heading" })
UI.label({
    parent = panel,
    text = "Put a pose on the ragdoll you hold, or save its pose to use on any body like it.",
    role = "small",
    width = WIDTH,
})
local scroll = UI.scroll({ parent = panel, width = WIDTH, height = LIST_HEIGHT })
local list = UI.panel({ parent = scroll, gap = sizes.gapSmall })
local saveRow = UI.panel({ parent = panel, layout = "row", gap = sizes.gapSmall })
local nameField = UI.textField({
    parent = saveRow,
    placeholder = "Name this pose",
    keepTyping = false,
    width = WIDTH - BUTTON_WIDTH - sizes.gapSmall,
})
local saveButton = UI.button({ parent = saveRow, text = "Save", width = BUTTON_WIDTH })
local note = UI.label({ parent = panel, text = "", role = "small", width = WIDTH, visible = false })
local done = UI.button({ parent = panel, text = "Done", style = "primary", align = "center" })

local function say(text: string?)
    note.text = text or ""
    note.visible = text ~= nil
end

local function row(name: string, onPutOn: () -> (), onRemove: (() -> ())?)
    local line = UI.panel({ parent = list, layout = "row", gap = sizes.gapSmall })
    local buttons = if onRemove then 2 else 1
    local nameWidth = WIDTH - buttons * (BUTTON_WIDTH + sizes.gapSmall) - 2 * sizes.gapMedium
    UI.label({ parent = line, text = name, width = nameWidth, verticalAlign = "center" })
    UI.button({ parent = line, text = "Put on", width = BUTTON_WIDTH }).pressed:connect(onPutOn)
    if onRemove then
        local remove =
            UI.button({ parent = line, text = "Remove", style = "quiet", width = BUTTON_WIDTH })
        remove.pressed:connect(onRemove)
    end
end

local function showList()
    list:destroyChildren()
    UI.label({ parent = list, text = "Built in", role = "caption" })
    for _, preset in Presets.PRESETS do
        row(preset.name, function()
            putOn(preset.name, preset.bones, preset.tipsBack)
        end)
    end
    UI.label({ parent = list, text = "Yours", role = "caption" })
    if #saved == 0 then
        UI.label({ parent = list, text = "None yet: name one below and save it.", role = "small" })
    end
    for index, pose in saved do
        row(pose.name, function()
            putOn(pose.name, turnsOf(pose))
        end, function()
            table.remove(saved, index)
            say(keep())
            showList()
        end)
    end
end

local function save(typed: string)
    local name = string.sub(string.match(typed, "^%s*(.-)%s*$") or "", 1, MOST_NAME)
    if name == "" then
        say("Give the pose a name first.")
        return
    end
    local problem = saveAs(name)
    say(problem)
    if not problem then
        nameField.text = ""
        showList()
    end
end

saveButton.pressed:connect(function()
    save(nameField.text)
end)
nameField.submitted:connect(save)

-- ============================================================
-- 4. Opening and closing
-- ============================================================
-- P opens it while `canOpen` says so (client/tools.luau: the tool
-- gun is out with Pose holding a ragdoll). Done or B closes it, and
-- so does letting go of the ragdoll. P only opens it: while you type
-- a name, this mod still hears its own keys, so a P in "Pip" mustn't
-- close the window. Pose's other keys wait while it's open, too.

local function setOpen(isOpen: boolean)
    panel.visible = isOpen
    if isOpen then
        say(nil)
        showList()
        nameField:focus()
    end
end

local function isOpen(): boolean
    return panel.visible
end

local function start(canOpen: () -> boolean)
    local opener = Input.action("pose_library", {
        keys = { "P" },
        title = "Pose: your poses",
        category = "Tool gun",
    })
    opener.pressed:connect(function()
        if not isOpen() and canOpen() and pickedRagdoll() then
            setOpen(true)
        end
    end)
    done.pressed:connect(function()
        setOpen(false)
    end)
    panel.backPressed:connect(function()
        setOpen(false)
    end)
    local function everyFrame()
        if isOpen() and not (canOpen() and pickedRagdoll()) then
            setOpen(false)
        end
    end
    ToolGunFrames.whileOut(function()
        return Events.Update:connect(everyFrame)
    end)
end

return table.freeze({ start = start, isOpen = isOpen })
