--!strict

-- ============================================================
-- The tool gun: undoing Pose's steps
-- ============================================================
-- Before each change Pose makes (server/modules/posing.luau), we
-- note how the body was: where it is, which way it faces, its
-- pose, and which bones are frozen. The entry on the player's undo
-- list puts all of that back, so Z takes back a turn, a mirror, or
-- a whole pose alike.
--
-- A change that fails isn't listed: setPose refuses a bad pose
-- before it moves anything, so there's nothing to take back.
-- ============================================================

type Before = {
    position: vector,
    rotation: vector,
    pose: Pose,
    frozen: { [string]: boolean },
}

local MOST_TEXT = 80 -- letters the undo list keeps of an entry's text

local function noteOf(ragdoll: ServerEntity): Before
    local frozen = {}
    for _, bone in ragdoll.bones do
        frozen[bone.name] = bone.frozen
    end
    return {
        position = ragdoll.position,
        rotation = ragdoll.rotation,
        pose = ragdoll:getPose() or {},
        frozen = frozen,
    }
end

local function putBack(ragdoll: ServerEntity, before: Before)
    ragdoll.position = before.position
    ragdoll.rotation = before.rotation
    ragdoll:setPose(before.pose)
    for _, bone in ragdoll.bones do
        bone.frozen = before.frozen[bone.name] == true
    end
end

-- Makes the change, and if it worked, lists it as "Pose: <text>".
-- The entry names the ragdoll, so once it's gone the undo list
-- skips the entry.
local function undoable(player: ServerPlayer, ragdoll: ServerEntity, text: string, change: () -> ())
    local before = noteOf(ragdoll)
    if not pcall(change) then
        return
    end
    Undo.add(player, {
        text = string.sub(`Pose: {text}`, 1, MOST_TEXT),
        entities = { ragdoll },
        undo = function()
            if ragdoll:isValid() then
                putBack(ragdoll, before)
            end
        end,
    })
end

return table.freeze({ undoable = undoable })
