--!strict

-- Pin the cart in Base's inspector, as `inspector_pin` does when you
-- look at it.
Timers.after(0.5, function()
    local cart = Entities.withTag("cart")[1]
    if cart then
        Messages.post("inspector:pin", { id = cart.id })
    end
end)
