--!strict

-- ============================================================
-- Traitor: the gear shop
-- ============================================================
-- Traitors and the inspector press C (change it in the settings
-- window) to open the shop and spend their marks. To buy:
--   * Mouse: click a card to pick it, then click it again, or press
--     Buy.
--   * Keyboard: 1 to 9 pick the first to ninth card, and the same
--     number again buys it, as the card says ("Press again to buy").
--     The arrow keys pick, with the white focus ring on the picked
--     card, and Enter buys it. Escape closes the shop, and only the
--     shop: the pause menu is told the press was ours.
--   * Controller: left and right pick, A buys the picked card, and
--     B closes.
-- Buying only asks. The server checks your role, that you're alive
-- and playing, your marks, and that you don't carry one already,
-- then answers in a few words, shown at the bottom of the screen
-- (client/modules/gear_toast.luau). With hints on, the answer also
-- says which key takes the gear out: "Got the decoy · it's on 5".
-- The shop stays open, so you can buy more. Cards for gear you
-- carry say "You have it", and pressing them asks for nothing.
--
-- The window itself is client/modules/gear_window.luau.
-- ============================================================

local Gear = require("../shared/gear")
local GearSlotKey = require("./modules/gear_slot_key")
local GearToast = require("./modules/gear_toast")
local GearWindow = require("./modules/gear_window")
local GearWords = require("./modules/gear_words")
local Shared = require("../shared/traitor")
-- The quiet pistol, defined on both sides.
require("../shared/gear_weapons")

local NUMBER_KEYS: { KeyName } =
    table.freeze({ "1", "2", "3", "4", "5", "6", "7", "8", "9" } :: { KeyName })
local BUYING_ROLES = table.freeze({ traitor = true, inspector = true } :: { [string]: boolean })

local menuAction = Input.action("traitor_gear", {
    keys = { "C" },
    title = "Gear menu",
    category = "Traitor",
})

-- What the window shows. `bought` lists the titles of what you've
-- bought this round, and `owned` the gear you carry now.
local view: GearWindow.View = {
    role = "",
    items = {},
    marks = 0,
    picked = 1,
    bought = {},
    owned = {},
}
local window: GearWindow.Window? = nil

local function role(): string?
    local value = if LocalPlayer:isValid() then LocalPlayer:getValue("traitor:role") else nil
    return if type(value) == "string" then value else nil
end

local function marks(): number
    return if LocalPlayer:isValid() then LocalPlayer:getValue("traitor:marks", 0) else 0
end

local function carries(item: Gear.Item): boolean
    return LocalPlayer:isValid() and LocalPlayer:hasWeapon(item.name)
end

-- What you carry changes when you buy, use, drop, or pick up gear.
-- There's no event for it, so the open shop checks each frame.
local function isOwnedOutdated(): boolean
    for _, item in view.items do
        if (view.owned[item.name] == true) ~= carries(item) then
            return true
        end
    end
    return false
end

local function itemsFor(buyer: string): { Gear.Item }
    local items = {}
    for _, item in Gear.ITEMS do
        if item.role == buyer then
            table.insert(items, item)
        end
    end
    return items
end

-- ============================================================
-- 1. Picking and buying
-- ============================================================

local function showView()
    view.marks = marks()
    for _, item in view.items do
        view.owned[item.name] = carries(item)
    end
    if window then
        window.show(view)
    end
end

local function ask(index: number)
    local item = view.items[index]
    if item and not view.owned[item.name] then
        Net.send(Gear.Buy, { item = item.name })
    end
end

local function pick(index: number)
    view.picked = math.clamp(index, 1, math.max(#view.items, 1))
    showView()
    if window then
        window.focusPicked()
    end
end

-- Pressing a card picks it; pressing the picked card buys it.
local function pressCard(index: number)
    if index == view.picked then
        ask(index)
    else
        pick(index)
    end
end

-- ============================================================
-- 2. Opening and closing
-- ============================================================

local function close()
    if window then
        window.destroy()
        window = nil
    end
end

local function open(buyer: string)
    close()
    view.role = buyer
    view.items = itemsFor(buyer)
    view.picked = math.clamp(view.picked, 1, math.max(#view.items, 1))
    showView()
    local opened = GearWindow.open(view, {
        card = pressCard,
        buy = function()
            ask(view.picked)
        end,
        close = close,
    })
    window = opened
    opened.focusPicked()
end

-- Pressed with no shop to open, the key says why instead of doing
-- nothing, in the same note the server's answers use.
menuAction.pressed:connect(function()
    local buyer = role()
    if window then
        close()
    elseif buyer and BUYING_ROLES[buyer] then
        open(buyer)
    elseif buyer then
        GearToast.show("Only traitors and the inspector have gear.", false)
    else
        GearToast.show("Gear opens once the round starts.", false)
    end
end)

-- Escape closes the shop without opening the pause menu behind it
-- (base:escape_taken, base/base/client/pause_menu.luau).
local function closeOnBack()
    if window then
        Messages.post("base:escape_taken", { by = "traitor_gear" })
        close()
    end
end

Input.action("pause").pressed:connect(closeOnBack)
Input.action("ui_cancel").pressed:connect(closeOnBack)

-- ============================================================
-- 3. Keys while the shop is open
-- ============================================================

for number, key in NUMBER_KEYS do
    local buyKey = Input.action(`traitor_gear_{number}`, {
        keys = { key },
        title = `Buy gear {number}`,
        category = "Traitor",
    })
    buyKey.pressed:connect(function()
        if window and view.items[number] then
            pressCard(number)
        end
    end)
end

Input.action("ui_left").pressed:connect(function()
    if window then
        pick(view.picked - 1)
    end
end)

Input.action("ui_right").pressed:connect(function()
    if window then
        pick(view.picked + 1)
    end
end)

-- ============================================================
-- 4. The server's answers, and the round
-- ============================================================

-- "Got the decoy", and with hints on, the key that takes it out.
local function answerText(answer: { item: string, isBought: boolean, text: string }): string
    local showsKey = answer.isBought and Accessibility.current().hints
    local key = if showsKey then GearSlotKey.keyFor(answer.item) else nil
    return if key then GearWords.gotOnKey(answer.text, key) else answer.text
end

Net.listen(Gear.Bought, function(answer)
    local item = Gear.find(answer.item)
    if answer.isBought and item then
        table.insert(view.bought, item.title)
    end
    GearToast.show(answerText(answer), answer.isBought)
    showView()
end)

-- A new round starts with nothing bought.
Net.listen(Shared.Round, function(round)
    if round.phase ~= Shared.PLAYING then
        table.clear(view.bought)
        close()
    end
end)

-- The shop closes when you die or stop being a buyer, and shows
-- your marks and what you carry again whenever they change.
Events.Update:connect(function()
    if not window then
        return
    end
    if not LocalPlayer.isAlive or role() ~= view.role then
        close()
    elseif marks() ~= view.marks or isOwnedOutdated() then
        showView()
    end
end)
