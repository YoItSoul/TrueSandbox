--!strict

-- ============================================================
-- The tool gun: Permanent
-- ============================================================
-- Keeps a prop on this map. It comes back every time the map
-- starts, where it was, frozen or not as it was, with its color,
-- material, and values.
--
--   Left click   -> keeps the prop you aim at
--   Right click  -> stops keeping it; it stays for now, as yours
--
-- Only players with the "tools:permanent" permission may use it:
-- admins, unless admin.toml gives it to another rank. A kept prop
-- belongs to nobody and carries the "map" tag, so nobody can grab,
-- tool, or remove it until someone with the permission stops
-- keeping it.
--
-- Each kept prop is one record in this mod's Database, in the
-- "permanent_props" table: its map, and its own Entities.save. The
-- prop carries the record's key in a value only the server sees,
-- "tools:permanent", which comes back with it.
-- ============================================================

local MARK = "tools:permanent"
local MAP_TAG = "map"
local PAGE = 1000
-- How far either side of a caught surface we look for a kept prop.
local SURFACE_GAP = 0.05

local KEEPING = Permissions.define("permanent", {
    description = "Keep props on a map, so they come back every time it starts",
    default = "admin",
})

local kept = Database.table("permanent_props", { indexes = { "map" } })
local made = 0

local function mapId(): string?
    local session = Session.current()
    return if session then session.map.id else nil
end

local function tell(player: ServerPlayer, text: string)
    Messages.post("chat:tell", { matchId = player.matchId, text = text })
end

local function mayKeep(player: ServerPlayer): boolean
    if Permissions.has(player, KEEPING) then
        return true
    end
    tell(player, "You can't make things permanent here.")
    return false
end

-- ============================================================
-- 1. Keeping, and letting go
-- ============================================================

local function letGo(prop: ServerEntity, owner: ServerPlayer?)
    prop:removeTag(MAP_TAG)
    prop:removeValue(MARK)
    prop.owner = owner
end

local function keep(player: ServerPlayer, prop: ServerEntity)
    local map = mapId()
    if not map then
        return
    end
    made += 1
    local mark = `{map}:{os.time()}-{prop.id}-{made}`
    local owner = prop.owner
    prop.owner = nil
    prop:addTag(MAP_TAG)
    prop:setValue(MARK, mark, { visibleTo = "server" })
    local saved = Entities.save({ prop }, { origin = vector.zero })
    local written = kept:set(mark, { map = map, saved = saved :: any })
    if written.problem then
        letGo(prop, owner)
        tell(player, `That couldn't be kept: {written.problem}`)
    end
end

-- Nobody may change a kept prop, so the tool gun can't catch one:
-- the tool aims at anything, and we find the prop on the surface it
-- caught.
local function keptAt(catch: ToolCatch): ServerEntity?
    local hit = Physics.raycast(catch.point + catch.normal * SURFACE_GAP, -catch.normal, { range = 2 * SURFACE_GAP })
    local prop = if hit then hit.entity else nil
    return if prop and type(prop:getValue(MARK)) == "string" then prop else nil
end

local function stopKeeping(player: ServerPlayer, prop: ServerEntity)
    local removed = kept:remove(prop:getValue(MARK) :: string)
    if removed.problem then
        tell(player, `That's still kept: {removed.problem}`)
        return
    end
    letGo(prop, player)
end

Tools.onUse("permanent", function(player, catches)
    local prop = catches[1].entity
    if prop and mayKeep(player) then
        keep(player, prop)
    end
end)

Tools.onRightUse("permanent", function(player, catch)
    local prop = keptAt(catch)
    if prop and mayKeep(player) then
        stopKeeping(player, prop)
    end
end)

-- ============================================================
-- 2. Coming back when the map starts
-- ============================================================
-- A prop already in the world, after this mod reloads, isn't
-- brought back twice.

local function marksInWorld(): { [string]: boolean }
    local found: { [string]: boolean } = {}
    for _, entity in Entities.withTag(MAP_TAG) do
        local mark = entity:getValue(MARK)
        if type(mark) == "string" then
            found[mark] = true
        end
    end
    return found
end

local function bringBack(record: DatabaseRecord)
    local value = record.value :: any
    local saved = if type(value) == "table" then value.saved else nil
    local result = Entities.restore(saved, { skipMissing = true })
    if result.problem then
        Log.warn(`A permanent prop couldn't come back: {result.problem}`)
    end
end

Events.SessionStarted:connect(function()
    local map = mapId()
    if not map then
        return
    end
    local present = marksInWorld()
    local offset = 0
    repeat
        local page = kept:find({ where = { map = map }, limit = PAGE, offset = offset })
        for _, record in page do
            if not present[record.key] then
                bringBack(record)
            end
        end
        offset += #page
    until #page < PAGE
end)

return table.freeze({})
