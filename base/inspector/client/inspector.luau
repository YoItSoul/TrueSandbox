--!strict

-- ============================================================
-- The Inspector
-- ============================================================
-- Type `inspector` in the console (the key under Escape), then
-- look at anything. A card shows what it is:
-- its model and id, which mod made it, its tags, mass, the surface
-- of the face you look at, position, turn, speed, and what it's
-- welded, roped, or hinged to. Players show their name, health, and
-- weapon instead, and the map the surface you look at.
--
-- On the thing itself you'll see its own axes (red X, green Y,
-- blue Z) and a line to everything it's joined to.
--
-- `inspector_copy` copies the card, to paste into code or a bug
-- report. `inspector_mod` opens the game's Mods window at the mod
-- that made what you're looking at: what it does, where its files
-- are, and its guide, which says how a mod of your own can change
-- it. `inspector` again turns it off.
--
-- `inspector` is an action too, with no key to start with: put it
-- on a key in Settings, Keys ("Mod tools"), and the card names
-- that key instead of the command. Copying and opening the Mods
-- window aren't: they only work right after the player presses
-- Enter on a mod's own command or clicks its own widget, never
-- after a key a server's mod could hear too, so the other two
-- stay commands.
--
-- The card has no buttons on purpose: buttons free the mouse, and
-- you need the mouse to keep looking around. To look closer,
-- `inspector_pin` pins what you look at in a window, as a tree you
-- open and close: what it is, where, its body, looks, tags, and
-- joints, and opening a joint pins the thing at its other end
-- (client/modules/pinned.luau). That window frees the mouse; Done
-- or `inspector_pin` again closes it. It works with the card off
-- too.
--
-- It's built only from the public API: Physics.raycast finds what
-- you look at, Physics.jointsOf lists its joints, Lines.draw
-- draws the lines, UI.copy copies, UI.openMods opens the Mods
-- window.
-- ============================================================

local Pinned = require("./modules/pinned")

-- ============================================================
-- 1. Settings
-- ============================================================

local REACH = 60 -- meters
local AXIS_LENGTH = 0.8 -- meters
local AXES = {
    { direction = vector.create(1, 0, 0), color = { r = 1, g = 0.3, b = 0.3, a = 1 } },
    { direction = vector.create(0, 1, 0), color = { r = 0.3, g = 1, b = 0.4, a = 1 } },
    { direction = vector.create(0, 0, 1), color = { r = 0.35, g = 0.6, b = 1, a = 1 } },
}
local JOINT_COLORS = {
    weld = { r = 1, g = 1, b = 1, a = 1 },
    rope = { r = 1, g = 0.8, b = 0.3, a = 1 },
    hinge = { r = 0.3, g = 0.9, b = 1, a = 1 },
}

local isOn: boolean = false
local cardText = ""
local lookedAtMod: string? = nil

-- ============================================================
-- 2. Writing the card
-- ============================================================

local function round(value: number, places: number): string
    return string.format(`%.{places}f`, value)
end

local function describeVector(value: vector, places: number): string
    return `{round(value.x, places)}, {round(value.y, places)}, {round(value.z, places)}`
end

local function playerFor(entity: Entity): Player?
    for _, player in Players.all() do
        if player.id == entity.id then
            return player
        end
    end
    return nil
end

local function jointLines(entity: Entity): { string }
    local lines = {}
    for _, joint in Physics.jointsOf(entity) do
        local other = if joint.first.id == entity.id then joint.second else joint.first
        table.insert(lines, `  {joint.kind} to #{other.id} {other.model}`)
    end
    return lines
end

local function surfaceText(surface: string?): string
    return surface or "none named"
end

