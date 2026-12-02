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
-- in the game's settings window. The hint bar draws each key as the
-- player sees it (UI.keyIcon), for what they last played with, and
-- says in words what has no key of its own, like "Click".
-- ============================================================

local CATEGORY = "Main menu"

local previous = Input.action("main_menu_previous", {
    buttons = { "LeftShoulder" },
    title = "Previous page or tab",
    category = CATEGORY,
})
local following = Input.action("main_menu_next", {
    buttons = { "RightShoulder" },
    title = "Next page or tab",
    category = CATEGORY,
})
local play = Input.action("main_menu_play", {
    buttons = { "Start" },
    title = "Play",
    category = CATEGORY,
})
local search = Input.action("main_menu_search", {
    buttons = { "X" },
    title = "Search a list",
    category = CATEGORY,
})
local pageUp = Input.action("main_menu_page_up", {
    keys = { "PageUp" },
    buttons = { "LeftTrigger" },
    title = "A screen up in a list",
    category = CATEGORY,
})
local pageDown = Input.action("main_menu_page_down", {
    keys = { "PageDown" },
    buttons = { "RightTrigger" },
    title = "A screen down in a list",
    category = CATEGORY,
})
local choose = Input.action("ui_accept")
local back = Input.action("ui_cancel")
local more = Input.action("menu_secondary")

-- How a hint shows its keys: words first, like "Click or", then the
-- actions whose keys are drawn as icons.
export type Keys = { words: string?, actions: { string } }
export type Hint = { words: string?, actions: { string }, does: string }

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

-- These actions' keys, drawn as icons. nil when one of them has no
-- key on the device in use, so the hint is left out.
local function drawn(...: InputAction): Keys?
    local names = {}
    for _, action in { ... } do
        if not action.keyText then
            return nil
        end
        table.insert(names, action.name)
    end
    return { actions = names }
end

local function said(words: string): Keys
    return { words = words, actions = {} }
end

-- What to show for each key here, for the device in use. nil when it
-- has no key there.
local function keys(): {
    move: Keys?,
    choose: Keys?,
    back: Keys?,
    pages: Keys?,
    play: Keys?,
    more: Keys?,
    search: Keys?,
}
    if not isController() then
        local enter = drawn(choose)
        return {
            move = said("Arrow keys"),
            choose = if enter then { words = "Click or", actions = enter.actions } else said("Click"),
            back = drawn(back),
            pages = nil,
            play = nil,
            more = said("Right-click"),
            search = said("Type"),
        }
    end
    return {
        move = nil,
        choose = drawn(choose),
        back = drawn(back),
        pages = drawn(previous, following),
        play = drawn(play),
        more = drawn(more),
        search = drawn(search),
    }
end

local function markOn(thing: string): string?
    if not isController() then
        return `Right-click {thing}`
    end
    local key = more.keyText
    return if key then `Press {key} on {thing}` else nil
end

-- Adds a hint when its key has something to show here.
local function add(hints: { Hint }, shown: Keys?, does: string)
    if shown then
        table.insert(hints, { words = shown.words, actions = shown.actions, does = does })
    end
end

return table.freeze({ bind = bind, keys = keys, add = add, isController = isController, markOn = markOn })
