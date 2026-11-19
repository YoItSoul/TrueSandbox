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

local HEIGHT = 36
local SIDES = 12
local SEE_THROUGH = 0.9

export type WorldTag = { canvas: UICanvas, text: string, role: string, width: number }

local everyTag: { WorldTag } = {}

-- The words are bold small text.
local function measure(text: string): (number, number)
    return UI.measure(text, { size = UI.getTheme().sizes.smallText, bold = true })
end

local function paintTag(tag: WorldTag, paint: Painter, width: number, height: number)
    local theme = UI.getTheme()
    local raised = theme.colors.raised
    local alpha = if Accessibility.current().highContrast then 1 else SEE_THROUGH
    local _, textHeight = measure(tag.text)
    local pill = Color.new(raised.r, raised.g, raised.b, alpha)
    paint:rect({ width = width, height = height, color = pill, corners = height / 2 })
    paint:text({
        text = tag.text,
        x = 0,
        y = (height - textHeight) / 2,
        width = width,
        align = "center",
        size = theme.sizes.smallText,
        bold = true,
        color = RoleColors.forText(tag.role),
    })
end

local function new(): WorldTag
    local tag: WorldTag
    local canvas = UI.canvas({
        anchor = "top_left",
        level = "world",
        width = HEIGHT,
        height = HEIGHT,
        visible = false,
        draw = function(paint, width, height)
            paintTag(tag, paint, width, height)
        end,
    })
    tag = { canvas = canvas, text = "", role = "", width = HEIGHT }
    table.insert(everyTag, tag)
    return tag
end

local function show(tag: WorldTag, text: string, role: string)
    if text == tag.text and role == tag.role then
        return
    end
    tag.text, tag.role = text, role
    tag.width = measure(text) + SIDES * 2
    tag.canvas.width = tag.width
    tag.canvas:redraw()
end

-- Centred on the spot, sitting just above it.
local function place(tag: WorldTag, spot: Point2)
    tag.canvas.offset = { x = spot.x - tag.width / 2, y = spot.y - HEIGHT }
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

return table.freeze({ new = new, show = show, place = place, hide = hide, destroy = destroy })
