--!strict

require("../shared/magnet")

-- Picks the Magnet, and once the server has it as the player's tool,
-- opens the tool menu on it ("tools:pick" and "tools:settings", in
-- base/tools/client/tool_menu.luau), the way pressing E would.
local isPicked = false
Messages.listen("tools:list", function(data: any)
    if isPicked then
        return
    end
    for _, tool in data.tools do
        if tool.defined == "magnet_menu:magnet" then
            isPicked = true
            Messages.post("tools:pick", { tool = tool.index })
            Timers.after(0.5, function()
                Messages.post("tools:settings", { tool = tool.index })
            end)
        end
    end
end)
Messages.post("tools:ask")
