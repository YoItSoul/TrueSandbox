--!strict

-- ============================================================
-- Carry: what a click does
-- ============================================================
-- While the carry tool is out, a line under the middle of the screen
-- says what fire would do, named by its key for what the player holds
-- (fire's keyText: "Left click", or "RT" on a controller, or wherever
-- they put it). The server decides what really
-- happens; this only reads what this game can see. With hints off
-- in the game's settings, the line stays hidden.

local Carry = require("../shared/carry")

-- How far the hands reach is the server's to say, since a game mode
-- can change it ("carry:setup"). It tells this game in two values
-- only you can see; these are the numbers it starts with. A body
-- reach of 0 means bodies can't be dragged.
local STARTING_REACH = 2.5
local STARTING_BODY_REACH = 3
local BODY_CONE = math.cos(math.rad(45))
local BODY_BELOW_MIDDLE = 0.75

-- A light card from the game's theme, under where the use prompt
-- shows, so the two never cover each other.
local fire = Input.action("fire")

local card = UI.panel({
    anchor = "center",
    offset = { x = 0, y = 160 },
    box = "card",
    clickThrough = true,
    visible = false,
})
local hint = UI.label({ parent = card, text = "", role = "small", color = UI.getTheme().colors.text })

local function sharedNumber(key: string, starting: number): number
    return LocalPlayer:getValue(key, starting)
end

local function isBodyAhead(): boolean
    local bodyReach = sharedNumber("carry:bodyReach", STARTING_BODY_REACH)
    for _, player in Players.all() do
        if player.isAlive or player.matchId == LocalPlayer.matchId then
            continue
        end
        local toward = player.position - vector.create(0, BODY_BELOW_MIDDLE, 0) - LocalPlayer.eyePosition
        local distance = vector.magnitude(toward)
        local isInReach = distance > 0 and distance < bodyReach
        if isInReach and vector.dot(toward / distance, LocalPlayer.lookDirection) >= BODY_CONE then
            return true
        end
    end
    return false
end

local function isThingAhead(): boolean
    local hit = Physics.raycast(LocalPlayer.eyePosition, LocalPlayer.lookDirection, {
        range = sharedNumber("carry:reach", STARTING_REACH),
        ignore = { LocalPlayer },
    })
    local thing = if hit then hit.entity else nil
    return thing ~= nil and not thing:hasTag("player") and not thing:hasTag("map") and not thing.frozen
end

Events.Update:connect(function()
    local weapon = if LocalPlayer.isAlive then LocalPlayer.activeWeapon else nil
    if not weapon or weapon.name ~= Carry.name or not Accessibility.current().hints then
        card.visible = false
        return
    end
    local key = fire.keyText or "Fire"
    local text = ""
    if LocalPlayer:getValue("carry:holding") == true then
        text = `{key} to put it down`
    elseif isThingAhead() then
        text = `{key} to pick it up`
    elseif isBodyAhead() then
        text = `{key} to drag the body`
    end
    hint.text = text
    card.visible = text ~= ""
end)
