--!strict

-- ============================================================
-- Admin: the card while you spectate
-- ============================================================
-- Shown at the bottom of an admin's screen while they watch
-- someone (the server sets "admin:spectating" on them, a value
-- only their own game is sent):
--
--             Watching Bea, through her eyes
--     Right next · Left back · Space behind her · Down free
--       camera · Backspace stop · only admins hear you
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

type Key = { name: string, key: KeyName, label: string, action: string, help: string }

local KEYS: { Key } = table.freeze({
    {
        name = "admin_spectate_next",
        key = "Right",
        label = Translations.text("Spectate: next player"),
        action = "next",
        help = Translations.text("next"),
    },
    {
        name = "admin_spectate_previous",
        key = "Left",
        label = Translations.text("Spectate: previous player"),
        action = "previous",
        help = Translations.text("previous"),
    },
    {
        name = "admin_spectate_free",
        key = "Down",
        label = Translations.text("Spectate: free camera"),
        action = "free",
        help = Translations.text("free camera"),
    },
    {
        name = "admin_spectate_stop",
        key = "Backspace",
        label = Translations.text("Stop spectating"),
        action = "stop",
        help = Translations.text("stop"),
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

local function showHelp()
    local parts = {}
    for _, key in KEYS do
        table.insert(parts, `{Input.action(key.name).keyText or key.key} {key.help}`)
    end
    local watched = LocalPlayer:isValid() and LocalPlayer.watching
    if watched then
        local view = if isBehind then Translations.text("eyes") else Translations.text("behind")
        table.insert(parts, 3, `{Input.action(VIEW_KEY.name).keyText or VIEW_KEY.key} {view}`)
    end
    help.text = Translations.text("{keys} · only admins hear you", { keys = table.concat(parts, " · ") })
    help.visible = Accessibility.current().hints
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
    Events.SettingsClosed:connect(showHelp)
    Events.InputDeviceChanged:connect(showHelp)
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

Events.Update:connect(function()
    if not isAdminSpectating() then
        stopShowingBehind()
        card.visible = false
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
end)
