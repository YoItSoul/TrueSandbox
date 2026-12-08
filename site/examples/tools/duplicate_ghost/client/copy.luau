--!strict

-- Choose Duplicate for the build, as the context menu (C) does. The
-- tool gun picks the Duplicator, and the copy's ghost stands where
-- you aim.
Timers.after(0.5, function()
    Interactions.ask(function()
        Interactions.run("duplicator:duplicate")
    end, { targets = Entities.withTag("build") })
end)
