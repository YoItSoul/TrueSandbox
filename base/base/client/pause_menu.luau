--!strict

-- ============================================================
-- The pause menu
-- ============================================================
-- Escape (or Start) opens it: Keep playing, Let others join,
-- Settings, Mods, and Leave this game. Every game mode built on
-- Base has it.
--
-- It's a small window in the game's soft look: "Taking a break?"
-- as its title, a line saying what's being played
-- (Session.current()), a line saying what this server lets you
-- do to yourself, like flying through walls (Freedoms.all()), and
-- Keep playing as the one highlighted
-- button (look = "primary"),
-- which the keyboard and controller start on. Escape or Start
-- closes it again, and so does B.
-- ============================================================

local WINDOW_WIDTH = 560

-- ============================================================
-- 1. The window
-- ============================================================
-- The line saying what's being played is written each time the
-- menu opens, and hides when there's nothing to say. The window
-- fits itself to what's in it, so it grows and shrinks with it.
--
-- Behind it, a shade over the whole screen (anchor = "fill",
-- box = "shade") dims the game and any cards on the HUD, the way
-- the game's own windows do, so nothing seems to poke out from
-- behind the menu. Both are menu-level widgets, and the shade is
-- made first, so it draws just under the window (newer widgets
-- draw over older ones at the same level).

local sizes = UI.getTheme().sizes
local inside = WINDOW_WIDTH - 2 * sizes.gapHuge

-- "You're playing Sandbox on Training Yard.", with the game's
-- title too when it has one: "You're playing Sandbox on Training
-- Yard, in Friday Builds."
local function whatIsPlaying(): string
    local session = Session.current()
    if not session then
        return ""
    end
    local match = `{session.gameMode.name} on {session.map.name}`
    if session.title then
        return `You're playing {match}, in {session.title}.`
    end
    return `You're playing {match}.`
end

-- What takes you back to the game, for what you play with: "Press
-- Escape to go back to the game", or "Start or B to go back to the
-- game" on a controller. keyText is wherever the player put the key.
local pauseAction = Input.action("pause")
local backAction = Input.action("ui_cancel")

local function keyHelp(): string
    if not Accessibility.current().hints then
        return ""
    end
    local pause, back = pauseAction.keyText, backAction.keyText
    if Input.lastDevice() ~= "controller" then
        return `Press {pause or back or "Escape"} to go back to the game`
    end
    local keys = if pause and back then `{pause} or {back}` else pause or back
    return if keys then `{keys} to go back to the game` else ""
end

local shade = UI.panel({ anchor = "fill", box = "shade", level = "menu", visible = false })
local menu = UI.panel({
    anchor = "center",
    gap = sizes.gapLarge,
    width = WINDOW_WIDTH,
    visible = false,
})
local heading = UI.panel({ parent = menu, gap = sizes.gapTiny })
UI.label({ parent = heading, text = "Taking a break?", role = "title" })
local playing = UI.label({ parent = heading, text = "", role = "small", width = inside })
local freedomsLine = UI.label({ parent = heading, text = "", role = "small", width = inside })
local buttons = UI.panel({ parent = menu, gap = sizes.gapSmall })
local resume = UI.button({ parent = buttons, text = "Keep playing", look = "primary", align = "center" })
UI.hostingCard({ parent = buttons })
local settings = UI.button({ parent = buttons, text = "Settings", align = "center" })
local mods = UI.button({ parent = buttons, text = "Mods", align = "center" })
local leave = UI.button({ parent = buttons, text = "Leave this game", align = "center" })
local keys = UI.label({ parent = menu, text = keyHelp(), role = "small", width = inside })

-- Leaving asks first, in the same window: one more click, or Stay to
-- go back to the buttons. With others playing, it says a host's
-- leaving ends the game for them too.
local confirm = UI.panel({ parent = menu, gap = sizes.gapSmall, visible = false })
local confirmText = UI.label({ parent = confirm, text = "", width = inside })
local confirmButtons = UI.panel({ parent = confirm, layout = "row", gap = sizes.gapSmall })
local stay = UI.button({ parent = confirmButtons, text = "Stay", look = "primary", align = "center" })
local leaveNow = UI.button({ parent = confirmButtons, text = "Leave", align = "center" })

local function leavingText(): string
    local others = #Players.all() - 1
    if others <= 0 then
        return "Leave this game?"
    end
    local people = if others == 1 then "the other player" else `the {others} other players`
    return `Leave this game? If you're hosting it, it ends for {people} too.`
end

local function showConfirm(isShown: boolean)
    confirm.visible = isShown
    buttons.visible = not isShown
    if isShown then
        confirmText.text = leavingText()
        stay:focus()
    else
        resume:focus()
    end
end

