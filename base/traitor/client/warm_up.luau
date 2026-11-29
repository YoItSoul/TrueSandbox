--!strict

-- ============================================================
-- Traitor: the warm-up card
-- ============================================================
-- Alone, or with too few players for a round, a new player lands in
-- a dark corner with a crowbar, and nothing says what's going on. This
-- card says it, in the top left under the round's own card:
--
--   Practice while you wait
--   A round starts at 3 players: 2 more to go.
--   Look at a gun and press E to take it. Nothing counts yet.
--   Bring friends in: press Escape, then Let others join.
--
-- It's short on purpose: the round's card above it already says
-- it's a warm-up, and the role card says what a round is once one
-- starts.
--
-- It's never in the way: it stays clear of the middle of the screen,
-- it doesn't stop the game or catch the pointer, it hides while you're
-- dead, and once you've picked up a gun it goes, since you know what
-- to do (the round's card above it still counts the players). With the warm-up off on a server
-- ("traitor:setup" { warmUp = false }), it says it's waiting instead
-- and stays until a round starts.
--
-- The numbers come from the server (shared/traitor.luau: WarmUp), so
-- a server that changes them with "traitor:setup" is told right. Only
-- whoever hosts the game is told how to let friends in: on someone
-- else's server, the pause menu has no such button.
--
-- It follows the player's choices: the keys they picked, the buttons
-- on a controller, and no key help with hints off.
-- ============================================================

local Shared = require("../shared/traitor")
local HudCard = require("./modules/hud_card")

local EDGE = 32 -- pixels from the screen's edges, like the round's card
local WIDTH = 460
-- The round's card (client/round.luau) is its padding, a line of
-- body text and a line of small text tall.
local ROUND_CARD_PADDING = 16

-- ============================================================
-- 1. The words
-- ============================================================

type Facts = { leastPlayers: number, missing: number, canInvite: boolean }

-- The server can count more players than a round needs for a moment
-- (they're joining as the round starts), so "-5 more" never shows.
local function countLine(facts: Facts): string
    return `A round starts at {facts.leastPlayers} players: {math.max(0, facts.missing)} more to go.`
end

local function gunsLine(): string
    if not Accessibility.current().hints then
        return "Take a gun from the map to practice. Nothing counts yet."
    end
    return `Look at a gun and press {Input.action("use").keyText or "E"} to take it. Nothing counts yet.`
end

local function inviteLine(): string
    if not Accessibility.current().hints then
        return "Bring friends in from the pause menu."
    end
    return `Bring friends in: press {Input.action("pause").keyText or "Escape"}, then Let others join.`
end

-- ============================================================
-- 2. The card
-- ============================================================
-- The game's own card look (box = "card"), so it follows the theme,
-- the text size, and high contrast like the game's windows. It sits
-- a gap below the round's card, worked out from the text sizes, so a
-- bigger text size in the settings moves it down with that card.

local inside = WIDTH - 2 * UI.getTheme().sizes.gapMedium

local function belowRoundCard(): number
    local sizes = UI.getTheme().sizes
    local roundCard = ROUND_CARD_PADDING * 2 + HudCard.linesHeight(sizes.bodyText, sizes.smallText)
    return EDGE + roundCard + sizes.gapMedium
end

local card = UI.panel({
    anchor = "top_left",
    offset = { x = EDGE, y = belowRoundCard() },
    box = "card",
    gap = 4,
    width = WIDTH,
    clickThrough = true,
    visible = false,
})
local title = UI.label({ parent = card, text = "", role = "heading", width = inside })
local count = UI.label({ parent = card, text = "", width = inside })
local guns = UI.label({ parent = card, text = "", role = "small", width = inside })
local invite = UI.label({ parent = card, text = "", role = "small", width = inside })

local phase: string = Shared.WAITING
local facts: Facts? = nil
-- Whether you've held a gun since this warm-up began.
local isArmed = false

local function write()
    local told = facts
    if not told then
        return
    end
    local isWarmingUp = phase == Shared.WARM_UP
    title.text = if isWarmingUp then "Practice while you wait" else "Waiting for more players"
    count.text = countLine(told)
    count.visible = told.missing > 0
    guns.text = if isWarmingUp then gunsLine() else ""
    guns.visible = isWarmingUp
    invite.text = if told.canInvite then inviteLine() else ""
    invite.visible = told.canInvite
end

-- ============================================================
-- 3. When it shows
-- ============================================================

Net.listen(Shared.Round, function(data)
    if data.phase == Shared.WARM_UP and phase ~= Shared.WARM_UP then
        isArmed = false
    end
    phase = data.phase
    write()
end)

Net.listen(Shared.WarmUp, function(data)
    facts = {
        leastPlayers = data.leastPlayers,
        missing = data.missing,
        canInvite = data.canInvite,
    }
    write()
end)

-- Taking a gun is doing what the card says, so it's not needed again
-- this warm-up. A gun picked up goes with your weapons without being
-- drawn, so we look at what you carry, a few times a second.
local CHECK_SECONDS = 0.25
local checkedAt = 0

local function isCarryingAGun(): boolean
    for _, weapon in LocalPlayer.inventory do
        if weapon.slot == "primary" or weapon.slot == "secondary" then
            return true
        end
    end
    return false
end

-- Keys, hints, the text size and the device can all change.
Events.SettingsClosed:connect(function()
    card.offset = { x = EDGE, y = belowRoundCard() }
    write()
end)
Events.InputDeviceChanged:connect(write)

Events.Update:connect(function()
    local isAlive = LocalPlayer.isAlive
    local isTimeToCheck = os.clock() - checkedAt >= CHECK_SECONDS
    if phase == Shared.WARM_UP and isAlive and not isArmed and isTimeToCheck then
        checkedAt = os.clock()
        isArmed = isCarryingAGun()
    end
    local isWaiting = phase == Shared.WAITING or (phase == Shared.WARM_UP and not isArmed)
    card.visible = isWaiting and isAlive and facts ~= nil
end)
