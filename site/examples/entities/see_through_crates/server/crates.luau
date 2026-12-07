--!strict

-- A row of plain crates, and in front of it a row tinted blue and half
-- see-through, so the plain crates show through the blue ones.
for i = -1, 1 do
    Entities.spawn("crates:crate_small", vector.create(i * 0.9, 0.3, -4), { frozen = true })
    local crate = Entities.spawn("crates:crate_small", vector.create(i * 0.9 + 0.25, 0.3, -3.2), { frozen = true })
    crate.color = Color.new(0.45, 0.7, 1, 0.5)
end
