--!strict

-- Things a player keeps stay on this map from one session to the next: look at one and type
-- keep in the console. Shows saving entities (Entities.save), keeping the save in the server's
-- database (Database), and bringing it back (Entities.restore) when the session starts.

local KEPT_TAG = "kept_things:kept"
local NO_MAP = "no_map"

local saves = Database.table("saves")

local function mapId(): string
    local session = Session.current()
    return if session then session.map.id else NO_MAP
end

-- The session is ending (a map change, or the server stopping): everything is still in the
-- world, so save what's kept. vector.zero as the origin keeps each thing's own place.
Events.SessionEnding:connect(function()
    local kept = Entities.withTag(KEPT_TAG)
    saves:set(mapId(), Entities.save(kept, { origin = vector.zero }))
end)

-- Every mod has loaded and the map is in place: bring back what was kept here. A save can name
-- a model whose mod is gone; skipMissing leaves those out instead of refusing the whole save.
Events.SessionStarted:connect(function()
    local saved = saves:get(mapId())
    if saved == nil then
        return
    end
    local restored = Entities.restore(saved, { skipMissing = true })
    if restored.problem then
        Log.warn(`What was kept couldn't come back: {restored.problem}`)
        return
    end
    Log.info(`{#restored.entities} kept things are back.`)
end)

Console.command("keep", { help = "keep: what you're looking at stays here next time" }, function(caller)
    local target = if caller then Use.targetOf(caller) else nil
    if caller and target and target:allows(caller) then
        target:addTag(KEPT_TAG)
    end
end)
