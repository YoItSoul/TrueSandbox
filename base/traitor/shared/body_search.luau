--!strict

-- ============================================================
-- Traitor: which body you can search
-- ============================================================
-- A body can be searched when it's within reach, in front of you, and
-- nothing solid stands between your eyes and it, so nobody finds a
-- body through a wall, a door, or a floor. It's shared so the search
-- prompt on your screen and the server agree, and the server works it
-- out again itself.
-- ============================================================

local BodySearch = {}

-- Meters.
BodySearch.REACH = 3
-- How far off the middle of your view a body may lie.
local CONE = math.cos(math.rad(45))
-- A ray that stops this close to the body's spot still gets there.
local SLACK = 0.3

-- How far the body lying at `spot` is from the person's eyes, or nil
-- when they can't search it. `dead` is whose body it is, when the game
-- knows: a ray stopped by that body itself still gets there.
function BodySearch.distance(person: Player, spot: vector, dead: Player?): number?
    local toward = spot - person.eyePosition
    local meters = vector.magnitude(toward)
    if meters <= 0 or meters >= BodySearch.REACH then
        return nil
    end
    local direction = toward / meters
    if vector.dot(direction, person.lookDirection) < CONE then
        return nil
    end
    local hit = Physics.raycast(person.eyePosition, direction, { range = meters, ignore = { person } })
    if hit == nil or hit.distance >= meters - SLACK then
        return meters
    end
    local blocker = if hit.entity then Players.fromEntity(hit.entity) else nil
    return if blocker ~= nil and blocker == dead then meters else nil
end

return BodySearch
