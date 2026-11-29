--!strict

-- ============================================================
-- The Pose Viewer: the window
-- ============================================================
-- Two windows in the game's soft look, one at each side of the
-- screen, so the model standing in front of you stays in view:
--
--   left    three raised cards (box = "card"): the model, the clip
--           and its time, and turning the picked bone; then the
--           copy buttons
--   right   how the model is drawn, and every bone as a list of
--           quiet buttons. The picked bone is the highlight pill
--           (selected = true).
--
-- This file only makes the widgets. What they do is up to
-- client/pose_viewer.luau.
-- ============================================================

local LEFT_WIDTH = 480
local RIGHT_WIDTH = 360
local ARROW_WIDTH = 56
local PLAY_WIDTH = 140
local TURN_COLUMNS = 6
local BONE_LIST_HEIGHT = 640
local SCROLL_BAR_ROOM = 16

local sizes = UI.getTheme().sizes
local CARD_INSIDE = LEFT_WIDTH - 2 * sizes.gapMedium

export type Picker = { previous: UIButton, name: UILabel, next: UIButton }

export type ClipCard = Picker & {
    play: UIButton,
    back: UIButton,
    forward: UIButton,
    time: UILabel,
}

export type TurnButton = { button: UIButton, direction: vector }

export type BoneCard = {
    turn: UILabel,
    turnButtons: { TurnButton },
    step: UIDropdown,
    resetBone: UIButton,
    resetAll: UIButton,
}

export type Window = {
    window: UIPanel,
    bonesWindow: UIPanel,
    model: Picker,
    clip: ClipCard,
    bone: BoneCard,
    copyPose: UIButton,
    copyNames: UIButton,
    keys: UILabel,
    look: UIDropdown,
    boneList: UIScroll,
    boneWidth: number,
}

export type Choices = { look: { string }, steps: { string } }

local function card(parent: UIParent, caption: string): UIPanel
    local group =
        UI.panel({ parent = parent, box = "card", gap = sizes.gapSmall, width = LEFT_WIDTH })
    UI.label({ parent = group, text = caption, role = "caption" })
    return group
end

local function row(parent: UIParent): UIPanel
    return UI.panel({ parent = parent, layout = "row", gap = sizes.gapSmall })
end

-- "<  name  >": two arrow buttons around a name.
local function picker(parent: UIParent): Picker
    local line = row(parent)
    local previous = UI.button({ parent = line, text = "<", align = "center", width = ARROW_WIDTH })
    local name = UI.label({
        parent = line,
        text = "",
        align = "center",
        verticalAlign = "center",
        width = CARD_INSIDE - 2 * (ARROW_WIDTH + sizes.gapSmall),
    })
    local next = UI.button({ parent = line, text = ">", align = "center", width = ARROW_WIDTH })
    return { previous = previous, name = name, next = next }
end

-- ============================================================
-- The cards
-- ============================================================

local function buildClipCard(column: UIPanel): ClipCard
    local group = card(column, "Clip")
    local clip = picker(group)
    local line = row(group)
    return {
        previous = clip.previous,
        name = clip.name,
        next = clip.next,
        play = UI.button({ parent = line, text = "Play", align = "center", width = PLAY_WIDTH }),
        back = UI.button({ parent = line, text = "-0.1 s", align = "center" }),
        forward = UI.button({ parent = line, text = "+0.1 s", align = "center" }),
        time = UI.label({ parent = group, text = "", role = "small" }),
    }
end

local AXES: { { name: string, direction: vector } } = {
    { name = "X", direction = vector.create(1, 0, 0) },
    { name = "Y", direction = vector.create(0, 1, 0) },
    { name = "Z", direction = vector.create(0, 0, 1) },
}

-- X- X+ Y- Y+ Z- Z+, each turning the picked bone one way.
local function buildTurnButtons(parent: UIParent): { TurnButton }
    local grid = UI.panel({
        parent = parent,
        layout = "grid",
        columns = TURN_COLUMNS,
        gap = sizes.gapTiny,
    })
    local width = (CARD_INSIDE - (TURN_COLUMNS - 1) * sizes.gapTiny) // TURN_COLUMNS
    local buttons: { TurnButton } = {}
    for _, axis in AXES do
        for _, sign in { -1, 1 } do
            local text = `{axis.name}{if sign < 0 then "-" else "+"}`
            local button =
                UI.button({ parent = grid, text = text, align = "center", width = width })
            table.insert(buttons, { button = button, direction = axis.direction * sign })
        end
    end
    return buttons
end

local function buildBoneCard(column: UIPanel, steps: { string }): BoneCard
    local group = card(column, "Picked bone")
    local turn = UI.label({ parent = group, text = "", width = CARD_INSIDE })
    local turnButtons = buildTurnButtons(group)
    local stepRow = row(group)
    UI.label({ parent = stepRow, text = "Each press", verticalAlign = "center" })
    local step = UI.dropdown({ parent = stepRow, options = steps })
    local resets = row(group)
    return {
        turn = turn,
        turnButtons = turnButtons,
        step = step,
        resetBone = UI.button({ parent = resets, text = "Reset bone" }),
        resetAll = UI.button({ parent = resets, text = "Reset all" }),
    }
end

local function buildBonesWindow(look: { string }): (UIPanel, UIDropdown, UIScroll)
    local column = UI.panel({
        anchor = "center_right",
        offset = { x = -sizes.gapLarge, y = 0 },
        gap = sizes.gapSmall,
        width = RIGHT_WIDTH,
        visible = false,
    })
    UI.label({ parent = column, text = "Draw the model", role = "caption" })
    local dropdown = UI.dropdown({ parent = column, options = look, width = RIGHT_WIDTH })
    UI.label({ parent = column, text = "Bones", role = "caption" })
    local list = UI.scroll({
        parent = column,
        box = "inset",
        height = BONE_LIST_HEIGHT,
        gap = sizes.gapTiny,
    })
    return column, dropdown, list
end

-- ============================================================
-- The whole window
-- ============================================================

local function build(choices: Choices): Window
    local window = UI.panel({
        anchor = "center_left",
        offset = { x = sizes.gapLarge, y = 0 },
        gap = sizes.gapMedium,
        visible = false,
    })
    UI.label({ parent = window, text = "Pose viewer", role = "heading" })
    local left = UI.panel({ parent = window, gap = sizes.gapMedium, width = LEFT_WIDTH })
    local model = picker(card(left, "Model"))
    local clip = buildClipCard(left)
    local bone = buildBoneCard(left, choices.steps)
    local copies = row(left)
    local copyPose = UI.button({ parent = copies, text = "Copy as code" })
    local copyNames = UI.button({ parent = copies, text = "Copy bone names" })
    local keys = UI.label({ parent = left, text = "", role = "small", width = LEFT_WIDTH })
    local bonesWindow, look, boneList = buildBonesWindow(choices.look)
    return {
        window = window,
        bonesWindow = bonesWindow,
        model = model,
        clip = clip,
        bone = bone,
        copyPose = copyPose,
        copyNames = copyNames,
        keys = keys,
        look = look,
        boneList = boneList,
        boneWidth = RIGHT_WIDTH - 2 * sizes.gapMedium - SCROLL_BAR_ROOM,
    }
end

return table.freeze({ build = build })
