--!strict

-- ============================================================
-- The Pose Viewer: the bone list, and poses as code
-- ============================================================
-- Every bone of the model is a quiet button in the list on the
-- right, in the theme's small text so long names fit. Dots in
-- front of a name show how deep it sits under its parents. The
-- picked bone is the highlight pill (selected = true).
--
-- poseAsCode writes the turns you've made as a table you can paste
-- into Arms.pose or preview:pose, and namesText lists every bone.
-- ============================================================

export type Buttons = { [string]: UIButton }

local DEPTH_MARK = "· "

-- One decimal place, and no ".0" on whole numbers.
local function round(value: number): string
    return string.format("%g", math.round(value * 10) / 10)
end

local function turnText(turn: vector): string
    return `{round(turn.x)}, {round(turn.y)}, {round(turn.z)}`
end

local function poseAsCode(turns: { [string]: vector }): string
    local bones: { string } = {}
    for bone in turns do
        table.insert(bones, bone)
    end
    table.sort(bones)
    local lines = { "{" }
    for _, bone in bones do
        table.insert(lines, `    {bone} = vector.create({turnText(turns[bone])}),`)
    end
    table.insert(lines, "}")
    return table.concat(lines, "\n")
end

local function namesText(bones: { BoneDescriptor }): string
    local names = table.create(#bones)
    for _, bone in bones do
        table.insert(names, bone.name)
    end
    return table.concat(names, "\n")
end

local function depthOf(bone: BoneDescriptor, byName: { [string]: BoneDescriptor }): number
    local depth = 0
    local parent = bone.parent
    while parent and byName[parent] do
        depth += 1
        parent = byName[parent].parent
    end
    return depth
end

-- Fills the list again from nothing, for a model's bones.
local function fill(list: UIScroll, width: number, bones: { BoneDescriptor }): Buttons
    list:destroyChildren()
    local byName: { [string]: BoneDescriptor } = {}
    for _, bone in bones do
        byName[bone.name] = bone
    end
    local buttons: Buttons = {}
    for _, bone in bones do
        buttons[bone.name] = UI.button({
            parent = list,
            text = string.rep(DEPTH_MARK, depthOf(bone, byName)) .. bone.name,
            style = "quiet",
            role = "small",
            width = width,
        })
    end
    return buttons
end

local function highlight(buttons: Buttons, picked: string?)
    for name, button in buttons do
        button.selected = name == picked
    end
end

return table.freeze({
    fill = fill,
    highlight = highlight,
    poseAsCode = poseAsCode,
    namesText = namesText,
    turnText = turnText,
})