local function propCard(entity: Entity, distance: number, surface: string?): { string }
    local tags = entity.tags
    local lines = {
        `{entity.model}   #{entity.id}`,
        `From: {entity.mod or "the game"}{if entity.owner then `, spawned by {entity.owner.shownName}` else ""}`,
        `Tags: {if #tags == 0 then "none" else table.concat(tags, ", ")}`,
        `Mass: {round(entity.mass, 1)} kg   Frozen: {if entity.frozen then "yes" else "no"}   Surface: {surfaceText(surface)}`,
        `Position: {describeVector(entity.position, 2)}`,
        `Turned: {describeVector(entity.rotation, 0)} degrees`,
        `Speed: {round(vector.magnitude(entity.velocity), 1)} m/s   Distance: {round(distance, 1)} m`,
    }
    local joints = jointLines(entity)
    table.insert(lines, if #joints == 0 then "Joints: none" else "Joints:")
    for _, line in joints do
        table.insert(lines, line)
    end
    return lines
end

local function playerCard(player: Player, distance: number): { string }
    local weapon = player.activeWeapon
    return {
        `{player.shownName}   #{player.id}`,
        `Health: {round(player.health, 0)} / {round(player.maxHealth, 0)}{if player.isAlive then "" else "   (down)"}`,
        `Holding: {if weapon then weapon.name else "nothing"}`,
        `Walk {round(player.walkSpeed, 1)}  Run {round(player.runSpeed, 1)}  Jump {round(player.jumpHeight, 1)}`,
        `Position: {describeVector(player.position, 2)}   Distance: {round(distance, 1)} m`,
    }
end

-- ============================================================
-- 3. Lines on the thing you look at
-- ============================================================

local function drawAxes(entity: Entity)
    for _, axis in AXES do
        local tip = entity.position + entity:toWorldDirection(axis.direction) * AXIS_LENGTH
        Lines.draw(entity.position, tip, { width = 0.012, color = axis.color, onTop = true })
    end
end

local function drawJoints(entity: Entity)
    for _, joint in Physics.jointsOf(entity) do
        local other = if joint.first.id == entity.id then joint.second else joint.first
        local color = JOINT_COLORS[joint.kind] or JOINT_COLORS.weld
        Lines.draw(entity.position, other.position, { width = 0.008, color = color, onTop = true })
    end
end

-- ============================================================
-- 4. The card and the keys
-- ============================================================
-- A window on the right in the game's soft look. Its first line
-- (what it is, and its id) is the heading; the rest is the
-- theme's small text, in the main text color so it reads well on
-- the window. The window fits what's in it, growing and shrinking
-- as you look at different things. It hangs from a fixed top
-- (anchor = "top_right"), so only its bottom edge moves and the
-- heading stays put as you look around.

local CARD_WIDTH = 520
local CARD_TOP = 240

local theme = UI.getTheme()
local inside = CARD_WIDTH - 2 * theme.sizes.gapHuge
local card = UI.panel({
    anchor = "top_right",
    offset = vector.create(-theme.sizes.gapLarge, CARD_TOP, 0),
    gap = theme.sizes.gapSmall,
    width = CARD_WIDTH,
    visible = false,
})
local heading = UI.label({ parent = card, text = "", role = "heading", width = inside })
local details = UI.label({
    parent = card,
    text = "",
    role = "small",
    color = theme.colors.text,
    width = inside,
})
local keys = UI.label({ parent = card, text = "", rich = true, role = "small", width = inside })

local function showCard(lines: { string })
    heading.text = lines[1] or ""
    details.text = table.concat(lines, "\n", 2)
    details.visible = #lines > 1
end

local CATEGORY = "Mod tools"

local INSPECT = "inspector"
local COPY = "inspector_copy"
local SHOW_MOD = "inspector_mod"
local PIN = "inspector_pin"

local inspectKey = Input.action(INSPECT, {
    title = "Inspect what you look at",
    category = CATEGORY,
})
local pinAction = Input.action(PIN, {
    title = "Pin what you look at in the inspector",
    category = CATEGORY,
})

-- The commands to type, and the key that turns it off, drawn as the
-- player sees it (rich text). With no key there, the command.
local function keyHelp(): string
    local copy = `{COPY} copies this card`
    local showMod = `{SHOW_MOD} shows its mod`
    local pinKey = if pinAction.keyText then `<key={PIN}>` else PIN
    local pin = `{pinKey} pins it`
    local key = if inspectKey.keyText then `<key={INSPECT}>` else INSPECT
    local turnOff = `{key} turns it off`
    return table.concat({ copy, showMod, pin, turnOff }, "  ·  ")
end

local function toggle()
    isOn = not isOn
    card.visible = isOn
    keys.text = keyHelp()
    keys.visible = Accessibility.current().hints
end

local function copyCard()
    if isOn and cardText ~= "" then
        UI.copy(cardText)
        Log.info("Inspector card copied.")
    end
end

-- "Where is this from?" Things a mod spawned know which mod
-- that was (entity.mod). The Mods window is the game's own, so
-- we only ask for it, right after the Enter that ran our command,
-- and it opens on that mod.
local function showMod()
    if isOn and lookedAtMod then
        UI.openMods(lookedAtMod)
    end
end

-- Pins what you look at, or closes the pinned window.
local pinned = Pinned.build()

local function lookedAt(): Entity?
    local hit = Physics.raycast(LocalPlayer.eyePosition, LocalPlayer.lookDirection, { range = REACH, ignore = { LocalPlayer } })
    return if hit then hit.entity else nil
end

local function pinOrClose()
    if pinned.isOpen() then
        pinned.close()
        return
    end
    local entity = lookedAt()
    if entity then
        pinned.pin(entity)
    else
        Log.info("Look at something to pin it.")
    end
end

-- Another mod can pin a thing too, like a tutorial showing what a
-- contraption is made of: Messages.post("inspector:pin", { id = thing.id }).
Messages.listen("inspector:pin", function(data: any)
    local id = if type(data) == "table" then data.id else nil
    local entity = if type(id) == "number" then Entities.get(id) else nil
    if entity then
        pinned.pin(entity)
    end
end)

pinAction.pressed:connect(pinOrClose)
Console.command(PIN, { help = "inspector_pin: pins what you look at in a window, as a tree" }, pinOrClose)

inspectKey.pressed:connect(toggle)
Console.command(
    INSPECT,
    { help = "inspector: shows what you look at, who made it, and its joints" },
    toggle
)
Console.command(COPY, { help = "inspector_copy: copies the inspector's card" }, copyCard)
Console.command(SHOW_MOD, {
    help = "inspector_mod: opens the Mods window at the mod that made what you inspect",
}, showMod)

Events.Update:connect(function()
    pinned.draw()
    card.visible = isOn and not pinned.isOpen()
    if not isOn or pinned.isOpen() then
        return
    end
    local hit = Physics.raycast(
        LocalPlayer.eyePosition,
        LocalPlayer.lookDirection,
        { range = REACH, ignore = { LocalPlayer } }
    )
    local entity = if hit then hit.entity else nil
    lookedAtMod = if entity then entity.mod else nil
    if not hit then
        cardText = ""
        showCard({ "Look at something." })
        return
    elseif not entity then
        local lines = { "The map", `Surface: {surfaceText(hit.surface)}   Distance: {round(hit.distance, 1)} m` }
        cardText = table.concat(lines, "\n")
        showCard(lines)
        return
    end
    local player = playerFor(entity)
    local lines = if player
        then playerCard(player, hit.distance)
        else propCard(entity, hit.distance, hit.surface)
    cardText = table.concat(lines, "\n")
    showCard(lines)
    drawAxes(entity)
    drawJoints(entity)
end)
