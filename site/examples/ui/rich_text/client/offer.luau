--!strict

local shop = UI.window({ title = "Blacksmith", width = 620, gap = 12, resizable = false })

local offer = UI.label({
    parent = shop,
    width = 580,
    rich = true,
    text = "A <b>steel sword</b> for <color=accent>20</color> <icon=assets/coin.png>\n"
        .. "<i>Sharp enough for anything.</i> <color=muted>Made today.</color>\n"
        .. "<link=buy>Buy it</link> or <link=compare>compare it with yours</link>\n"
        .. "<key=use> to haggle",
})

local buyer = "<Kai>"
UI.label({ parent = shop, rich = true, role = "small", text = `Last sold to <b>{UI.escape(buyer)}</b>` })

offer.linkPressed:connect(function(id)
    Log.info(`The player chose {id}`)
end)
