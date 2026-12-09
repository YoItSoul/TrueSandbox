--!strict

-- ============================================================
-- The tool gun: the tool menu
-- ============================================================
-- Tools have one home, the spawn menu's tools column: E (RB on a
-- controller) with the tool gun out opens the spawn menu there, and
-- each tool's card is drawn in the menu's settings area
-- (client/modules/hosted_settings.luau). The window below is only
-- for games without the spawn menu. Press E with the tool gun out
-- in one of those to open a window in the game's soft look:
--
--   - every tool, two to a line, so you can pick one directly
--     instead of pressing R until you reach it. The tool you have
--     is the highlight pill (selected = true).
--   - a raised card for the picked tool: what it does, and its
--     settings if it has any. Each tool's settings are a list in
--     client/modules/setting_lists.luau.
--   - after the tool gun's own, the tools other mods define
--     (Tools.define), with their settings. When mods change them,
--     the window is made again (section 6).
--
-- E, Done, or B on a controller closes it. The arrow keys and the
-- d-pad move between the tools and the settings.
--
-- This file also passes on the keys your contraptions use
-- (section 4), so thrusters, winches, and hoverballs answer them,
-- and tells other mods, like the spawn menu, about the tools
-- (section 5).
-- ============================================================

local Shared = require("../shared/tools")
local KeyPicker = require("./modules/key_picker")
local KeyWords = require("./modules/key_words")
local Lists = require("./modules/setting_lists")
local MenuWindow = require("./modules/menu_window")
local Presets = require("./modules/tool_presets")
local Values = require("./modules/tool_values")
local HostedSettings = require("./modules/hosted_settings")

-- ============================================================
-- 1. The window
-- ============================================================
-- A panel with buttons, made in client/modules/menu_window.luau.
-- While any button is on screen the game frees your mouse so you
-- can click them.
--
-- It's made the first time it opens, not as the game starts. A
-- script's start has the same time limit as any call, and on a
-- slow or busy computer a big window can take many times longer
-- to make than it does on a fast one. Until then `view` is nil.

local view: MenuWindow.Window? = nil
local setOpen: (isOpen: boolean) -> ()

local function window(): MenuWindow.Window
    if view then
        return view
    end
    local made = MenuWindow.build()
    for index, button in made.toolButtons do
        button.pressed:connect(function()
            Net.send(Shared.ToolPicked, { tool = index, equip = false })
        end)
    end
    made.done.pressed:connect(function()
        setOpen(false)
    end)
    -- B, the menus' back key, closes the menu (backPressed). Escape
    -- is the back key too, but backPressed leaves it to the pause
    -- key, which section 3 answers while the menu is open. While a
    -- key setting waits, B keeps its old key, as Escape does: a
    -- controller has no other way out.
    made.panel.backPressed:connect(function()
        if KeyPicker.isWaiting() then
            KeyPicker.take("Escape")
        else
            setOpen(false)
        end
    end)
    view = made
    return made
end

local function isOpen(): boolean
    return view ~= nil and view.panel.visible
end

-- ============================================================
-- 2. Keeping the window up to date
-- ============================================================
-- The server owns which tool you have (the "tool" player value),
-- so the window reads it every frame: the picked tool is the
-- highlight pill, and only its card shows.

-- The server and this game list the same tools, but for a moment
-- after a mod defines one they may not, so a place past the end
-- counts as the first tool.
local function pickedTool(): number
    if not LocalPlayer:isValid() then
        return 1
    end
    local picked = LocalPlayer:getValue("tool", 1)
    return if Shared.allTools()[picked] then picked else 1
end

local function toolAt(index: number): Shared.Tool
    return Shared.allTools()[index]
end

local shownTool = 0

local function showPicked(picked: number)
    local shown = window()
    if shownTool ~= 0 then
        shown.cardFor(toolAt(shownTool)).panel.visible = false
    end
    shownTool = picked
    for index, button in shown.toolButtons do
        button.selected = index == picked
    end
    local card = shown.cardFor(toolAt(picked)).panel
    card.visible = true
    shown.leadRightTo(card)
end

