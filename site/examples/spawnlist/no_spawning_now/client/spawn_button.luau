--!strict

-- Press K to ask for a small crate. When the server says no, its reason shows under the
-- middle of the screen.
local note = UI.label({ anchor = "center", offset = { x = 0, y = 80 }, text = "", visible = false })

Input.action("ask_for_crate", { keys = { "K" } }).pressed:connect(function()
    Spawnlist.request("crates:crate_small", function(result)
        if not result.allowed and result.reason then
            note.text = result.reason
            note.visible = true
        end
    end)
end)
