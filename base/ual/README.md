# Universal Animation Library

253 animations that any humanoid body can play, from Quaternius's Universal Animation Library 1 and 2. Any humanoid body with no clips of its own stands, walks, runs, crouches, jumps, lands, swims, sits, drives, and talks with these by itself.

## For modders

- Each clip is named for this mod, like `ual:Walk_Loop`. Play them with [`Animation.play`](https://truedocs.studioblack.dev/api/animation/play/):

  ```lua
  Animation.play(guard, "ual:Sword_Attack")
  Animation.play(guard, "ual:Idle_Talking_Loop", { layer = 1, bones = { "Chest" } })
  ```

- The clips were made on Quaternius's rig, which `shared/rig.luau` names for the standard humanoid with [`Animation.defineRig`](https://truedocs.studioblack.dev/api/animation/define-rig/), the same way any mod brings its own skeleton (`server/ual.luau` and `client/ual.luau` require it, so both sides know it). `animations.toml` says each pack was made on it (`rig = "quaternius"`, which is `ual:quaternius`), so the clips play on every humanoid body: True's own, Mixamo's, Unreal's, and any rig another mod defines (decision 0087). [`Animation.clips(person)`](https://truedocs.studioblack.dev/api/animation/clips/) lists them.
- [`Animation.setMoveClips`](https://truedocs.studioblack.dev/api/animation/set-move-clips/) on the client changes the clips a body moves with.
- Every option of `Animation.play` works on them. Layers draw over each other, `bones` keeps a clip to part of the body by the humanoid's names, and `weight`, `speed`, and `blendSeconds` blend and time them:

  ```lua
  local legs = Animation.play(guard, "ual:Walk_Loop", { blendSeconds = 0.3 })
  local arms = Animation.play(guard, "ual:Idle_Torch_Loop", { layer = 1, bones = { "LeftShoulder" } })
  arms.weight = 0.6
  legs.speed = 1.2
  ```

- To bring clips of your own on another skeleton, copy `shared/rig.luau` and `assets/animations.toml` into your mod, give the map your skeleton's bone names, and name the rig in your packs. See the [Animation](https://truedocs.studioblack.dev/api/animation/) page.
- Some of the clips (the animation viewer at https://quaternius.com/animviewer.html shows every one):
  - **Moving**: `Walk_Loop`, `Walk_Fwd_Loop`, `Walk_Bwd_Loop`, `Jog_Fwd_Loop`, `Sprint_Loop`, `Crouch_Fwd_Loop`, `Crawl_Fwd_Loop`, `Swim_Fwd_Loop`, `Climb_Up_Loop`, `WallRun_L_Loop`, `Slide_Loop`, `Roll`, `Jump_Start`, `Jump_Loop`, `Jump_Land`, `DoubleJump`, `SafetyVault`, and their sides and turns
  - **Standing**: `Idle_Loop`, `Idle_LookAround_Loop`, `Idle_Talking_Loop`, `Idle_FoldArms_Loop`, `Idle_Lantern_Loop`, `Idle_Torch_Loop`, `Sitting_Idle_Loop`, `GroundSit_Idle_Loop`
  - **Fighting**: `Sword_Attack`, `Sword_Light_Combo`, `Sword_Heavy_Combo`, `Sword_Block`, `Shield_Dash`, `Bow_Shoot`, `Pistol_Shoot`, `Spell_Simple_Shoot`, `Punch_Jab`, `Kick`, `Melee_Combo`, `Hit_Chest`, `Hit_Knockback`, `Death01`
  - **Working**: `Mining_Loop`, `TreeChopping_Loop`, `Farm_Harvest`, `Farm_Watering`, `Fish_Cast`, `Fish_Reel`, `PickUp_Kneeling`, `Chest_Open`, `Interact`, `Drink`, `Consume`
  - **Other**: `Dance_Loop`, `Celebration`, `Yes`, `Idle_No_Loop`, the `Zombie_` set, and `A_TPose`

## Files

- `shared/rig.luau`: names Quaternius's rig for the standard humanoid.
- `assets/animations.toml`: the packs, and the rig each was made on.

## Credits

See [CREDITS.md](CREDITS.md).

- Universal Animation Library 1 and 2 by Quaternius (CC0).
