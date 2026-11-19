--!strict

-- ============================================================
-- The body you wear
-- ============================================================
-- Players wear the Spec Ops soldier when that licensed pack ships, in
-- one of the outfits its spawn list offers (each item chooses the
-- soldier's parts and their colors), or else the operator body from
-- the licensed weapons pack, instead of the plain stand-in shape.
--
-- Anyone can pick their own body instead: any body in the spawn
-- list's Ragdolls (an item that spawns a rig as a ragdoll), asked for
-- by the item's full id. The spawn menu's right-click "Wear as your
-- body" asks for it on the client with
--   Messages.post("base:wear", { item = "bodies:robot" })
-- and client/bodies.luau passes it on. The server checks the item is
-- on the list, is a body, and that this player may use it, then
-- dresses them as the item says, outfit and colors too. The body
-- stays when they die and come back.
--
-- A game mode that dresses everyone itself (teams in uniforms, say)
-- turns picking off on the server:
--   Messages.post("base:bodies", { choosing = false })
-- ============================================================

local Shared = require("../shared/base")

local SOLDIER = "soldier_03:soldier"
local OPERATOR = "kinemation_weapons:operator_body"
-- One change a second is plenty for a person, and keeps a cheating
-- client from making everyone's game redraw a body every frame.
local WEAR_SECONDS = 1

local bodies = { choosing = true }
local woreAt: { [string]: number } = {}

Messages.takeSettings("base:bodies", bodies)

local function wear(player: ServerPlayer, item: SpawnItem)
    player.body = item.spawns
    for part, choice in item.parts or {} do
        player:setBodyPart(part, choice)
    end
    for part, color in item.partColors or {} do
        player:setBodyPartColor(part, color)
    end
end

local function soldierOutfits(): { SpawnItem }
    local outfits = {}
    if not Mod.isLoaded("soldier_03") then
        return outfits
    end
    for _, item in Spawnlist.all() do
        if item.spawns == SOLDIER then
            table.insert(outfits, item)
        end
    end
    return outfits
end

local function dress(player: ServerPlayer)
    local outfits = soldierOutfits()
    if #outfits > 0 then
        wear(player, outfits[math.random(1, #outfits)])
    elseif Mod.isLoaded("kinemation_weapons") then
        player.body = OPERATOR
    end
end

Events.PlayerSpawned:connect(function(player)
    if player.body == nil then
        dress(player)
    end
end)

-- ------------------------------------------------------------
-- Picking a body
-- ------------------------------------------------------------

local function listed(id: string): SpawnItem?
    for _, item in Spawnlist.all() do
        if item.id == id then
            return item
        end
    end
    return nil
end

local function isBody(item: SpawnItem): boolean
    local model = if item.spawns then Models.get(item.spawns) else nil
    return item.ragdoll and model ~= nil and model.kind == "rig"
end

-- Why this player can't wear the item now, or nil when they can.
local function refusal(player: ServerPlayer, item: SpawnItem?): string?
    if not bodies.choosing then
        return "This game picks your body for you."
    elseif item == nil or not isBody(item) then
        return "That isn't a body you can wear."
    elseif not Spawnlist.canUse(item, player) then
        return "You can't use that here."
    elseif Timers.now() - (woreAt[player.matchId] or -math.huge) < WEAR_SECONDS then
        return "Wait a moment before changing again."
    end
    return nil
end

Net.listen(Shared.Wear, function(player, data)
    local item = listed(data.item)
    local reason = refusal(player, item)
    if item and reason == nil then
        woreAt[player.matchId] = Timers.now()
        wear(player, item)
    end
    Net.sendTo(Shared.Wore, player, {
        item = data.item,
        worn = reason == nil,
        reason = reason or "",
    })
end)

Events.PlayerLeft:connect(function(player)
    woreAt[player.matchId] = nil
end)
