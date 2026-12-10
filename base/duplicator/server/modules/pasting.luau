--!strict

-- ============================================================
-- The duplicator: pasting, a few things each tick
-- ============================================================
-- A paste goes into a queue and is put down a few things each tick
-- (pasteSpeed, 20 to start with), shared by everyone pasting, so even a
-- 500-thing build never holds up the server. Your game shows how far
-- it's got. One at a time:
--
--   1. Each thing is brought back on its own (Entities.restore with one
--      thing in it), frozen, so nothing can knock it while the rest
--      comes. As yours, so the server's spawn rules
--      (Events.SpawnRequested) hear about each one and may leave some
--      out, like past a prop limit.
--   2. Once they're all down, the joints go on (Physics.restoreJoint),
--      then the attachments.
--   3. Then each thing is frozen or not, as you chose, and the whole
--      paste is one step on your undo list.
--
-- If anything goes wrong on the way, everything it made is taken away.
--
-- Things that shared a collision group in the copy share one in the
-- paste, but a new one, so the paste doesn't pass through the build it
-- was copied from.
-- ============================================================

local Copying = require("./copying")
local Shared = require("../../shared/duplicator")

type Copy = Copying.Copy

export type Paste = {
    player: ServerPlayer,
    copy: Copy,
    position: vector,
    rotation: vector,
    frozen: number, -- 1 as copied, 2 frozen, 3 unfrozen
    values: boolean | { string },
    quiet: boolean?, -- no progress or toast, unless something was left out
    onDone: (({ ServerEntity }) -> ())?, -- what it made, once it's all down
}

type Job = Paste & {
    id: number,
    nextThing: number,
    made: { [number]: ServerEntity },
    madeList: { ServerEntity },
    skipped: number,
    groups: { [string]: string },
    toldAt: number,
}

local TELL_EVERY = 0.2 -- seconds between progress messages

local queue: { Job } = {}
-- Pastes are worked on, each tick, only while there are any.
local followQueue: () -> ()
local pastes = 0
local speed = 20

-- ============================================================
-- 1. Each thing on its own
-- ============================================================

local function oneThing(copy: Copy, index: number): SavedEntities
    local record = table.clone(copy.saved.entities[index]) :: any
    record.frozen = true
    record.velocity = nil
    record.spin = nil
    return {
        format = copy.saved.format,
        version = copy.saved.version,
        origin = copy.saved.origin,
        entities = { record },
    }
end

-- A shared collision group gets a name of this paste's own.
local function regroup(job: Job, thing: ServerEntity)
    local group = thing.collisionGroup
    if not group then
        return
    end
    local fresh = job.groups[group] or `dup{job.id}_{group}`
    job.groups[group] = fresh
    thing.collisionGroup = fresh
end

local function tell(job: Job, share: number, done: boolean)
    if job.player:isValid() and not job.quiet then
        Net.sendTo(Shared.Progress, job.player, { label = "Pasting", share = share, done = done })
    end
end

local function takeAway(job: Job)
    for _, thing in job.madeList do
        if thing:isValid() then
            thing:destroy()
        end
    end
    job.madeList = {}
end

local function fail(job: Job, why: string)
    takeAway(job)
    tell(job, 1, true)
    if job.player:isValid() then
        Toasts.show(`That couldn't be pasted: {why}`, { to = job.player, key = "duplicator" })
    end
end

-- Puts down the next thing. Gives back false once the paste failed.
local function putDownNext(job: Job): boolean
    local index = job.nextThing
    job.nextThing += 1
    local result = Entities.restore(oneThing(job.copy, index), {
        position = job.position,
        rotation = job.rotation,
        owner = job.player,
        values = job.values,
        skipMissing = true,
    })
    if result.problem then
        fail(job, result.problem)
        return false
    end
    local thing = result.entities[1]
    if not thing then
        job.skipped += 1
        return true
    end
    job.made[index] = thing
    table.insert(job.madeList, thing)
    regroup(job, thing)
    return true
end

-- ============================================================
-- 2. Joints and attachments
-- ============================================================
-- A save keeps a joint's pivot and axis from the copy's origin, and
-- Physics.restoreJoint wants them in the first thing's own space: the
-- pivot is turned and moved as the paste was, then read from the first
-- thing's side.

local function listOf(point: vector): { number }
    return { point.x, point.y, point.z }
end

local function jointFor(job: Job, joint: SavedJoint, first: ServerEntity): SavedJoint
    local record = table.clone(joint) :: any
    record.first = 1
    record.second = 2
    record.over = nil
    if joint.point then
        local world = job.position + Rotation.apply(job.rotation, Copying.vectorOf(joint.point))
        record.point = listOf(first:toLocal(world))
    end
    if joint.axis then
        record.axis = listOf(first:toLocalDirection(Rotation.apply(job.rotation, Copying.vectorOf(joint.axis))))
    end
    return record
