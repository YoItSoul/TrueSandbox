# Credits

Every animation in this mod was made by Quaternius and given to the public domain. Thank you.

## Universal Animation Library 1 and 2

- Author: Quaternius, https://quaternius.com (animation viewer: https://quaternius.com/animviewer.html)
- License: CC0 1.0 Universal (public domain), https://creativecommons.org/publicdomain/zero/1.0/
- Files: the Godot exports without root motion, `Unreal-Godot/UAL1.glb` and `Unreal-Godot/UAL2.glb`, kept as downloaded in the engine repository (`game/assets/animations/quaternius_ual/`, Git LFS).

## What we changed

`assets/animations/ual1.glb` and `ual2.glb` keep only each file's skeleton and its clips' bone tracks, with no mesh or pictures. `A_TPose` is in both, so only the first pack's is kept. The engine's `tools/make_ual_packs.gd` makes them again.