-- The tool list scrolls to the button that has focus, but only once
-- the window is laid out, a frame after it shows. So the picked tool
-- gets focus then, and again whenever it changes while the window is
-- open (R, or another mod's "tools:settings").
local function focusPicked()
    Timers.after(0, function()
        if isOpen() then
            window().toolButtons[pickedTool()]:focus()
        end
    end)
end

local function showWindow()
    local picked = pickedTool()
    if picked ~= shownTool then
        showPicked(picked)
        focusPicked()
    end
    window().cardFor(toolAt(picked)).refresh()
end

-- ============================================================
-- 3. Opening and closing
-- ============================================================
-- E opens the window while the tool gun is out. E, Done, or B
-- closes it, and so does putting the tool gun away, dying, or
-- another window opening over it.

local function isHoldingToolGun(): boolean
    local weapon = LocalPlayer.activeWeapon
    return weapon ~= nil and weapon.name == Shared.Weapon.name
end

-- The window looks each frame only while it's open (whileOpen, below).
local whileOpen: () -> ()
local openFrames: Connection? = nil
local function followOpen(isOpening: boolean)
    if isOpening and not openFrames then
        openFrames = Events.Update:connect(whileOpen)
    elseif not isOpening and openFrames then
        openFrames:disconnect()
        openFrames = nil
    end
end

function setOpen(isOpening: boolean)
    followOpen(isOpening)
    if not isOpening and not view then
        return
    end
    local shown = window()
    shown.panel.visible = isOpening
    -- The tool gun's card under the crosshair steps aside while
    -- this is open, like it does for the pause menu (tools.luau).
    Messages.post("base:hud_covered", { by = "tool_menu", covered = isOpening })
    if isOpening then
        showWindow()
        focusPicked()
    end
end

-- Which other windows cover the screen ("base:hud_covered"). While
-- one does, Use doesn't open this: on a controller RB is Use and the
-- spawn menu's next tab too.
local coveredBy: { [string]: boolean } = {}

-- Whether our E opened the spawn menu, so E can shut it again.
local hasOpenedSpawnMenu = false

-- The spawn menu's tools column, or this window without it.
local function openTools()
    if HostedSettings.isHosted() then
        hasOpenedSpawnMenu = true
        Messages.post("spawn_menu:show_tools")
    else
        setOpen(true)
    end
end

Input.action("use").pressed:connect(function()
    if KeyPicker.isWaiting() then
        return
    elseif isOpen() then
        setOpen(false)
    elseif hasOpenedSpawnMenu and coveredBy.spawn_menu and Input.lastDevice() ~= "controller" then
        -- E shuts the spawn menu it opened. On a controller RB is Use
        -- and the menu's next tab, and B shuts it.
        Messages.post("spawn_menu:close_tools")
    elseif next(coveredBy) == nil and isHoldingToolGun() and not Use.targetOf(LocalPlayer) and not LocalPlayer.seat then
        -- Use on a door or a vehicle uses it instead of opening this.
        openTools()
    end
end)

-- Escape is the pause key too. While the menu is open it closes the
-- menu instead (or, while a key setting waits for a key, keeps the
-- old key), and "base:escape_taken" tells Base's pause menu not to
-- open with the same press.
Input.action("pause").pressed:connect(function()
    if not isOpen() then
        return
    end
    Messages.post("base:escape_taken", { by = "tools" })
    if not KeyPicker.isWaiting() then
        setOpen(false)
    end
end)

-- Another window over the screen (the scoreboard, the admin menu,
-- chat while you type: "base:hud_covered") takes its place, so two
-- windows never stack.
Messages.listen("base:hud_covered", function(data: any)
    if type(data) ~= "table" or type(data.by) ~= "string" or data.by == "tool_menu" then
        return
    end
    coveredBy[data.by] = if data.covered == true then true else nil
    if data.by == "spawn_menu" and data.covered ~= true then
        hasOpenedSpawnMenu = false
    end
    if data.covered == true and isOpen() then
        setOpen(false)
        KeyPicker.stopWaiting()
    end
end)

-- The menu goes away when you put the tool gun away or die.
local function isAlive(): boolean
    return LocalPlayer:isValid() and LocalPlayer.isAlive
end

function whileOpen()
    if isOpen() and (not isHoldingToolGun() or not isAlive()) then
        setOpen(false)
        KeyPicker.stopWaiting()
    end
    if isOpen() then
        showWindow()
    end
end

-- ============================================================
-- 4. Keys you've bound
-- ============================================================
-- The server keeps a list of the keys your contraptions use (the
-- "toolKeys" player value). When one of them goes down or up, we
-- pass it on. Other keys stay on your own game. While the menu is
-- waiting for a key, that key is taken as the new setting instead.

-- Keys pressed before you've spawned aren't anyone's yet.
local function isBound(key: string): boolean
    local ok, keys = pcall(function(): { JsonValue }
        return LocalPlayer:getValue("toolKeys", {} :: { JsonValue })
    end)
    return ok and table.find(keys, key) ~= nil
end

Events.KeyPressed:connect(function(key)
    if KeyPicker.isWaiting() then
        KeyPicker.take(key)
    elseif isBound(key) then
        Net.send(Shared.KeyChanged, { key = key, isDown = true })
    end
end)

Events.KeyReleased:connect(function(key)
    if isBound(key) then
        Net.send(Shared.KeyChanged, { key = key, isDown = false })
    end
end)

-- ============================================================
-- 5. Telling other mods about the tools
-- ============================================================
-- Other mods on your game can list and pick tools without knowing
-- this mod's code, through Messages:
--
--   "tools:list"      we post every tool: its name, hint (and
--                     richHint, the same for a rich label, with
--                     each key drawn), category, and settings (each one's list entry from
--                     setting_lists.luau plus its `value`), with
--                     `defined`, the full name, for a tool a mod
--                     defined, and
--                     which tool you have. At the start, whenever
--                     you change tools, and whenever a setting
--                     changes.
--   "tools:ask"       ask us to post the list again
--   "tools:pick"      { tool = 3 } picks a tool and takes the tool
--                     gun out
--   "tools:set"       { tool = 3, id = "speed", value = 2 } changes
--                     a setting (we check it, so a wrong value is
--                     just ignored)
--   "tools:settings"  { tool = 3 } picks it and opens its settings
--                     in the spawn menu (or the window without it)

local function settingsFor(name: string): { any }?
    local list = Lists.listOf(name)
    if not list then
        return nil
    end
    local settings = {}
    for _, setting in list.settings do
        local entry = table.clone(setting) :: any
        entry.value = Values.get(name, setting.id)
        table.insert(settings, entry)
    end
    return settings
end

-- The names of a tool's presets, in the menu's order, each saying
-- whether it's locked (Defaults and Base's).
local function presetNames(name: string): { JsonValue }
    local names: { JsonValue } = {}
    for _, entry in Presets.entries(name) do
        local named: JsonValue = { name = entry.name, locked = entry.isLocked }
        table.insert(names, named)
    end
    return names
