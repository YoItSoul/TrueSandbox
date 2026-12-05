--!strict

-- ============================================================
-- The tool gun: putting a thing back as it was
-- ============================================================
-- Most tools change a few things about an object: its color, its
-- mass, its light, a value, a tag. To undo one exactly, we look at
-- those before the change, and undo sets them back. A field that
-- was nil goes back to nil, a value that wasn't there is removed,
-- and a tag goes back on or off.
--
--   PutBack.change(player, "Weight", object, { fields = { "mass" } }, function()
--       object.mass = 50
--   end)
--
-- `values` and `tags` name the object's values and tags the change
-- may touch, and `after` runs once undo has set everything back, for
-- what follows from them (a trail that should stop playing).
-- ============================================================

export type Touches = {
    fields: { string }?,
    values: { string }?,
    tags: { string }?,
    after: ((object: ServerEntity) -> ())?,
}

type Before = { fields: { [string]: any }, values: { [string]: any }, tags: { [string]: boolean } }

local function look(object: ServerEntity, touches: Touches): Before
    local before: Before = { fields = {}, values = {}, tags = {} }
    for _, field in touches.fields or {} do
        before.fields[field] = (object :: any)[field]
    end
    for _, key in touches.values or {} do
        before.values[key] = object:getValue(key)
    end
    for _, tag in touches.tags or {} do
        before.tags[tag] = object:hasTag(tag)
    end
    return before
end

local function setField(object: ServerEntity, field: string, value: any)
    pcall(function()
        (object :: any)[field] = if field == "soft" and value == nil then false else value
    end)
end

local function setTag(object: ServerEntity, tag: string, isOn: boolean)
    if isOn then
        object:addTag(tag)
    else
        object:removeTag(tag)
    end
end

local function restore(object: ServerEntity, touches: Touches, before: Before)
    for _, field in touches.fields or {} do
        setField(object, field, before.fields[field])
    end
    for _, key in touches.values or {} do
        local value = before.values[key]
        if value == nil then
            object:removeValue(key)
        else
            object:setValue(key, value)
        end
    end
    for _, tag in touches.tags or {} do
        setTag(object, tag, before.tags[tag])
    end
    if touches.after then
        touches.after(object)
    end
end

-- Makes the change, and puts it on the player's undo list as `text`.
local function change(player: ServerPlayer, text: string, object: ServerEntity, touches: Touches, make: () -> ())
    local before = look(object, touches)
    make()
    Undo.add(player, {
        text = text,
        entities = { object },
        undo = function()
            if object:isValid() then
                restore(object, touches, before)
            end
        end,
    })
end

return table.freeze({ change = change })
