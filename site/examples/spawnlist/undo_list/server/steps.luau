--!strict

-- Four steps on your undo list: two crates spawned, welded, then
-- painted, each one the way a mod puts a step there (Undo.add).
-- The spawn menu's "What you've done" lists them, newest first.
for _, player in Players.all() do
    local small = Entities.spawn("crates:crate_small", vector.create(-0.4, 0.3, -3), { owner = player })
    Undo.add(player, { text = "Small crate", entities = { small }, undo = function()
        small:destroy()
    end })
    local large = Entities.spawn("crates:crate_large", vector.create(0.5, 0.55, -3), { owner = player })
    Undo.add(player, { text = "Large crate", entities = { large }, undo = function()
        large:destroy()
    end })
    local weld = Physics.weld(small, large)
    Undo.add(player, { text = "Weld", joints = { weld }, undo = function()
        weld:destroy()
    end })
    local before = large.color
    large.color = Color.new(0.2, 0.5, 0.9)
    Undo.add(player, { text = "Paint", entities = { large }, undo = function()
        large.color = before
    end })
end
