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

local isBehind = false
local hasKeys = false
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

-- Under whom you watch: that the living can't hear you.
local function showHelp()
    help.text = Translations.text("Only admins hear you")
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
            showHelp()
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
    showHelp()
    card.visible = true
end

-- Frames only while you spectate as an admin: the server sets
-- CARD_VALUE on you as you start and takes it away as you stop. The
-- first frame after it's gone hides the card and stops them.
local frameListener: Connection? = nil

local function everyFrame()
    if not isAdminSpectating() then
        stopShowingBehind()
        card.visible = false
        if frameListener then
            frameListener:disconnect()
            frameListener = nil
        end
        return
    end
    addKeys()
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
