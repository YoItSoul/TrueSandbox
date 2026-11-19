--!strict

-- A command on your own game always runs as you: there is no one
-- else to run it as, so Console.runCommand takes no caller there.
Console.runCommand("kick bea", LocalPlayer)
