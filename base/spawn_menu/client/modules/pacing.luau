--!strict

-- ============================================================
-- The spawn menu: doing something at most every so often
-- ============================================================
-- Typing in the search box asks for a refill with every letter.
-- `atMostEvery` turns "do it now" into: do it now if it hasn't
-- been done in the last `seconds`; otherwise wait until they're
-- up, then do it once if it's still needed. So the first letter
-- shows at once, a fast typist gets a refill every tenth of a
-- second instead of one for every letter, and the last letter
-- always shows.
--
-- It waits with Timers, which run on the game's clock, so it works
-- the same at any frame rate.
-- ============================================================

-- Gives back a function to call whenever `run` should happen.
-- `isStillNeeded` says whether anything changed while it waited.
local function atMostEvery(seconds: number, run: () -> (), isStillNeeded: () -> boolean): () -> ()
    local waiting: Connection? = nil
    local function catchUp()
        if isStillNeeded() then
            run()
            waiting = Timers.after(seconds, catchUp)
        else
            waiting = nil
        end
    end
    return function()
        if not waiting then
            run()
            waiting = Timers.after(seconds, catchUp)
        end
    end
end

return table.freeze({ atMostEvery = atMostEvery })
