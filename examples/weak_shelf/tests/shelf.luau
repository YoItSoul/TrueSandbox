--!strict

-- Tests for the shelf (see "Test your mod" in the docs). Run them with
--   godot --headless --path <game folder> -- --test-mods examples/weak_shelf
-- This file gets a fresh server game with the mod and crates loaded, so
-- the shelf is already up and crates are already dropping. Cases run in
-- order, in the same world.

Tests.case("the shelf starts welded to its post", function(test)
    local post = Entities.withTag("post")[1]
    if not post then
        test:fail("there's no post")
        return
    end
    test:check(post.frozen, "the post should be frozen")
    test:equal(#Physics.jointsOf(post), 1, "welds on the post")
end)

-- This one waits in game time, so it ends when it calls done.
Tests.case("falling crates snap it, and then they stop", function(test)
    Events.JointBroken:once(function(broken)
        test:equal(broken.reason, "overload")
        local crates = #Entities.withTag("dropped")
        test:after(5, function()
            test:equal(#Entities.withTag("dropped"), crates, "crates after the shelf snapped")
            test:done()
        end)
    end)
end, { seconds = 90 })
