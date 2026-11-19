--!strict

-- Press H on a prop: a button for each thing you can do with it. Pressing one runs it,
-- and the buttons go away; pressing H again starts over.
local key = Input.action("my_menu", { keys = { "H" } })
local buttons: { UIButton } = {}

local function close()
    for _, button in buttons do
        button:destroy()
    end
    table.clear(buttons)
end

key.pressed:connect(function()
    close()
    Interactions.ask(function(offer)
        for index, interaction in offer.interactions do
            local button = UI.button({
                anchor = "center",
                offset = { x = 160, y = (index - 1) * 64 },
                text = interaction.text,
            })
            button.pressed:connect(function()
                Interactions.run(interaction.name)
                close()
            end)
            table.insert(buttons, button)
        end
    end)
end)