end

-- Gives back how many joints went on.
local function joinUp(job: Job): number
    local joined = 0
    local joints: { SavedJoint } = job.copy.saved.joints or {}
    for _, joint in joints do
        local first, second = job.made[joint.first], job.made[joint.second]
        if first and second and pcall(Physics.restoreJoint, first, second, jointFor(job, joint, first)) then
            joined += 1
        end
    end
    local attachments: { SavedAttachment } = job.copy.saved.attachments or {}
    for _, hanging in attachments do
        local thing, target = job.made[hanging.thing], job.made[hanging.target]
        if thing and target then
            thing:attachTo(target, {
                offset = Copying.vectorOf(hanging.offset),
                rotation = Copying.vectorOf(hanging.rotation),
                scale = hanging.scale,
                collide = hanging.collide,
            })
        end
    end
    return joined
end

-- ============================================================
-- 3. Finishing
-- ============================================================

local function settle(job: Job)
    for index, thing in job.made do
        local record = job.copy.saved.entities[index]
        local frozen = if job.frozen == 2 then true elseif job.frozen == 3 then false else record.frozen == true
        thing.frozen = frozen
    end
end

-- "1 thing wasn't allowed here." or "3 things weren't allowed here."
local function leftOut(count: number): string
    if count == 1 then
        return " 1 thing wasn't allowed here."
    end
    return ` {count} things weren't allowed here.`
end

local function finish(job: Job)
    local joined = joinUp(job)
    settle(job)
    tell(job, 1, true)
    local made = job.madeList
    local title = if job.copy.name ~= "" then job.copy.name else "Paste"
    local said = if #made == 0 then "Nothing was pasted." else `Pasted {Copying.describe(#made, joined)}.`
    if not job.quiet or job.skipped > 0 then
        Toasts.show(said .. (if job.skipped > 0 then leftOut(job.skipped) else ""), { to = job.player, key = "duplicator" })
    end
    if job.onDone then
        job.onDone(made)
    end
    if #made == 0 then
        return
    end
    local player = job.player
    Undo.add(player, {
        text = title,
        entities = made,
        undo = function()
            for _, thing in made do
                if thing:isValid() and thing:allows(player) then
                    thing:destroy()
                end
            end
        end,
    })
end

-- ============================================================
-- 4. The queue
-- ============================================================

-- Works on one paste for up to `budget` things. Gives back how many
-- it used, and whether that paste is over.
local function work(job: Job, budget: number): (number, boolean)
    if not job.player:isValid() then
        takeAway(job)
        return 0, true
    end
    local total = #job.copy.saved.entities
    local used = 0
    while used < budget and job.nextThing <= total do
        used += 1
        if not putDownNext(job) then
            return used, true
        end
    end
    if job.nextThing > total then
        finish(job)
        return used, true
    end
    local now = Timers.now()
    if now - job.toldAt >= TELL_EVERY then
        job.toldAt = now
        tell(job, (job.nextThing - 1) / total, false)
    end
    return used, false
end

-- A file can hold anything, so a paste that breaks part way is taken
-- away rather than left half made.
local function tryWork(job: Job, budget: number): (number, boolean)
    local isFine, used, isOver = pcall(work, job, budget)
    if isFine then
        return used, isOver
    end
    Log.warn(`duplicator: a paste broke part way: {used}`)
    fail(job, "something in it is broken.")
    return budget, true
end

local tickListener: Connection? = nil

local function everyTick()
    local budget = speed
    while budget > 0 and #queue > 0 do
        local used, isOver = tryWork(queue[1], budget)
        budget -= used
        if isOver then
            table.remove(queue, 1)
        end
    end
    if #queue == 0 and tickListener then
        tickListener:disconnect()
        tickListener = nil
    end
end

function followQueue()
    if not tickListener then
        tickListener = Events.FixedUpdate:connect(everyTick)
    end
end

local function isPasting(player: ServerPlayer): boolean
    for _, job in queue do
        if job.player == player then
            return true
        end
    end
    return false
end

local function start(paste: Paste)
    pastes += 1
    local job: Job = table.clone(paste) :: any
    job.id = pastes
    job.nextThing = 1
    job.made = {}
    job.madeList = {}
    job.skipped = 0
    job.groups = {}
    job.toldAt = -math.huge
    table.insert(queue, job)
    followQueue()
end

local function setSpeed(thingsATick: number)
    speed = math.max(1, math.floor(thingsATick))
end

return table.freeze({ start = start, isPasting = isPasting, setSpeed = setSpeed })
