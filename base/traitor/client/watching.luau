--!strict

-- ============================================================
-- Traitor: watching while you're dead
-- ============================================================
-- Once you die in a round (or while it gets ready), the camera
-- follows a living player from behind: a camera rig on the "scene"
-- layer, which the engine moves every frame, so nothing here runs
-- per frame to move it. Space
-- (change it in the settings window) moves on to the next one. When
-- you come back, the rig is destroyed and the camera is yours again. The line
-- saying who you watch drops the key help with hints off, and shows
-- "Player 3" in streamer mode (both in the game's settings).

local Shared = require("../shared/traitor")

-- Behind and a little above whoever you watch, turning as they turn.
local BEHIND = table.freeze({
    layer = "scene",
    offset = vector.create(0, 1.3, 0),
    distance = 3.3,
    pitch = -12,
    turnWith = "target",
    smoothSeconds = 0.25,
    collide = true,
} :: CameraRigOptions)

local nextAction = Input.action("traitor_watch_next", { keys = { "Space" }, title = "Watch the next player", category = "Traitor" })
-- A light card at the bottom: who you watch, and under it in smaller
-- grey text the key that moves on (the one set in the settings).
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

-- The key changes in the settings window, or when the player picks
-- up the other device, so the help is worked out then, not every
-- frame (see below).
local function showHelp()
    local hints = Accessibility.current().hints
    help.visible = hints
    help.text = `{Input.action("traitor_watch_next").keyText or "Space"} for the next player`
end

showHelp()

local phase = Shared.WAITING
local watched: string? = nil
local behind: CameraRig? = nil

Net.listen(Shared.Round, function(data)
    phase = data.phase
end)

local function living(): { Player }
    local list: { Player } = {}
    for _, player in Players.all() do
        local isSelf = LocalPlayer:isValid() and player.matchId == LocalPlayer.matchId
        if player.isAlive and not isSelf then
            table.insert(list, player)
        end
    end
    table.sort(list, function(first: Player, second: Player)
        return first.name < second.name
    end)
    return list
end

local function moveOn()
    local list = living()
    if #list == 0 then
        watched = nil
        return
    end
    local index = 0
    for at, player in list do
        if player.matchId == watched then
            index = at
        end
    end
    watched = list[index % #list + 1].matchId
end

nextAction.pressed:connect(function()
    if behind then
        moveOn()
    end
end)

local function stopWatching()
    if behind then
        behind:destroy()
        behind = nil
        card.visible = false
    end
end

-- Only who you watch changes the rig: the engine eases the camera
-- over to them.
local function watch(target: Player)
    if not behind then
        behind = Cameras.rig(BEHIND)
    end
    local rig = behind :: CameraRig
    if rig.follow ~= target then
        rig.follow = target
        caption.text = `Watching {target.shownName}`
    end
    card.visible = true
end

Events.InputDeviceChanged:connect(showHelp)

-- Streamer mode can change in the settings window: say the name again
-- the way it shows now.
Events.SettingsClosed:connect(function()
    showHelp()
    local target = if behind and watched then Players.get(watched) else nil
    if target then
        caption.text = `Watching {target.shownName}`
    end
end)

Events.Update:connect(function()
    local isDead = LocalPlayer:isValid() and not LocalPlayer.isAlive
    local isRound = phase == Shared.PREPARING or phase == Shared.PLAYING or phase == Shared.OVER
    if not isDead or not isRound then
        stopWatching()
        return
    end
    local target = if watched then Players.get(watched) else nil
    if not target or not target.isAlive then
        moveOn()
        target = if watched then Players.get(watched) else nil
    end
    if not target then
        stopWatching()
        return
    end
    watch(target)
end)
