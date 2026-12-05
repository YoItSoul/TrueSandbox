--!strict

-- ============================================================
-- The tool gun: Paste's ghost
-- ============================================================
-- After you choose Duplicate for some things, the server sends what
-- the copy is made of (server/modules/duplicating.luau). While the
-- tool gun is out with Paste picked, this shows the copy as one
-- see-through ghost (Models.previewGroup) standing where you aim,
-- the way a click would put it down. A right click puts the copy
-- away, and the server sends an empty copy, which takes the ghost
-- away too.
-- ============================================================

local Shared = require("../../shared/tools")

local SEE_THROUGH = 0.55
local REACH = 40 -- meters, the tool gun's reach to start with

local parts: { ModelPreviewPart } = {}
local ghost: ModelPreview? = nil

local function hideGhost()
    local shown = ghost
    if shown then
        shown:destroy()
        ghost = nil
    end
end

local function whereAimed(): vector?
    if not LocalPlayer:isValid() then
        return nil
    end
    local hit = Physics.raycast(LocalPlayer.eyePosition, LocalPlayer.lookDirection, { range = REACH, ignore = { LocalPlayer } })
    return if hit then hit.point else nil
end

local function showGhost(at: vector)
    local shown = ghost
    if shown then
        shown.position = at
        return
    end
    local isMade, made = pcall(Models.previewGroup, parts, at, nil)
    if isMade then
        made.seeThrough = SEE_THROUGH
        ghost = made
    end
end

-- `isActive` comes from client/tools.luau: true while the tool gun
-- is out with Paste picked.
local function start(isActive: () -> boolean)
    Net.listen(Shared.PasteGhost, function(copy)
        hideGhost()
        parts = {}
        for index, model in copy.models do
            table.insert(parts, { model = model, offset = copy.offsets[index], rotation = copy.rotations[index] })
        end
    end)
    Events.Update:connect(function()
        local at = if #parts > 0 and isActive() then whereAimed() else nil
        if at then
            showGhost(at)
        else
            hideGhost()
        end
    end)
end

return table.freeze({ start = start })
