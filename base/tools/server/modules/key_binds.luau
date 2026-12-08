--!strict

-- ============================================================
-- The tool gun: keys that work your contraptions
-- ============================================================
-- Some things you build need a key to work them: a thruster fires
-- while you hold N, a winch reels in on M, and so on. Each one is
-- bound to whatever key was picked in the tool menu when you made
-- it, so you can have one set of thrusters on N and another on M.
--
-- Anything can be bound. Give `bind` the player, the key, whether
-- the key holds or toggles, and a function to call with `true`
-- (go) or `false` (stop). Thrusters are the first user; winches,
-- pulleys, and anything you add work the same way.
--
-- Your own game only tells the server about keys you've bound
-- (client/tool_menu.luau, section 7), which we keep in a player
-- value only you can see.
-- ============================================================

local Shared = require("../../shared/tools")

export type Binding = {
    owner: string,
    key: string,
    toggles: boolean,
    active: boolean,
    isAlive: () -> boolean,
    onChange: (active: boolean) -> (),
}

local bindings: { Binding } = {}

-- ============================================================
-- 1. Telling each player which keys they've bound
-- ============================================================
-- Bindings whose thing is gone (removed, destroyed) are dropped
-- here first.

local function forgetDead()
    for index = #bindings, 1, -1 do
        if not bindings[index].isAlive() then
            table.remove(bindings, index)
        end
    end
end

local function shareKeys(player: ServerPlayer)
    forgetDead()
    local keys: { JsonValue } = {}
    for _, binding in bindings do
        if binding.owner == player.matchId and not table.find(keys, binding.key) then
            table.insert(keys, binding.key)
        end
    end
    player:setValue("toolKeys", keys, { visibleTo = "owner" })
end

-- ============================================================
-- 2. Binding something to a key
-- ============================================================

local function bind(
    owner: ServerPlayer,
    key: string,
    toggles: boolean,
    isAlive: () -> boolean,
    onChange: (active: boolean) -> ()
): Binding
    local binding: Binding = {
        owner = owner.matchId,
        key = key,
        toggles = toggles,
        active = false,
        isAlive = isAlive,
        onChange = onChange,
    }
    table.insert(bindings, binding)
    shareKeys(owner)
    return binding
end

-- ============================================================
-- 3. Keys going down and up
-- ============================================================
-- Hold keys work while the key is down. Toggle keys flip on each
-- press and ignore letting go.

-- `owner` is the player's matchId: a button (server/gadgets.luau)
-- presses its maker's keys, whoever presses it.
local function changeOwnersKey(owner: string, key: string, isDown: boolean)
    for _, binding in bindings do
        if binding.owner == owner and binding.key == key and binding.isAlive() then
            local wanted = if binding.toggles then (if isDown then not binding.active else binding.active) else isDown
            if wanted ~= binding.active then
                binding.active = wanted
                binding.onChange(wanted)
            end
        end
    end
end

-- A spectator can't switch things on (they aren't in the world),
-- but letting go still switches them off.
local function changeKey(player: ServerPlayer, key: string, isDown: boolean)
    if not (isDown and player.isSpectating) then
        changeOwnersKey(player.matchId, key, isDown)
    end
end

Net.listen(Shared.KeyChanged, function(player, change)
    changeKey(player, change.key, change.isDown)
end)

Events.PlayerJoined:connect(shareKeys)

-- ============================================================
-- 4. Other mods' things
-- ============================================================
-- Another server mod's thing can be worked by its owner's keys too,
-- and by a Button, like the duplicator's contraption spawner:
--
--   Messages.post("tools:bind_key", { thing = entity.id, key = "N", toggles = false })
--
-- Each change is posted back as "tools:key_changed" { thing, active }.
-- Binding a thing again replaces its key, and a key of "" unbinds it.

local MOST_KEY_LETTERS = 32
local others: { [number]: Binding } = {}

local function bindOther(thing: ServerEntity, key: string, toggles: boolean)
    local before = others[thing.id]
    if before then
        before.isAlive = function()
            return false
        end
        others[thing.id] = nil
    end
    local owner = thing.owner
    if key == "" or not owner then
        return
    end
    local id = thing.id
    others[id] = bind(owner, key, toggles, function()
        return thing:isValid()
    end, function(active)
        Messages.post("tools:key_changed", { thing = id, active = active })
    end)
end

Messages.listen("tools:bind_key", function(data: JsonValue?, _from: string)
    local asked = if type(data) == "table" then data :: any else nil
    local thing = if asked and type(asked.thing) == "number" then Entities.get(asked.thing) else nil
    if thing and type(asked.key) == "string" and #asked.key <= MOST_KEY_LETTERS then
        bindOther(thing, asked.key, asked.toggles == true)
    end
end)

return table.freeze({
    bind = bind,
    shareKeys = shareKeys,
    press = changeOwnersKey,
})
