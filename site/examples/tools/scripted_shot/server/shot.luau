--!strict

-- A four-second scene, made the way a player would make it with the
-- tool gun, but from code. Two mannequins face each other; at 2
-- seconds one waves with a smile while the other crosses its arms and
-- frowns, and at 4 the second one cheers. A film camera keyed at each
-- step drifts round them, and a camera path is loaded for a flight
-- past them.
--
-- Each step poses the bodies ("tools:pose"), sets their faces
-- ("tools:face"), and moves the camera, then keys all three on the
-- player's timeline at that time ("tools:timeline", action "key").
-- A message arrives a frame after it's posted, so the keys wait a
-- moment for the poses before them.

local left = Entities.spawn("bodies:open_mannequin", vector.create(-1, 0.05, -3), {
    ragdoll = true,
    frozen = true,
    rotation = vector.create(0, 90, 0),
})
local right = Entities.spawn("bodies:open_mannequin", vector.create(1, 0.05, -3), {
    ragdoll = true,
    frozen = true,
    rotation = vector.create(0, -90, 0),
})
local camera = Entities.spawn("tools:tool_camera", vector.create(2.6, 1.6, -0.6), {
    frozen = true,
    camera = { fieldOfView = 50 },
})

local function lookFrom(at: vector, toward: vector)
    camera.position = at
    local way = vector.normalize(toward - at)
    camera.rotation = vector.create(math.deg(math.asin(way.y)), math.deg(math.atan2(-way.x, -way.z)), 0)
end

type Moment = { seconds: number, left: { string }, right: { string }, cameraAt: vector }

-- Each moment: when, each body's pose and face, and where the camera is.
local MOMENTS: { Moment } = {
    { seconds = 0, left = { "Standing at ease", "Neutral" }, right = { "Standing at ease", "Neutral" }, cameraAt = vector.create(2.6, 1.6, -0.6) },
    { seconds = 2, left = { "Waving", "Smiling" }, right = { "Arms crossed", "Frowning" }, cameraAt = vector.create(0, 1.7, 0.4) },
    { seconds = 4, left = { "Hands on hips", "Grinning" }, right = { "Cheering", "Laughing" }, cameraAt = vector.create(-2.6, 1.5, -0.8) },
}

local function setUp(moment: Moment)
    Messages.post("tools:pose", { id = left.id, preset = moment.left[1] })
    Messages.post("tools:face", { id = left.id, preset = moment.left[2] })
    Messages.post("tools:pose", { id = right.id, preset = moment.right[1] })
    Messages.post("tools:face", { id = right.id, preset = moment.right[2] })
    lookFrom(moment.cameraAt, vector.create(0, 1.2, -3))
end

local function keyAll(player: ServerPlayer, seconds: number)
    for _, thing in { left, right, camera } do
        Messages.post("tools:timeline", { matchId = player.matchId, action = "key", id = thing.id, seconds = seconds })
    end
end

-- A flight for the camera: from behind the right one, past the
-- front, round to the left. Each point is a place and a way to look.
local PATH = {
    3, 1.8, -5, -1, -0.2, 0.6,
    0, 1.4, -0.5, 0, -0.1, -1,
    -3, 1.8, -5, 1, -0.2, 0.6,
}

local function film(player: ServerPlayer)
    player:equip(player:giveWeapon("tools:tool_gun"))
    for index, moment in MOMENTS do
        Timers.after(index * 0.5, function()
            setUp(moment)
        end)
        Timers.after(index * 0.5 + 0.25, function()
            keyAll(player, moment.seconds)
        end)
    end
    Timers.after(#MOMENTS * 0.5 + 0.5, function()
        Messages.post("tools:camera_path", { matchId = player.matchId, points = PATH })
        Messages.post("tools:timeline", { matchId = player.matchId, action = "seek", seconds = 1 })
    end)
end

-- Players are in the game a moment after the mod starts.
Timers.after(0.25, function()
    for _, player in Players.all() do
        film(player)
    end
end)
