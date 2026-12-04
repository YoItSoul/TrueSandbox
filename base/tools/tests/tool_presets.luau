--!strict

-- The rules for tool presets (shared/tool_presets.luau): names, the
-- built-in ones, saving, replacing, and deleting.
local Rules = require("../shared/tool_presets")

Tests.case("names are tidied, and empty or long ones refused", function(test)
    test:equal(Rules.cleanName("  Long   rope "), "Long rope")
    test:equal(Rules.cleanName("   "), nil)
    test:equal(Rules.cleanName(string.rep("a", Rules.LONGEST_NAME)), string.rep("a", Rules.LONGEST_NAME))
    test:equal(Rules.cleanName(string.rep("a", Rules.LONGEST_NAME + 1)), nil)
end)

Tests.case("Base's presets and Defaults can't be saved over", function(test)
    test:check(#Rules.builtIn("tools:rope") > 0, "the rope has built-in presets")
    test:equal(#Rules.builtIn("tools:nothing"), 0)
    test:check(Rules.isReserved("tools:rope", "slack"), "Slack is the rope's, in any case")
    test:check(Rules.isReserved("tools:weld", "DEFAULTS"), "Defaults belongs to every tool")
    local list, problem = Rules.withSaved("tools:rope", {}, "Slack", { tension = 0.5 })
    test:equal(list, nil)
    test:check(problem ~= nil and string.find(problem, "built-in", 1, true) ~= nil, "it says why")
end)

Tests.case("saving adds, the same name replaces in place, and delete takes it out", function(test)
    local list = Rules.withSaved("tools:rope", {}, "Long", { tension = 0.2 }) :: { Rules.Preset }
    list = Rules.withSaved("tools:rope", list, "Short", { tension = 0.9 }) :: { Rules.Preset }
    list = Rules.withSaved("tools:rope", list, "long", { tension = 0.4 }) :: { Rules.Preset }
    test:equal(#list, 2)
    test:equal(list[1].name, "long")
    test:equal(list[1].values.tension, 0.4)
    local left = Rules.without(list, "LONG")
    test:equal(#left, 1)
    test:equal(left[1].name, "Short")
    test:equal(#list, 2, "the list it was given stays as it was")
end)

Tests.case("a tool keeps at most so many", function(test)
    local list: { Rules.Preset } = {}
    for number = 1, Rules.MOST_PER_TOOL do
        list = Rules.withSaved("tools:weld", list, `Preset {number}`, {}) :: { Rules.Preset }
    end
    local full, problem = Rules.withSaved("tools:weld", list, "One more", {})
    test:equal(full, nil)
    test:check(problem ~= nil, "it says the tool is full")
    local replaced = Rules.withSaved("tools:weld", list, "Preset 3", { strength = 5 })
    test:check(replaced ~= nil, "saving over one still works when full")
end)

Tests.case("only well-formed presets are read back", function(test)
    test:check(Rules.isPreset({ name = "Fine", values = { tension = 1 } }), "a good one")
    test:check(not Rules.isPreset({ name = "", values = {} }), "an empty name")
    test:check(not Rules.isPreset({ name = "No values" }), "no values")
    test:check(not Rules.isPreset({ name = "Bad", values = { [1] = true } }), "a value not keyed by text")
    test:check(not Rules.isPreset("Slack"), "not a table")
end)
