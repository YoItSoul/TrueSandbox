--!strict

-- ============================================================
-- The main menu: the picture behind it
-- ============================================================
-- The map you're about to play fills the screen behind the menu,
-- darkened so the menu reads clearly on it, and it changes as soon
-- as you pick another map. It's the map's picture, or its colors
-- until the game has made one (picture.luau). It's under the
-- look (layer = "under_look"), like the old picture was.
-- ============================================================

local Layout = require("./layout")
local Picture = require("./picture")

local SHADE_TOP = 0.55
local SHADE_BOTTOM = 0.82
local SHADE_BANDS = 12

export type Backdrop = {
    show: (map: MapDescriptor?) -> (),
}

local function paintShade(paint: Painter, width: number, height: number)
    local sunken = UI.getTheme().colors.sunken
    local band = height / SHADE_BANDS
    for index = 0, SHADE_BANDS - 1 do
        local amount = SHADE_TOP + (SHADE_BOTTOM - SHADE_TOP) * index / (SHADE_BANDS - 1)
        paint:rect({
            y = math.floor(index * band),
            width = width,
            height = math.ceil(band) + 1,
            color = Picture.withAlpha(sunken, amount),
        })
    end
end

local function build(): Backdrop
    local canvas = UI.canvas({
        anchor = "center",
        width = Layout.SCREEN_WIDTH,
        height = Layout.SCREEN_HEIGHT,
        layer = "under_look",
        draw = function(paint, width, height)
            paint:rect({ width = width, height = height, color = UI.getTheme().colors.sunken })
        end,
    })

    Layout.onRefresh(function()
        canvas.width = Layout.SCREEN_WIDTH
        canvas.height = Layout.SCREEN_HEIGHT
    end)
    local function show(map: MapDescriptor?)
        canvas.draw = function(paint, width, height)
            if map then
                local look: Picture.Look = { picture = map.picture, sky = map.sky, name = "" }
                Picture.paint(paint, look, width, height)
            end
            paintShade(paint, width, height)
        end
    end

    return { show = show }
end

return table.freeze({ build = build })
