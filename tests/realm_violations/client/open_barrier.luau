--!strict

for _, gate in Zones.all() do
    gate:setOpenFor(LocalPlayer, true)
end
