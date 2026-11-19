--!strict

-- keyText is the key players have use on, so the prompt follows their settings.
local use = Input.action("use")

local prompt = UI.label({ anchor = "center", offset = { x = 0, y = 60 }, text = "", visible = false })
Events.Update:connect(function()
    local target = if LocalPlayer:isValid() then Use.targetOf(LocalPlayer) else nil
    prompt.visible = target ~= nil
    if target then
        prompt.text = `{use.keyText or "Use"}: {target.useText or "Use"}`
    end
end)
