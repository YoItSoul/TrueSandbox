--!strict

-- A guard at a post. It watches the way in and shoots at players it sees. One it hears or loses
-- sight of, it goes after, and when it gives up it walks back to its post. A new guard takes
-- the post 10 seconds after it dies.
local POST = vector.create(1.5, 0, -3)
local WAY_IN = vector.create(1.5, 1.6, 3)
local EYE_HEIGHT = vector.create(0, 1.6, 0)

Characters.setRelation("guards", "players", "enemy")

local function newGuard(): Character
    local guard = Characters.spawn(POST, { name = "Guard" })
    guard.side = "guards"
    guard.sightRange = 30
    guard.memorySeconds = 8
    guard:equip(guard:giveWeapon("basic_weapons:pistol_basic"))
    guard:lookAt(WAY_IN)
    return guard
end

local guard = newGuard()
local target: (ServerPlayer | Character)? = nil
local aimedAt: (ServerPlayer | Character)? = nil

-- It noticed someone: it saw them, heard them, or a squad mate told it.
Events.CharacterNoticed:connect(function(notice)
    if notice.character ~= guard then
        return
    end
    target = notice.target
    guard:lookAt(notice.position + EYE_HEIGHT)
    if not guard:canSee(notice.target) then
        guard:moveTo(notice.position, { run = true })
    end
end)

-- A few times a second: aim at the target while it's in sight, and fire once the guard has had
-- a check's time to turn. The pistol fires as the trigger goes down, so it goes up in between.
Timers.every(0.3, function()
    local current = target
    local inSight = current ~= nil and guard:isValid() and guard.isAlive and current.isAlive and guard:canSee(current)
    if inSight and current then
        guard:lookAt(current.eyePosition)
    end
    if guard:isValid() then
        guard.triggerDown = inSight and current == aimedAt and not guard.triggerDown
    end
    aimedAt = if inSight then current else nil
end)

-- It forgot them: back to the post, looking where it walks.
Events.CharacterLostTrack:connect(function(lost)
    if lost.character == guard and lost.target == target then
        target = nil
        guard:lookAt(nil)
        guard:moveTo(POST)
    end
end)

-- Back at the post with no one to chase: watch the way in again.
Events.CharacterArrived:connect(function(character)
    if character == guard and target == nil then
        guard:lookAt(WAY_IN)
    end
end)

Events.CharacterDied:connect(function(character)
    if character == guard then
        target = nil
        Timers.after(10, function()
            guard = newGuard()
        end)
    end
end)
