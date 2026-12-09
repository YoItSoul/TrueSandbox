--!strict

-- ============================================================
-- Traitor: cleaning up evidence, on screen
-- ============================================================
-- The marks themselves are drawn by the game from the server
-- (server/evidence.luau); this file only knows the ones this player
-- has seen, and shows what using them does:
--
--   look at a casing   [E] to pick up the shotgun casing
--   look at blood      [E] Hold to wipe up the blood   (a bar fills)
--
-- Only a traitor is offered these: nobody else can clean up. Body
-- search's prompt comes first when both could show.
-- ============================================================

local Evidence = require("../shared/evidence")
local HudCard = require("./modules/hud_card")
local KeyPrompt = require("./modules/key_prompt")

local OWNER = "evidence"
-- Under the prompt, which sits this far under the middle.
local BAR_BELOW_MIDDLE = 140

type Mark = { kind: string, position: vector, gun: string }

local marks: { [number]: Mark } = {}
local use = Input.action("use")
local cone = math.cos(math.rad(Evidence.CONE_DEGREES))
local progress = 0

Net.listen(Evidence.Seen, function(data)
    marks[data.id] = { kind = data.kind, position = data.position, gun = data.gun }
end)

Net.listen(Evidence.Gone, function(data)
    marks[data.id] = nil
end)

Net.listen(Evidence.Wiping, function(data)
    progress = data.progress
end)

-- ============================================================
-- The bar while wiping
-- ============================================================

local function barSize(): (number, number)
    local text = HudCard.sizes().text
    return text * 12, math.max(4, math.round(text / 4))
end

local barWidth, barHeight = barSize()
local bar = UI.canvas({
    anchor = "center",
    offset = { x = 0, y = BAR_BELOW_MIDDLE },
    width = barWidth,
    height = barHeight,
    visible = false,
    draw = function(paint, width, height)
        local colors = UI.getTheme().colors
        paint:rect({ width = width, height = height, color = colors.sunken })
        paint:rect({ width = width * math.clamp(progress, 0, 1), height = height, color = colors.accent })
    end,
})

Events.ScreenResized:connect(function()
    barWidth, barHeight = barSize()
    bar.width, bar.height = barWidth, barHeight
end)

-- ============================================================
-- What the player looks at
-- ============================================================

local function markInReach(): Mark?
    local eyes = LocalPlayer.eyePosition
    local best: Mark? = nil
    local bestDot = cone
    for _, mark in marks do
        local toward = mark.position - eyes
        local flat = vector.magnitude(vector.create(toward.x, 0, toward.z))
        local dot = vector.dot(vector.normalize(toward), LocalPlayer.lookDirection)
        local isCleanable = mark.kind == "blood" or mark.kind == "casing"
        if isCleanable and flat <= Evidence.REACH and dot >= bestDot then
            best, bestDot = mark, dot
        end
    end
    return best
end

-- A gun's title in a sentence: lowered, except words written in
-- capitals ("AK-74" stays, "Basic pistol" reads "basic pistol").
local function lowered(title: string): string
    return (string.gsub(title, "%a+", function(word: string): string
        return if string.find(word, "%u", 2) then word else string.lower(word)
    end))
end

local function words(mark: Mark): string
    if mark.kind == "blood" then
        return "Hold to wipe up the blood"
    end
    local gun = if mark.gun ~= "" then `{lowered(mark.gun)} ` else ""
    return `to pick up the {gun}casing`
end

-- Only a traitor can clean up, so only a traitor is offered it.
local function canClean(): boolean
    return LocalPlayer:isValid() and LocalPlayer.isAlive and LocalPlayer:getValue("traitor:role") == "traitor"
end

Events.Update:connect(function()
    local isBodyShown = KeyPrompt.owner() == "bodies"
    local mark = if canClean() and not isBodyShown then markInReach() else nil
    if mark then
        KeyPrompt.show(use.keyText or "Use", words(mark), OWNER)
    else
        KeyPrompt.hide(OWNER)
    end
    local isWiping = mark ~= nil and mark.kind == "blood" and progress > 0
    if bar.visible ~= isWiping then
        bar.visible = isWiping
    end
    if isWiping then
        bar:redraw()
    end
end)
