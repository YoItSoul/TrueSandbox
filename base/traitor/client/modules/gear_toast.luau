--!strict

-- ============================================================
-- Traitor gear: the server's answer
-- ============================================================
-- When you ask for gear, the server answers in a few words: "Got
-- the decoy", or why not, like "Look at a wall or the floor close
-- by". The answer shows at the bottom of the screen for a few
-- seconds, with a green edge when you got it and a red one when you
-- didn't. The words always say which, so color is never the only
-- clue.
--
-- The note is made the first time it's needed. showFor shows it
-- and hides it again after SHOW_SECONDS; a new answer starts the
-- wait over.
-- ============================================================

local SHOW_SECONDS = 3
local EDGE_WIDTH = 6
local FROM_BOTTOM = -96
-- How tall a line of the game's text is, for each pixel of text size.
local LINE_HEIGHT = 1.36

type Note = { panel: UIPanel, edge: UICanvas, words: UILabel }

local note: Note? = nil
local wasBought = false

local function makeNote(): Note
    local sizes = UI.getTheme().sizes
    local edgeHeight = sizes.bodyText * LINE_HEIGHT
    local panel = UI.panel({
        anchor = "bottom_center",
        offset = { x = 0, y = FROM_BOTTOM },
        layout = "row",
        box = "card",
        gap = sizes.gapMedium,
        visible = false,
    })
    local edge = UI.canvas({
        parent = panel,
        width = EDGE_WIDTH,
        height = edgeHeight,
        draw = function(paint)
            local colors = UI.getTheme().colors
            paint:rect({
                width = EDGE_WIDTH,
                height = edgeHeight,
                color = if wasBought then colors.green else colors.red,
                corners = EDGE_WIDTH / 2,
            })
        end,
    })
    local words = UI.label({ parent = panel, text = "" })
    return { panel = panel, edge = edge, words = words }
end

local function show(text: string, isBought: boolean)
    local shown = note or makeNote()
    note = shown
    wasBought = isBought
    shown.words.text = text
    shown.edge:redraw()
    shown.panel:showFor(SHOW_SECONDS)
end

return table.freeze({ show = show })
