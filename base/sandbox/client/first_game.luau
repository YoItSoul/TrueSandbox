--!strict

-- ============================================================
-- The first-game card
-- ============================================================
-- A new player lands in Sandbox with the hand out and nothing on
-- screen saying what they can do. This card says the one thing
-- that opens up everything else:
--
--   Hold Q to spawn things
--   Props, weapons, vehicles, and tools, with one search for all of it
--   1: the hand  ·  6: the tool gun  ·  Tab: who's here
--
-- It's never in the way: it doesn't stop the game or catch the
-- pointer, and it goes away for good the first time the spawn
-- menu opens. Until then it comes back each Sandbox game. Your own
-- game remembers (Storage), so it's the same on every server that
-- plays Sandbox as it comes. With hints off in the game's settings
-- it never shows.
--
-- The keys are the ones the player picked in the settings window,
-- and on a controller it names the buttons instead.
-- ============================================================

local LEARNED = "spawnMenuOpened"
local SEPARATOR = "  ·  "

-- ============================================================
-- 1. Naming the keys, the way you play
-- ============================================================
-- An action's keyText is what to call its key: the one the player
-- chose, on the keyboard and mouse or on a controller, whichever
-- they last played with (Input.lastDevice()). It's nil when the
-- action has no key there. Events.InputDeviceChanged says when
-- the player switches.
--
-- Input.getAction only looks an action up. "scoreboard" belongs to
-- the scoreboard mod, which a server may leave out; then there's
-- no such action, and Input.action would make an empty one that
-- the Keys page in the settings would list.

local function keyOf(actionName: string): string?
    local action = Input.getAction(actionName)
    return if action then action.keyText else nil
end

local isOnController = Input.lastDevice() == "controller"

Events.InputDeviceChanged:connect(function(device)
    isOnController = device == "controller"
end)

-- ============================================================
-- 2. The words
-- ============================================================
-- Sandbox gives every player the hand on 1 and the tool gun on 6
-- (server/starting_tools.luau). A shortcut is left out when the
-- player has no key for it.

type Shortcut = { action: string, what: string }

local SHORTCUTS: { Shortcut } = table.freeze({
    { action = "slot_primary", what = "for the hand" },
    { action = "slot_6", what = "for the tool gun" },
    { action = "scoreboard", what = "to see who's here" },
})

local function keyboardWords(spawnKey: string): (string, string)
    local named = {}
    for _, shortcut in SHORTCUTS do
        local key = keyOf(shortcut.action)
        if key then
            table.insert(named, `{key} {shortcut.what}`)
        end
    end
    return `Hold {spawnKey} to spawn things`, table.concat(named, SEPARATOR)
end

local function controllerWords(spawnButton: string): (string, string)
    local nextButton = keyOf("next_weapon")
    local switching = if nextButton
        then `{nextButton} for the next weapon, like the hand or the tool gun`
        else ""
    return `Hold the {spawnButton} button to spawn things`, switching
end

local WHAT_IT_HOLDS = "Props, weapons, vehicles, and tools, with one search for all of it"

-- The title and the shortcut line, or nothing when there's no key
-- (or button) to name.
local function words(): (string?, string)
    local spawnKey = keyOf("spawn_menu")
    if not spawnKey then
        return nil, ""
    end
    if isOnController then
        return controllerWords(spawnKey)
    end
    return keyboardWords(spawnKey)
end

-- ============================================================
-- 3. The card
-- ============================================================
-- Near the top of the middle, under the row of weapon slots, so it's
-- where you look without covering what's in front of you.

local card = UI.panel({
    anchor = "top_center",
    offset = { x = 0, y = 172 },
    box = "card",
    gap = 4,
    clickThrough = true,
    visible = false,
})
local title = UI.label({ parent = card, text = "", role = "heading" })
UI.label({ parent = card, text = WHAT_IT_HOLDS, role = "small" })
local shortcuts = UI.label({ parent = card, text = "", role = "small" })

-- ============================================================
-- 4. When it shows
-- ============================================================
-- Opening the spawn menu posts "spawn_menu:opened". That's the
-- player doing what the card says, so it's never needed again.
-- The words are worked out again only when something they depend
-- on changes: the device, or the keys and hints in the settings.

local hasLearned = Storage.get(LEARNED, false)
local showsHints = Accessibility.current().hints
-- Which way the words were last written (true: for a controller),
-- or nil to write them again.
local wordsFor: boolean? = nil
local hasWords = false

Messages.listen("spawn_menu:opened", function()
    if not hasLearned then
        hasLearned = true
        Storage.set(LEARNED, true)
    end
end)

Events.SettingsClosed:connect(function()
    showsHints = Accessibility.current().hints
    wordsFor = nil
end)

-- Another kind of controller names its buttons its own way, so any
-- change of device writes the words again.
Events.InputDeviceChanged:connect(function()
    wordsFor = nil
end)

local function writeWords()
    wordsFor = isOnController
    local heading, line = words()
    hasWords = heading ~= nil
    title.text = heading or ""
    shortcuts.text = line
    shortcuts.visible = line ~= ""
end

-- Whatever covers the middle of the screen (the pause menu, the
-- scoreboard) says so with "base:hud_covered"; the card steps aside
-- until it's gone.
local coveredBy: { [string]: boolean } = {}
Messages.listen("base:hud_covered", function(data: any)
    if type(data) == "table" and type(data.by) == "string" then
        coveredBy[data.by] = if data.covered == true then true else nil
    end
end)

-- Runs every frame, so the card only changes when something did.
Events.Update:connect(function()
    local isPlaying = LocalPlayer.isAlive and next(coveredBy) == nil
    local shouldShow = isPlaying and showsHints and not hasLearned
    if shouldShow and wordsFor ~= isOnController then
        writeWords()
    end
    card.visible = shouldShow and hasWords
end)
