--!strict

-- ============================================================
-- Toast: one short line at a time
-- ============================================================
-- Base shows almost no help: players know how a sandbox works. The
-- few tips worth showing go here, as a toast: one short line of the
-- game's HUD text on a dark box in the bottom right corner, above
-- the ammo, that fades in, stays a few seconds, and fades out. At
-- most three show at once, the newest at the bottom; another pushes
-- the oldest out, and the same words again just start their time
-- over. Toasts stay out of the middle of the screen, let the pointer
-- through, and take no keys, so they never get in the way.
--
-- Any mod shows one with the engine's Toasts.show("Hold E to climb
-- in."), on a player's game or, with { to = player }, on the server.
-- The engine passes each one on (Events.ToastShown), already in the
-- player's language and minus the game's own tips when the player
-- turned "Tips from the game" off; this file only draws them. A
-- toast with a key replaces the one showing with the same key, like
-- a count going up.
--
-- How toasts look is one table of settings (shared/toast.luau says
-- what each one does). Any mod on a player's game changes some of it:
--
--   Messages.post("toast:look", { corner = "top_left", gap = 10 })
--
-- and a server's host changes it for everyone in toast.toml, in the
-- server folder (server/toast.luau).
-- ============================================================

local Shared = require("../shared/toast")

type Shown = { canvas: UICanvas, text: string, key: string?, at: number, seconds: number }

local look: Shared.Look = table.clone(Shared.LOOK)
local CORNERS: { [string]: boolean } = {
    bottom_right = true,
    bottom_left = true,
    top_right = true,
    top_left = true,
    bottom_center = true,
    top_center = true,
}

local stack = UI.panel({ anchor = "bottom_right", box = "none", clickThrough = true, visible = false })
local shown: { Shown } = {}

-- ============================================================
-- 1. The look
-- ============================================================

local function cornerNow(): UIAnchor
    return (if CORNERS[look.corner] then look.corner else Shared.LOOK.corner) :: UIAnchor
end

-- Base's ammo card is 32 pixels from the bottom and 3.2 times the
-- HUD text tall (base/base/client/hud.luau); y = -1 sits just above it.
local function yNow(): number
    if look.y >= 0 then
        return look.y
    end
    local text = UI.getTheme().sizes.hudText
    return 32 + math.round(text * 3.2) + math.round(text * 0.6)
end

-- In from the corner: leftward from a right corner, upward from a
-- bottom one.
local function place()
    local corner = cornerNow()
    local isRight = string.find(corner, "right", 1, true) ~= nil
    local isCenter = string.find(corner, "center", 1, true) ~= nil
    local isBottom = string.find(corner, "bottom", 1, true) ~= nil
    local x = if isCenter then 0 elseif isRight then -look.x else look.x
    local y = yNow()
    stack.anchor = corner
    stack.offset = { x = x, y = if isBottom then -y else y }
    stack.gap = look.gap
end

local function colorOr(hex: string, fallback: Color): Color
    if hex == "" then
        return fallback
    end
    local ok, color = pcall(Color.fromHex, hex)
    return if ok then color else fallback
end

local function faded(color: Color, alpha: number): Color
    return Color.new(color.r, color.g, color.b, (color.a or 1) * alpha)
end

-- The game's HUD text follows the screen's height, like Garry's Mod's
-- notices, and the box goes with it: a quarter of the text's size
-- above and below, and three quarters at the sides.
local function textSize(): number
    return if look.textSize > 0 then look.textSize else UI.getTheme().sizes.hudText
end

local function padX(): number
    return if look.padX >= 0 then look.padX else math.round(textSize() * 0.75)
end

local function padY(): number
    return if look.padY >= 0 then look.padY else math.round(textSize() * 0.25)
end

local function widest(): number
    return if look.width > 0 then look.width else textSize() * 30
end

