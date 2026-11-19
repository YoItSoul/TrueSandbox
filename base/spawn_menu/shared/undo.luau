--!strict

-- The one message undo needs: "undo my last thing". It carries
-- nothing, so there's nothing for a cheating client to fake. The
-- server decides what "last" means and only ever removes things
-- that player owns.
local Undo: EventDescriptor<{}> = Net.define("spawn_menu_undo", {})

return table.freeze({ Undo = Undo })
