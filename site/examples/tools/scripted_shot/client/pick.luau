--!strict

-- Take out the tool gun's Timeline, found by its name in the tool
-- menu's list, so its strip shows along the bottom.
Messages.listen("tools:list", function(list: any)
    for _, tool in list.tools do
        if tool.name == "Timeline" and list.picked ~= tool.index then
            Messages.post("tools:pick", { tool = tool.index })
        end
    end
end)
Messages.post("tools:ask", {})
