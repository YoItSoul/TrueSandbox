--!strict

local Shared = require("../shared/emotes")

local RADIUS = 250
local CARD_WIDTH = 150
local HUB_WIDTH = 220
local TAP_SECONDS = 0.25
local PROMPT = "Pick an emote"

local wheelKey = Input.action("emote_wheel", {
    -- Not B: that switches a gun's fire mode.
    keys = { "H" },
    buttons = { "DpadRight" },
    title = "Emote wheel (hold, or tap to keep it open)",
    category = "Menus",
})
local pause = Input.action("pause")
-- In a vehicle, crouch held with D-pad right asks for the next seat
-- (vehicles), so the wheel stays shut then.
local crouch = Input.action("crouch")

local parts: { UIWidget } = {}
local hovered: string? = nil
local isTapped = false
local pressedAt = 0
-- While the wheel is open, each frame checks you can still pick:
-- spectating has no event of its own.
local frameListener: Connection? = nil

local function close()
    for _, part in parts do
        part:destroy()
    end
    parts = {}
    hovered = nil
    isTapped = false
    if frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function everyFrame()
    if not LocalPlayer.isAlive or LocalPlayer.isSpectating then
        close()
    end
end

local function play(name: string)
    Net.send(Shared.Play, { name = name })
    close()
end

local function addCard(emote: Shared.Emote, index: number, said: UILabel): UICard
    local turn = (index - 1) / #Shared.EMOTES * 2 * math.pi
    local card = UI.card({
        anchor = "center",
        offset = { x = math.sin(turn) * RADIUS, y = -math.cos(turn) * RADIUS },
        width = CARD_WIDTH,
    })
    UI.label({ parent = card, text = emote.title, align = "center", width = CARD_WIDTH })
    card.pressed:connect(function()
        play(emote.name)
    end)
    card.hoverChanged:connect(function(isHovered: boolean)
        if isHovered then
            hovered = emote.name
            said.text = emote.title
        elseif hovered == emote.name then
            hovered = nil
            said.text = PROMPT
        end
    end)
    return card
end

local function open()
    close()
    local hub = UI.panel({ anchor = "center", box = "window", width = HUB_WIDTH })
    local said = UI.label({ parent = hub, text = PROMPT, role = "heading", align = "center", width = HUB_WIDTH })
    hub.backPressed:connect(close)
    table.insert(parts, hub)
    for index, emote in Shared.EMOTES do
        local card = addCard(emote, index, said)
        card.backPressed:connect(close)
        table.insert(parts, card)
    end
    local first = parts[2]
    if first and Input.lastDevice() == "controller" then
        first:focus()
    end
    frameListener = Events.Update:connect(everyFrame)
end

wheelKey.pressed:connect(function()
    if #parts > 0 and isTapped then
        close()
        return
    end
    if not LocalPlayer.isAlive or LocalPlayer.isSpectating then
        return
    end
    if LocalPlayer.seat and crouch:isDown() then
        return
    end
    pressedAt = Timers.now()
    open()
end)

wheelKey.released:connect(function()
    if #parts == 0 then
        return
    end
    if Timers.now() - pressedAt < TAP_SECONDS then
        isTapped = true
    elseif hovered then
        play(hovered)
    else
        close()
    end
end)

pause.pressed:connect(function()
    if #parts > 0 then
        Messages.post("base:escape_taken", { by = "emotes" })
        close()
    end
end)

Events.LocalPlayerDied:connect(close)

