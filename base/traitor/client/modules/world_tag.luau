--!strict

-- ============================================================
-- Traitor: a word floating over someone
-- ============================================================
-- Markers over heads ("Traitor", "Inspector") and the names over
-- found bodies are the same thing: a few words in a role's color, on a
-- small dark pill so they read against a bright sky or a white wall.
-- Each is one canvas, painted again only when its words or role
-- change, or when the player may have changed the high contrast or
-- colour-blind choice in the game's settings. Tags draw under the
-- HUD (level = "world"), so they never cover the round's cards.
--
-- The color is the role's color for words (role_colors.luau), and the
-- words always say the role or the name, so color is never the only
-- clue.
-- ============================================================

local RoleColors = require("./role_colors")

-- The words are as big as Base's name tags: a little smaller than the
-- game's HUD text (sizes.hudText, which grows with the screen's
-- height), and the pill grows with them.
type Sizes = { text: number, height: number, sides: number }

local function sized(): Sizes
    local text = math.max(13, math.round(UI.getTheme().sizes.hudText * 0.85)) -- never under the game's smallest text
    return { text = text, height = math.round(text * 1.45), sides = math.round(text * 0.6) }
end

export type WorldTag = { canvas: UICanvas, text: string, role: string, width: number }

local everyTag: { WorldTag } = {}

-- The words are bold.
local function measure(text: string): (number, number)
    return UI.measure(text, { textSize = sized().text, bold = true })
end

local function paintTag(tag: WorldTag, paint: Painter, width: number, height: number)
    local theme = UI.getTheme()
    local _, textHeight = measure(tag.text)
    -- A pill in a look with rounded corners, square in the sharp look.
    local round = if theme.sizes.corner > 0 then height / 2 else 0
    paint:rect({ width = width, height = height, color = theme.colors.raised, corners = round })
    paint:text({
        text = tag.text,
        x = 0,
        y = (height - textHeight) / 2,
        width = width,
        align = "center",
        textSize = sized().text,
        bold = true,
        color = RoleColors.forText(tag.role),
    })
end

local function new(): WorldTag
    local tag: WorldTag
    local canvas = UI.canvas({
        anchor = "top_left",
        level = "world",
        width = sized().height,
        height = sized().height,
        visible = false,
        draw = function(paint, width, height)
            paintTag(tag, paint, width, height)
        end,
    })
    tag = { canvas = canvas, text = "", role = "", width = sized().height }
    table.insert(everyTag, tag)
    return tag
end

local function fit(tag: WorldTag)
    local size = sized()
    tag.width = measure(tag.text) + size.sides * 2
    tag.canvas.width = tag.width
    tag.canvas.height = size.height
    tag.canvas:redraw()
end

local function show(tag: WorldTag, text: string, role: string)
    if text == tag.text and role == tag.role then
        return
    end
    tag.text, tag.role = text, role
    fit(tag)
end

-- Centred on the spot, sitting just above it.
local function place(tag: WorldTag, spot: Point2)
    tag.canvas.offset = { x = spot.x - tag.width / 2, y = spot.y - tag.canvas.height }
    tag.canvas.visible = true
end

local function hide(tag: WorldTag)
    tag.canvas.visible = false
end

local function destroy(tag: WorldTag)
    tag.canvas:destroy()
    local at = table.find(everyTag, tag)
    if at then
        table.remove(everyTag, at)
    end
end

Events.SettingsClosed:connect(function()
    for _, tag in everyTag do
        tag.canvas:redraw()
    end
end)

-- A new screen size means a new HUD text size: every tag fits again.
Events.ScreenResized:connect(function()
    for _, tag in everyTag do
        fit(tag)
    end
end)

return table.freeze({ new = new, show = show, place = place, hide = hide, destroy = destroy })
