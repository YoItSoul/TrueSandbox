--!strict

-- The shamble, named once in shared code so every player's game knows what it means.
return Animation.defineMoves("shamble", {
    idle = "ual:Zombie_Idle_Loop",
    walk = "ual:Zombie_Walk_Fwd_Loop",
    run = "ual:Zombie_Walk_Fwd_Loop",
    idleVariety = false,
})