-- How see-through a toast is now: it fades in, then out at the end.
local function alphaOf(toast: Shown, now: number): number
    if look.fadeSeconds <= 0 then
        return 1
    end
    local since = now - toast.at
    return math.clamp(math.min(since, toast.seconds - since) / look.fadeSeconds, 0, 1)
end

-- ============================================================
-- 2. Making one
-- ============================================================
-- Every toast's canvas is the stack's full width, so the stack keeps
-- one width; each paints its box against the stack's side (or in the
-- middle), only as wide as its words.

local function make(text: string, key: string?, seconds: number): Shown
    local size, across, down, width = textSize(), padX(), padY(), widest()
    local fitted = UI.fit(text, width - 2 * across, { textSize = size, bold = look.bold })
    local wordsWidth, wordsHeight = UI.measure(fitted, { textSize = size, bold = look.bold })
    local boxWidth = wordsWidth + 2 * across
    local corner = cornerNow()
    local toast: Shown
    local canvas = UI.canvas({
        parent = stack,
        width = width,
        height = wordsHeight + 2 * down,
        everyFrame = true,
        draw = function(paint, width, height)
            local colors = UI.getTheme().colors
            local alpha = alphaOf(toast, os.clock())
            local left = if string.find(corner, "right", 1, true)
                then width - boxWidth
                elseif string.find(corner, "center", 1, true) then (width - boxWidth) / 2
                else 0
            local box = colorOr(look.boxColor, faded(colors.panel, 0.85))
            paint:rect({ x = left, width = boxWidth, height = height, color = faded(box, alpha), corners = if look.corners < 0 then UI.getTheme().sizes.corner else look.corners })
            paint:text({
                text = fitted,
                x = left + across,
                y = down,
                textSize = size,
                bold = look.bold,
                shadow = true,
                color = faded(colorOr(look.textColor, colors.text), alpha),
            })
        end,
    })
    toast = { canvas = canvas, text = text, key = key, at = os.clock(), seconds = seconds }
    return toast
end

local function drop(index: number)
    local toast = table.remove(shown, index)
    if toast then
        toast.canvas:destroy()
    end
    stack.visible = #shown > 0
end

-- While any toast shows, each frame takes away those whose time is
-- up; the first frame with none left stops the frames.
local frameListener: Connection? = nil

local function everyFrame()
    local now = os.clock()
    for index = #shown, 1, -1 do
        if now - shown[index].at > shown[index].seconds then
            drop(index)
        end
    end
    if #shown == 0 and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function show(toast: Toast)
    if not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
    local lasts = if toast.seconds > 0 then math.min(toast.seconds, 60) else look.seconds
    for index, showing in shown do
        if toast.key and showing.key == toast.key and showing.text ~= toast.text then
            -- The same key with new words: they take its place.
            showing.canvas:destroy()
            shown[index] = make(toast.text, toast.key, lasts)
            shown[index].at = os.clock() - look.fadeSeconds
            return
        elseif showing.text == toast.text then
            -- Already showing: keep it in full view a while longer.
            showing.at = os.clock() - look.fadeSeconds
            showing.seconds = lasts + look.fadeSeconds
            return
        end
    end
    table.insert(shown, make(toast.text, toast.key, lasts))
    stack.visible = true
    while #shown > look.mostShown do
        drop(1)
    end
end

-- A new look starts the stack over, so no toast is half one look and
-- half the other.
local function restyle()
    while #shown > 0 do
        drop(1)
    end
    place()
end

-- ============================================================
-- 3. Listening
-- ============================================================

place()
Messages.takeSettings("toast:look", look, { ranges = Shared.RANGES, changed = restyle })

Events.ToastShown:connect(show)
Events.ScreenResized:connect(place)

-- The host's look comes as JSON, and goes in like any other post.
Net.listen(Shared.LookSent, function(sent)
    local hosts, problem = Json.decode(sent.look)
    if not problem and type(hosts) == "table" then
        Messages.post("toast:look", hosts :: JsonValue)
    end
end)