-- "This server lets you fly through walls (noclip: N) and turn off
-- damage (god: /god).": the freedoms you may use here, each with its
-- key, or the chat command for one without a key
-- (client/freedoms.luau has the keys).
local function howToUse(name: string): string
    local action = Input.getAction(name)
    local key = if action then action.keyText else nil
    if key then
        return `{name}: {key}`
    end
    return if name == "noclip" or name == "god" then `{name}: /{name}` else name
end

local function whatYouMay(): string
    local allowed: { string } = {}
    for _, freedom in Freedoms.all() do
        if freedom.allowed then
            table.insert(allowed, `{freedom.title} ({howToUse(freedom.name)})`)
        end
    end
    if #allowed == 0 then
        return ""
    end
    local last = table.remove(allowed)
    local list = if #allowed > 0 then `{table.concat(allowed, ", ")} and {last}` else last
    return `This server lets you {list}.`
end

local function setOpen(isOpen: boolean)
    Messages.post("base:hud_covered", { by = "pause_menu", covered = isOpen })
    menu.visible = isOpen
    shade.visible = isOpen
    showConfirm(false)
    if isOpen then
        playing.text = whatIsPlaying()
        playing.visible = playing.text ~= ""
        freedomsLine.text = whatYouMay()
        freedomsLine.visible = freedomsLine.text ~= ""
        keys.text = keyHelp()
        keys.visible = keys.text ~= ""
        resume:focus()
    end
end

Events.InputDeviceChanged:connect(function()
    keys.text = keyHelp()
    keys.visible = keys.text ~= ""
end)

-- ============================================================
-- 2. Letting others join
-- ============================================================
-- Under Keep playing sits UI.hostingCard, the game's own card about
-- letting others join, which the game fills in. In a game you're
-- playing alone it's a Let others join button: the game asks
-- whether to list it, a password, and how good voices sound, then
-- opens the game you're in to others, with everything you built
-- still there. While others can join, it shows what friends type
-- on your network and over the internet, with Copy buttons, and
-- Stop letting people join (everyone here stays). In a game you
-- joined, it's empty and hidden.
--
-- The game fills it in, not this mod, so no mod ever sees this
-- computer's address, and no mod can let people in without the
-- player choosing it. All a menu decides is where it goes.

-- ============================================================
-- 3. Settings
-- ============================================================
-- The game's own settings window. Opening it takes a click on
-- this mod's own button, so we open it right here; base/settings
-- tells us when it opens and closes. While it's open, Escape is
-- its to handle, so we leave it alone.

local isSettingsOpen = false

settings.pressed:connect(function()
    UI.openSettings()
end)
Messages.listen("settings:opened", function()
    isSettingsOpen = true
    setOpen(false)
end)
Messages.listen("settings:closed", function()
    isSettingsOpen = false
    setOpen(true)
end)

-- ============================================================
-- 4. Mods
-- ============================================================
-- The game's own Mods window: every mod in this game, what it
-- does, where its files are, and Make a new mod, for one of your
-- own. It reads and makes files, which no mod may do, so it
-- belongs to the game; we only ask for it, right after the press. The
-- pause menu closes, so closing that window takes you back to
-- the game.

mods.pressed:connect(function()
    setOpen(false)
    UI.openMods()
end)

-- ============================================================
-- 5. Opening and closing
-- ============================================================
-- While you're typing in chat, Escape closes the chat instead.
-- B, the menus' back key, closes it too (backPressed). Escape is
-- the back key as well, but backPressed leaves it to "pause", so
-- one press never opens the menu and closes it again.
--
-- Other windows can use an Escape press themselves (the spawn
-- menu clears its search or closes): they post "base:escape_taken"
-- on that press, and the menu stays shut. Messages arrive after
-- every key of the same moment and before Update, so the press is
-- answered in Update, once any window has had its say. The claim
-- is for that one press, so a window that's gone can never keep
-- the menu from opening.

local isChatOpen = false
Messages.listen("chat:opened", function()
    isChatOpen = true
end)
Messages.listen("chat:closed", function()
    isChatOpen = false
end)

local isPausePressed = false
local pause = Input.action("pause")
pause.pressed:connect(function()
    isPausePressed = not isSettingsOpen and not isChatOpen
end)
Messages.listen("base:escape_taken", function()
    isPausePressed = false
end)
Events.Update:connect(function()
    if isPausePressed then
        isPausePressed = false
        setOpen(not menu.visible)
    end
end)

menu.backPressed:connect(function()
    if confirm.visible then
        showConfirm(false)
    else
        setOpen(false)
    end
end)

resume.pressed:connect(function()
    setOpen(false)
end)

leave.pressed:connect(function()
    showConfirm(true)
end)

stay.pressed:connect(function()
    showConfirm(false)
end)

leaveNow.pressed:connect(function()
    Session.leave()
end)