end

-- Whether this player may use a tool. Until the server has told
-- this game the player's permissions, a tool that needs one is left out.
local function mayUse(tool: Shared.Tool): boolean
    local needs = Shared.permissionFor(tool)
    return needs == nil or Permissions.has(LocalPlayer, needs)
end

local function postToolList()
    local tools: { JsonValue } = {}
    for index, tool in Shared.allTools() do
        if not mayUse(tool) then
            continue
        end
        local list = Lists.listOf(tool.name)
        local entry: JsonValue = {
            index = index,
            name = Shared.titleOf(tool),
            defined = if tool.defined then tool.name else nil,
            hint = KeyWords.said(tool.hint),
            richHint = KeyWords.rich(tool.hint),
            category = tool.category,
            hasSettings = list ~= nil,
            settings = settingsFor(tool.name),
            presets = if list then presetNames(tool.name) else nil,
            note = if list and list.note then KeyWords.said(list.note) else nil,
        }
        table.insert(tools, entry)
    end
    -- hostsSettings: we draw each tool's card in the spawn menu's
    -- settings area ourselves (modules/hosted_settings.luau).
    local list: JsonValue = { tools = tools, picked = pickedTool(), hostsSettings = true }
    Messages.post("tools:list", list)
end

local function toolIndexIn(data: JsonValue?): number?
    local index = if type(data) == "table" then (data :: any).tool else nil
    return if type(index) == "number" and Shared.allTools()[index] then index else nil
end

Messages.listen("tools:ask", postToolList)
-- A player given or refused a tool's permission sees it come or go.
Events.PermissionsChanged:connect(postToolList)

Messages.listen("tools:pick", function(data)
    local index = toolIndexIn(data)
    if index then
        Net.send(Shared.ToolPicked, { tool = index, equip = true })
    end
end)

Messages.listen("tools:set", function(data)
    local index = toolIndexIn(data)
    local change = data :: any
    if not index or type(change.id) ~= "string" then
        return
    end
    if Values.set(toolAt(index).name, change.id, change.value) then
        postToolList()
    end
end)

Messages.listen("tools:settings", function(data)
    local index = toolIndexIn(data)
    if index then
        Net.send(Shared.ToolPicked, { tool = index, equip = true })
        openTools()
    end
end)

-- Other mods hear the list again whenever you pick another tool.
local postedPick = 0
local function postIfPicked()
    if pickedTool() ~= postedPick then
        postedPick = pickedTool()
        postToolList()
    end
end
postIfPicked()

local isListening = false
local function listenToPicks()
    if LocalPlayer:isValid() and not isListening then
        isListening = true
        LocalPlayer.valueChanged:connect(function(key)
            if key == "tool" then
                postIfPicked()
            end
        end)
    end
    postIfPicked()
end
listenToPicks()
Events.LocalPlayerSpawned:connect(listenToPicks)

-- The server starts every tool at its defaults; once you're in, it
-- hears the settings you saved last time.
Events.LocalPlayerSpawned:connect(function()
    Values.sendAll()
end)

-- ============================================================
-- 6. When mods define tools
-- ============================================================
-- A mod that loads or reloads can add tools or take them off. The
-- window is made again with the new list (open again if it was),
-- other mods hear the new list, and the server hears the settings
-- you saved for the new tools.

-- The window is made again the same way when the screen changes
-- size, so it fits the new one (menu_window.luau).
local function remake()
    if view then
        local wasOpen = isOpen()
        view.panel:destroy()
        view = nil
        shownTool = 0
        if wasOpen then
            setOpen(true)
        end
    end
end

Events.ScreenResized:connect(remake)

Shared.onToolsChanged(function()
    remake()
    postToolList()
    if LocalPlayer:isValid() then
        Values.sendAll()
    end
end)
