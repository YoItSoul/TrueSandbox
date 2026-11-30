--!strict

-- The dash itself. The game runs this each step, on the server and in
-- the player's own game, after walking, jumping, and gravity have set
-- the velocity. Everything it keeps is in state.numbers, so both sides
-- agree, and a step that's replayed comes out the same.

local DASH_SPEED = 18 -- meters a second
local DASH_SECONDS = 0.15
local COOLDOWN_SECONDS = 1

return function(state: MoveState, input: MoveStepInput, seconds: number)
    local numbers = state.numbers
    numbers.cooldown = math.max(0, numbers.cooldown - seconds)
    if input.pressed.dash and numbers.cooldown == 0 then
        numbers.cooldown = COOLDOWN_SECONDS
        numbers.dashLeft = DASH_SECONDS
    end
    if numbers.dashLeft > 0 then
        numbers.dashLeft = math.max(0, numbers.dashLeft - seconds)
        -- Along the look, flat, keeping the fall or the jump as it is.
        local flat = vector.create(input.look.x, 0, input.look.z)
        if vector.magnitude(flat) > 0.01 then
            local along = vector.normalize(flat) * DASH_SPEED
            state.velocity = vector.create(along.x, state.velocity.y, along.z)
        end
    end
end
