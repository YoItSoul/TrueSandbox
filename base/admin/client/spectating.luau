--!strict

-- ============================================================
-- Admin: the card while you spectate
-- ============================================================
-- Shown at the bottom of an admin's screen while they watch
-- someone (the server sets "admin:spectating" on them, a value
-- only their own game is sent):
--
--             Watching Bea, through her eyes
--                 Only admins hear you
--   [Backspace] Stop  [<] [>] Switch  [v] Free camera  [Space] Eyes or behind
--
-- The keys are drawn as the player has them (<key=...>), since this
-- card is a mode you're in, and there's no other way out of it on
-- screen. While you watch, Base's HUD hides your own health and ammo
-- (nothing can hurt you, and the view is someone else's): this file
-- tells it with "base:hud_covered", and again once you've stopped.
--
-- The engine already puts the camera in the watched player's eyes
-- (LocalPlayer.watching says whom). "From behind" is this file: a
-- camera rig on the "tool" layer that follows them and turns as they
-- turn, the way Traitor's dead watch the living. The engine moves it
-- every frame; this file only makes it, points it, and destroys it. The keys only ask the
-- server; it decides whom you may watch, so this game never needs
-- to know who else is spectating.
-- ============================================================

local Shared = require("../shared/spectating")

local CARD_VALUE = "admin:spectating"
local BEHIND = table.freeze({
    layer = "tool",
    offset = vector.create(0, 1.3, 0),
    distance = 3.3,
    pitch = -12,
    turnWith = "target",
    smoothSeconds = 0.25,
    collide = true,
} :: CameraRigOptions)
local CATEGORY = "Admin"

type Key = { name: string, key: KeyName, label: string, action: string }

local KEYS: { Key } = table.freeze({
    {
        name = "admin_spectate_next",
        key = "Right",
        label = Translations.text("Spectate: next player"),
        action = "next",
    },
    {
        name = "admin_spectate_previous",
        key = "Left",
        label = Translations.text("Spectate: previous player"),
        action = "previous",
    },
    {
        name = "admin_spectate_free",
        key = "Down",
        label = Translations.text("Spectate: free camera"),
        action = "free",
    },
    {
        name = "admin_spectate_stop",
        key = "Backspace",
        label = Translations.text("Stop spectating"),
        action = "stop",
    },
} :: { Key })
local VIEW_KEY: { name: string, key: KeyName, label: string } =
    { name = "admin_spectate_view", key = "Space", label = Translations.text("Spectate: eyes or behind") }

local card = UI.panel({
    anchor = "bottom_center",
    offset = { x = 0, y = -32 },
    box = "card",
    gap = 2,
    clickThrough = true,
    visible = false,
})
local caption = UI.label({ parent = card, text = "", align = "center" })
local help = UI.label({ parent = card, text = "", role = "small", align = "center" })
local keyLine = UI.label({ parent = card, text = "", role = "small", align = "center", rich = true })

local isBehind = false
local hasKeys = false
local isCoveringHud = false
local behind: CameraRig? = nil

local function isAdminSpectating(): boolean
    return LocalPlayer:isValid()
        and LocalPlayer.isSpectating
        and LocalPlayer:getValue(CARD_VALUE) == true
end

-- ============================================================
-- 1. Keys, added the first time you spectate
-- ============================================================
-- So players who never spectate don't see them in their settings.

local function keyFor(action: string, words: string): string
    return `<key={action}> {UI.escape(Translations.text(words))}`
end

-- Under whom you watch: that the living can't hear you, and the keys.
-- Free camera and the view only do something while you watch someone.
local function showHelp(isWatching: boolean)
    help.text = Translations.text("Only admins hear you")
    local keys = {
        keyFor("admin_spectate_stop", "Stop"),
        `<key=admin_spectate_previous> {keyFor("admin_spectate_next", "Switch")}`,
    }
    if isWatching then
        table.insert(keys, keyFor("admin_spectate_free", "Free camera"))
        table.insert(keys, keyFor(VIEW_KEY.name, "Eyes or behind"))
    end
    keyLine.text = table.concat(keys, "   ")
end

local function coverHud(isCovering: boolean)
    if isCoveringHud ~= isCovering then
        isCoveringHud = isCovering
        Messages.post("base:hud_covered", { by = "admin_spectating", covered = isCovering })
    end
end

local function addKeys()
    if hasKeys then
        return
    end
    hasKeys = true
    for _, key in KEYS do
        local action =
            Input.action(key.name, { keys = { key.key }, title = key.label, category = CATEGORY })
        action.pressed:connect(function()
            if isAdminSpectating() then
                Net.send(Shared.Request, { action = key.action, matchId = "" })
            end
        end)
    end
    local view = Input.action(VIEW_KEY.name, {
        keys = { VIEW_KEY.key },
        title = VIEW_KEY.label,
        category = CATEGORY,
    })
    view.pressed:connect(function()
        if isAdminSpectating() and LocalPlayer.watching then
            isBehind = not isBehind
        end
    end)
end

-- ============================================================
-- 2. Every frame: the card, and the view from behind
-- ============================================================

local function stopShowingBehind()
    if behind then
        behind:destroy()
        behind = nil
    end
end

local function showBehind(target: Player)
    if not behind then
        behind = Cameras.rig(BEHIND)
    end
    local rig = behind :: CameraRig
    if rig.follow ~= target then
        rig.follow = target
    end
end

-- The words only change when whom you watch or the view does, so
-- they're only made then.
local shownWatchedId = ""
local shownBehind = false

local function showCaption(watched: Player?)
    caption.text = if watched
        then Translations.text(
            if isBehind then "Watching {name}, from behind" else "Watching {name}, through their eyes",
            { name = watched.shownName }
        )
        else Translations.text("Free camera")
    showHelp(watched ~= nil)
    card.visible = true
end

-- Frames only while you spectate as an admin: the server sets
-- CARD_VALUE on you as you start and takes it away as you stop. The
-- value can land a frame before or after the game's own spectating
-- does, so the HUD is covered only once you're really spectating,
-- and uncovered once you've really stopped. The first frame after
-- the value's gone hides the card. Then the frames wait for the
-- spectating to end, at most STOP_WAIT_SECONDS: you may still be
-- spectating for another reason, like a dead admin watching in
-- Traitor, and Base's HUD comes back by itself when you spawn.
local STOP_WAIT_SECONDS = 1
local frameListener: Connection? = nil
local stoppingFor = 0

local function stopped(seconds: number)
    stopShowingBehind()
    card.visible = false
    stoppingFor += seconds
    local isStillSpectating = LocalPlayer:isValid() and LocalPlayer.isSpectating
    if isStillSpectating and stoppingFor < STOP_WAIT_SECONDS then
        return
    end
    stoppingFor = 0
    coverHud(false)
    if frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function everyFrame(seconds: number)
    if not isAdminSpectating() then
        stopped(seconds)
        return
    end
    stoppingFor = 0
    addKeys()
    if LocalPlayer.isSpectating then
        coverHud(true)
    end
    local watched = LocalPlayer.watching
    if watched and isBehind then
        showBehind(watched)
    else
        stopShowingBehind()
    end
    local watchedId = if watched then watched.matchId else ""
    if watchedId ~= shownWatchedId or isBehind ~= shownBehind or not card.visible then
        shownWatchedId = watchedId
        shownBehind = isBehind
        showCaption(watched)
    end
end

local function followCard()
    if isAdminSpectating() and not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
end

-- Your player only exists once you spawn, so we start listening then.
local isListening = false
local function listenToCard()
    if LocalPlayer:isValid() and not isListening then
        isListening = true
        LocalPlayer.valueChanged:connect(function(key: string)
            if key == CARD_VALUE then
                followCard()
            end
        end)
    end
    followCard()
end
Events.LocalPlayerSpawned:connect(listenToCard)
-- Joining, or this mod reloading, while already spectating.
listenToCard()
