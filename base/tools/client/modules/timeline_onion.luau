--!strict

-- ============================================================
-- The tool gun: Timeline's onion skin
-- ============================================================
-- While Timeline is out and paused, the thing you last keyed or aimed
-- an edit at shows a see-through ghost where it is at the key before
-- the playhead, in warm orange, and at the key after, in cool blue,
-- so you can see where it's coming from and going to as you pose it.
-- A ragdoll's ghost has every bone where its key put it
-- (ModelPreview:setBones). O shows them for every thing instead, up
-- to 12, and again for just the one: each ghost is a whole model
-- drawn every frame, so one thing's worth is the lighter default.
--
-- Only you see them: they're previews on your own game, made from a
-- value only you can see, "timelineOnion"
-- (server/modules/timelines.luau). Each thing there has its model and
-- its key before and after, each a place (six numbers: where, then
-- how it's turned) and the same for each bone. The ghosts are made
-- again only when that value changes.
-- ============================================================

local ToolGunFrames = require("./tool_gun_frames")

local SEE_THROUGH = 0.6
local BEFORE: Color = { r = 1, g = 0.5, b = 0.15, a = 0.45 }
local AFTER: Color = { r = 0.25, g = 0.6, b = 1, a = 0.45 }

local ghosts: { ModelPreview } = {}
local isStale = true
local isShowingAll = false

local function clear()
    for _, ghost in ghosts do
        if ghost:isValid() then
            ghost:destroy()
        end
    end
    ghosts = {}
end

local function placeOf(numbers: any): BonePlace?
    if type(numbers) ~= "table" or #numbers < 6 then
        return nil
    end
    for index = 1, 6 do
        if type(numbers[index]) ~= "number" then
            return nil
        end
    end
    return {
        position = vector.create(numbers[1], numbers[2], numbers[3]),
        rotation = vector.create(numbers[4], numbers[5], numbers[6]),
    }
end

local function bonesOf(key: any): { [string]: BonePlace }
    local bones: { [string]: BonePlace } = {}
    if type(key.bones) ~= "table" then
        return bones
    end
    for name, numbers in key.bones do
        local place = placeOf(numbers)
        if type(name) == "string" and place then
            bones[name] = place
        end
    end
    return bones
end

-- One ghost of `model` as `key` had it. A model this game can't show
-- just gets no ghost.
local function makeGhost(model: string, key: any, color: Color)
    local place = if type(key) == "table" then placeOf(key.place) else nil
    if not place then
        return
    end
    local made, ghost = pcall(Models.preview, model, place.position, { rotation = place.rotation })
    if not made then
        return
    end
    ghost.seeThrough = SEE_THROUGH
    ghost.color = color
    local bones = bonesOf(key)
    if next(bones) then
        pcall(ghost.setBones, ghost, bones)
    end
    table.insert(ghosts, ghost)
end

local function makeAll()
    local rows = LocalPlayer:getValue("timelineOnion", {} :: { JsonValue }) :: any
    if type(rows) ~= "table" then
        return
    end
    for _, row in rows do
        local isWanted = isShowingAll or (type(row) == "table" and row.focus == true)
        if isWanted and type(row) == "table" and type(row.model) == "string" then
            makeGhost(row.model, row.before, BEFORE)
            makeGhost(row.model, row.after, AFTER)
        end
    end
end

local function isPlaying(): boolean
    local timeline = LocalPlayer:getValue("timeline", {} :: { [string]: JsonValue }) :: any
    return type(timeline) == "table" and timeline.playing == true
end

-- `isOut` comes from client/tools.luau: true while the tool gun is
-- out with Timeline picked.
local function start(isOut: () -> boolean)
    local options: InputActionOptions = {
        keys = { "O" },
        title = "Timeline: onion skin for every thing, or just the one",
        category = "Tool gun",
    }
    Input.action("timeline_onion", options).pressed:connect(function()
        if isOut() then
            isShowingAll = not isShowingAll
            isStale = true
        end
    end)
    -- LocalPlayer is there once you've spawned, and stays the same
    -- player after, so this listens on the first spawn only.
    local isListening = false
    Events.LocalPlayerSpawned:connect(function()
        if isListening then
            return
        end
        isListening = true
        LocalPlayer.valueChanged:connect(function(key)
            if key == "timelineOnion" or key == "timeline" then
                isStale = true
            end
        end)
    end)
    local wasShown = false
    local function everyFrame()
        local isShown = isOut() and not isPlaying()
        if isShown == wasShown and not (isShown and isStale) then
            return
        end
        clear()
        if isShown then
            makeAll()
        end
        wasShown = isShown
        isStale = false
    end
    ToolGunFrames.whileOut(function()
        return Events.Update:connect(everyFrame)
    end)
end

return table.freeze({ start = start })
