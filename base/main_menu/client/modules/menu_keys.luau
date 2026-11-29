--!strict

-- ============================================================
-- The main menu: its keys, and what to call them
-- ============================================================
-- The same keys do the same things on every screen of the menu:
--
--   A, Enter, a click   choose what has the focus
--   B, Escape           back one step (a picker closes, a page
--                       goes back to Play, and Play, the top,
--                       asks if you're done for now)
--   LB and RB           the previous and next page, or a picker's
--                       previous and next tab
--   Start               Play, from anywhere on Play
--   Y, a right-click    a favorite in a picker; forget a game in
--                       Play again
--   X                   search, in a picker
--   LT and RT, Page Up and Page Down   a picker's screen at a time
--   the mouse wheel     a picker's line at a time
--
-- They're named actions (Input.action), so players can change them
-- in the game's settings window. The hint bar names each key for
-- what the player last played with, from the action's keyText.
-- ============================================================

local CATEGORY = "Main menu"

local previous = Input.action("main_menu_previous", {
    buttons = { "LeftShoulder" },
    label = "Previous page or tab",
    category = CATEGORY,
})
local following = Input.action("main_menu_next", {
    buttons = { "RightShoulder" },
    label = "Next page or tab",
    category = CATEGORY,
})
local play = Input.action("main_menu_play", {
    buttons = { "Start" },
    label = "Play",
    category = CATEGORY,
})
local search = Input.action("main_menu_search", {
    buttons = { "X" },
    label = "Search a list",
    category = CATEGORY,
})
local pageUp = Input.action("main_menu_page_up", {
    keys = { "PageUp" },
    buttons = { "LeftTrigger" },
    label = "A screen up in a list",
    category = CATEGORY,
})
local pageDown = Input.action("main_menu_page_down", {
    keys = { "PageDown" },
    buttons = { "RightTrigger" },
    label = "A screen down in a list",
    category = CATEGORY,
})
local choose = Input.action("ui_accept")
local back = Input.action("ui_cancel")
local more = Input.action("menu_secondary")

export type Hint = { key: string, does: string }

export type Actions = {
    previous: () -> (),
    following: () -> (),
    play: () -> (),
    search: () -> (),
    pageUp: () -> (),
    pageDown: () -> (),
}

local function bind(actions: Actions)
    previous.pressed:connect(actions.previous)
    following.pressed:connect(actions.following)
    play.pressed:connect(actions.play)
    search.pressed:connect(actions.search)
    pageUp.pressed:connect(actions.pageUp)
    pageDown.pressed:connect(actions.pageDown)
end

local function isController(): boolean
    return Input.lastDevice() == "controller"
end

local function pair(first: InputAction, second: InputAction): string?
    local one, two = first.keyText, second.keyText
    return if one and two then `{one} {two}` else nil
end

-- What to call each key here, for the device in use. nil when it
-- has no key there.
local function words(): {
    move: string?,
    choose: string?,
    back: string?,
    pages: string?,
    play: string?,
    more: string?,
    search: string?,
}
    if not isController() then
        local enter = choose.keyText
        return {
            move = "Arrow keys",
            choose = if enter then `Click or {enter}` else "Click",
            back = back.keyText,
            pages = nil,
            play = nil,
            more = "Right-click",
            search = "Type",
        }
    end
    return {
        move = nil,
        choose = choose.keyText,
        back = back.keyText,
        pages = pair(previous, following),
        play = play.keyText,
        more = more.keyText,
        search = search.keyText,
    }
end

local function markOn(thing: string): string?
    if not isController() then
        return `Right-click {thing}`
    end
    local key = more.keyText
    return if key then `Press {key} on {thing}` else nil
end

-- Adds a hint when its key has a name here.
local function add(hints: { Hint }, key: string?, does: string)
    if key then
        table.insert(hints, { key = key, does = does })
    end
end

return table.freeze({ bind = bind, words = words, add = add, isController = isController, markOn = markOn })
