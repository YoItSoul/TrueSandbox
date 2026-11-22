--!strict

-- ============================================================
-- Traitor gear: the words the shop uses
-- ============================================================
-- Prices, "Need 1 more mark", and "You have it" are written the
-- same way on the cards, the Buy button, and the top of the window.
-- ============================================================

local TITLES: { [string]: string } = {
    traitor = "Traitor gear",
    inspector = "Inspector gear",
}

local ROLE_NAMES: { [string]: string } = {
    traitor = "Traitor",
    inspector = "Inspector",
}

local HAVE_IT = "You have it"

local function marks(count: number): string
    return if count == 1 then "1 mark" else `{count} marks`
end

local function needMore(cost: number, marksLeft: number): string
    local short = cost - marksLeft
    return if short == 1 then "You need 1 more mark" else `You need {short} more marks`
end

local function windowTitle(role: string): string
    return TITLES[role] or "Gear"
end

local function roleName(role: string): string
    return ROLE_NAMES[role] or role
end

-- The server's "You got the decoy.", and the key that takes it out.
local function gotOnKey(answer: string, key: string): string
    return `{answer} It's on {key}.`
end

return table.freeze({
    HAVE_IT = HAVE_IT,
    gotOnKey = gotOnKey,
    marks = marks,
    needMore = needMore,
    windowTitle = windowTitle,
    roleName = roleName,
})
