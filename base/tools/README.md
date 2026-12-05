# Tool Gun

The tool gun changes the world around you: it joins, changes, places, poses, and films things. Every Sandbox player starts with it, next to the hand.

You hold "the caliper": a short dark body with a sand grip, a cream rail, and at its front two flat prongs with a teal lens between them, where the tools' beams come from. It's held in the pistol hold.

## For modders

**Playing it**

- Starting keys: **R** switches to the next tool. **E** opens the tool menu: every tool, two to a line, and a card with the picked tool's settings; E, Done, or B on a controller closes it. **Left click** uses the tool on what you look at. **Right click** lets go of a half-finished lasso.
- The card at the bottom of the screen and the tool menu name the keys you picked in the game's settings, so if you move reload to G, the card says "G picks the next tool". In a vehicle's seat it steps aside for the vehicle's own card.

**Lasso tools** join two objects. Lasso the first one, then the one to connect it to; a line runs from your fingertips to the first object until you catch the second.

- **Weld** locks them together.
- **Pulley** takes three clicks: a load, a wheel (anything, usually frozen) to hang the rope over, then the other load. Pull one end down and the other goes up. It uses your Rope settings.
- **Winch** ties them with a rope you reel in and out. Pick the keys and speed in the tool menu, then hold the keys. Tie a crate to a frozen beam and winch it up.
- **Hydraulic** joins them with a stiff arm that slides out and back on a key. Pick the key, how far it reaches, and how fast in the tool menu. Hinge a ramp to the floor, put a hydraulic under it, and lift it.
- **Hinge** lets them swing around the way the second surface you caught faces. Lasso a wheel, then the side of a cart, and the wheel turns like it's on an axle.
- **Rope** ties them with a rope as long as the gap between them, at the spots you lassoed: rope a crate by its corner and it hangs by that corner. Ropes are real: they hang, rest on the ground, and wrap around things. In the tool menu (E) you set how tight new ropes pull (tension) and whether they bump into things.
- **No collide** lets them pass through each other, while both still bump into everything else. Drive a cart through a gate's frame, or keep a wheel from catching on its own axle. It can't break; Unjoin cuts it.
- **Ball joint** holds them together at the spot you lassoed on the second, and lets them turn any way about it, like a shoulder or a trailer hitch. Lean and Twist in the tool menu limit how far; at the top of their sliders they're Free.
- **Slider** lets the second slide along the way the second surface you caught faces, and nothing else: a drawer, a lift, a sliding door. Travel sets how far it goes each way.
- **Elastic** ties them with a spring that rests at the gap they have now, so pulled apart or pushed together, they spring back. Stiffness and Damping are in the tool menu.
- **Easy weld** moves the first object before it welds: the side you caught on it sits flat on the spot you catch on the second. Catch a crate by its bottom, then a wall, and it sticks to the wall by its bottom.
- On a ragdoll, Weld, Hinge, Rope, Pulley, No collide, Ball joint, Slider, Elastic, and Easy weld hold the bone you aimed at, not the whole body: weld a dummy's hand to a wall and it hangs by the hand, rope its ankle to a beam and it dangles upside down. Winch and Hydraulic hold the whole body.
- Everything these make can break. Each joining tool has a **Strength** in the tool menu: how many times the weight of the heavier of the two objects the joint takes before it snaps (the loose one, if the other is frozen). It starts at 10, so a crate hangs and a cart drives fine, but a crash, a hard drop, or a rocket breaks them apart. Slide it all the way up for **Unbreakable**. Pulleys use the Rope's Strength. Thrusters, balloons, and hoverballs never come off.

**Whip tools** change one object. Whip it and it's done.

- **Paint** tints it with the color picked in the tool menu (E).
- **Balloon** ties a balloon to it in your paint color. Each balloon lifts about 6 kg, so a few will carry a crate away.
- **Hoverball** welds a hoverball on where you whip, holding the object at its height. Keys move it up and down and switch it on and off; the tool menu sets speed, resistance, and strength.
- **Thruster** welds a thruster where you whipped, nozzle out, and pushes the object the other way, with a flame everyone can see. One off to the side spins the object, like a real one. Put one on the back of a cart and it drives forward. In the tool menu you set how hard new thrusters push and the key that works them, held or toggled. Each thruster keeps the key it was made with, so one set can fire on N and another on M. With no key, a thruster is always on.
- **Soft body** makes it soft: Jolt runs it as a sealed skin with air inside, so it squashes and bounces. Right click makes it solid again. The tool menu has every setting Jolt uses: air pressure, skin stiffness, damping, skin shrinking, solver passes, and mass.
- **Pressure** pumps air into a soft object (a solid one turns soft first). Right click lets some out. The tool menu sets how much each pump moves.
- **Buoyancy** sets how well it floats in water: 0 sinks like a stone, 1 is real (from its own mass and size), more floats higher. Right click makes it real again.
- **Material** changes what it looks made of: Glass you see through, Glow, moving Water, or Swaying like a plant. Right click puts its own look back.
- **Weight** sets how heavy it is, 0.5 to 1000 kg. Right click puts its own weight back.
- **Physical properties** sets how it grips (0 slides like ice), how much it bounces, how hard gravity pulls it (0 floats, below 0 falls up), and its air drag. Right click puts back how it was.
- **Keep upright** makes it stand itself back up, like a punching bag; Strength sets how hard. Right click lets it fall over again.
- **Light** makes it glow all around, and **Lamp** shines a beam out of the side you whip. Each has a color (the paint colors), brightness, range, and shadows, and Lamp a beam width. An object has one light, so each replaces the other. Right click puts it out.
- The first time a tool changes an object's weight or physical properties, the object keeps how it was in a value (`tools_own_mass` and so on), so a right click puts it back even after a save. These tools are in `server/properties.luau`.
- **Wheel** puts a tyre on the side you whip, on an axle that points out of that side. Hold your Forward and Back keys to drive it; Power sets how hard it turns. Forward rolls it the way you faced when you put it on, so the wheels on both sides of a crate drive it the same way. Four wheels on a crate make a cart. Remove takes one off.
- **Button** makes the object a button anyone can press (E): it works your Key for your thrusters, winches, and wheels, whoever presses it, held for a moment or toggled. Right click makes it a plain object again.
- **Trails** leaves a glowing line behind the object, in a paint color, short, medium, or long. Right click takes it off.
- **Emitter** makes sparks, debris, water, bubbles, or a flash come out of the side you whip, every so often. Right click stops it.
- Buttons, trails, and emitters mark the object with a tag (`tools_button`, `tools_trail`, `tools_emitter`) and keep their settings in a value of the same name, so they work again after a save. A wheel is a kind of entity, the True Content tyre. These are in `server/gadgets.luau`.
- **Unjoin** cuts everything joining it (welds, ropes, hinges, no-collides), leaving the object where it is.
- **Remove** makes it disappear. Thrusters, balloons, and hoverballs are objects too: whip one to take just it off. Remove a balloon to pop it.

**Precision** places things exactly. Left click an object to pick it up for placing; it holds still and gets a yellow box. Then:

- **Arrow keys** move it one grid step forward, back, left, or right, as you face. **Page Up / Page Down** move it up and down. **Shift** with those keys turns it one angle step instead: left/right, tip forward/back, roll.
- **Home** squares it up: onto the grid, and its turn onto the angle step.
- **Its handles:** three rings go round it and three arrows stand out past them, red for x, green for y, blue for z. Aim at one (it lights up) and hold the **middle mouse button**: an arrow slides the object along its axis, snapped to the grid, and a ring turns it about its axis through its middle, snapped to the angle step. A ring that faces you follows the pointer round it exactly; one seen nearly edge-on turns by the pointer's angle round the object's middle on screen. Letting go is one step on your undo list.
- **Left click a surface** to set it flush there, standing out from the surface. Click the floor to stand it on the floor, a wall to stick it to the wall, another object to stack it.
- **Right click** lets go. In the tool menu (E) you set the grid step (5 cm to 1 m), the angle step (5 to 90 degrees), and whether it stays frozen when you let go.
- These are the starting keys; players can change them in the settings window (they're actions named `precision_forward`, `precision_turn`, and so on).

**Pose** poses ragdolls bone by bone. Left click a ragdoll to pick the bone you aim at; the whole body holds still (frozen) so it keeps the pose you give it, and a blue line marks the bone. Click another bone to pick that one instead. Then:

- **Arrow keys** turn the bone one angle step: left and right around up, forward and back around your side. **Page Up / Page Down** roll it around the way you look. The bones below it go with it, the way a hand goes with its arm.
- **Hold the middle mouse button** and move the mouse to turn it smoothly: across turns it around up, up and down tips it. The pointer shows while you hold it, so the view stays put.
- **Shift** with the arrow keys or Page Up / Page Down moves the whole body one grid step instead.
- **End** freezes or frees the bone, so it holds still or hangs. **Shift + End** freezes or frees the whole body.
- **M** mirrors the pose, left for right. **Home** puts it back the way the model stands.
- **P** opens your poses: put on a built-in one (Sitting, Lying, Arms crossed, Waving), or name the pose you made and save it. Saved poses stay on your computer, and go on any ragdoll whose bones have the same names.
- Every step goes on your undo list, so Z takes them back one at a time; a mouse turn is one step however long you hold it.
- **Right click** lets go, and the pose stays. In the tool menu (E) you set the angle step (5 to 90 degrees) and the move step (5 cm to 1 m). These are the starting keys; players can change them in the settings window (they're actions named `pose_forward`, `pose_drag`, `pose_freeze`, and so on).

**Camera** places film cameras and sets them up. Left click to place one just in front of you, looking where you look; click a camera to pick it instead (one you may not change stays as it is). While the tool is out, every camera shows lines for what it films, the picked one in yellow. Then:

- **Page Up / Page Down** zoom in and out, 5 degrees at a time.
- **Home** aims it from your view: it moves in front of you and looks where you look.
- **End** focuses it on whatever is in the middle of its view, so nearer and farther things blur. **Shift + End** keeps everything sharp again.
- **N** looks through it. Only your own view changes: your body stays where it is. N again brings your own eyes back, whatever you're holding.
- While you look through one, **Period** and **Comma** switch to the next camera or the one before. They cut, or glide there, as the tool menu says.
- Every change goes on your undo list. **Right click** lets go. In the tool menu (E) you set new cameras' field of view and how switching goes (a cut, or a glide of 1 to 5 seconds). The keys are actions named `camera_zoom_in`, `camera_look`, `camera_next`, and so on.

**Duplicate and Paste:** choose **Duplicate** for a selection (C) or one thing (G), and the tool gun picks **Paste**, with a see-through ghost of the copy where you aim. Each left click puts a copy down there, as yours, with its joints, parts, colors, and values, and in collision groups of its own; a right click puts the copy away. Each paste is one step on your undo list. A game mode can refuse Paste with `Tools.onCheck`, like any tool.

**In the menus, without the tool gun:** hold G on something (the interaction menu), or select several things with C (the context menu), and **Remove**, **Gravity off**, and **Gravity on** are on the list next to the hand's Freeze. They do what the tool gun's Remove and Physical properties do, on things you may change within 6 m, and Z takes them back: a removed object comes back as it was. Gravity off keeps the object's own gravity in the same value Physical properties uses (`tools_own_gravity`), so either puts it back. **No collide together**, on a selection of two or more, makes everything you picked pass through each other while it still bumps into everything else: it puts them all in one collision group (`entity.collisionGroup`), named for you and the tick, since the game runs an interaction once for each thing, all in the same tick. Saves keep it. A thing already in another group moves to this one. One Z puts the whole selection back in the groups it was in. These are in `server/interactions.luau`, with their words translated in `lang/`.

**Presets** keep a tool's settings under a name. At the top of each tool's settings in the tool menu (E), pick one from Presets and it loads at once: **Defaults** puts every setting back, and Rope, Thruster, and Elastic have a few of Base's own to start from (Slack, Taut, and Through things; Gentle and Strong; Bouncy and Firm). **Save as...** keeps the settings you have now under a name you give it; saving with a name you already used asks first, then replaces it. **Delete** asks first too. Base's presets and Defaults can't be deleted or saved over.

- Your presets stay on your computer, up to 32 for each tool, in this mod's Storage as `toolPresets`. Names are 1 to 40 letters.
- Loading a preset checks each value the way a change you make yourself is checked: numbers stay in range and snap to their step, choices stay in their list. A preset saved before a tool's settings changed still loads whatever fits, and the rest of your settings stay as they are. Base's presets set only what they're about, so your Strength and keys stay yours.
- The rules for names, Base's presets, and saving are in `shared/tool_presets.luau`, with tests in `tests/tool_presets.luau`. The menu's part is `client/modules/tool_presets.luau` and `client/modules/presets_view.luau`.

**Changing it from your mod** (see [Base mod contracts](https://truedocs.studioblack.dev/start/base-mod-contracts/))

- Don't edit the files in this folder: this mod ships with the game and gets replaced when the game updates, so your changes would be lost. Don't copy it either: a copy is a second tool gun.
- `tools:setup`, from a server script, changes reach and wait: `Messages.post("tools:setup", { reach = 15, waitSeconds = 1 })` makes a tool gun that reaches 15 m and works once a second. It takes `reach` (1 to 200 meters, 40 to start with; Precision, Pose, and Camera too) and `waitSeconds` (0 to 10, 0 to start with: after a click that does something, left or right, clicks do nothing until this many seconds have passed; letting go of a lasso and switching tools never wait). Any you leave out stay as they were. A number out of range is ignored, and one line in the log says which and why.
- On the client, `client/tool_menu.luau` talks to other mods through `Messages`: it posts the tool list on `"tools:list"` (every tool, with its settings and their values, and the names of its presets), and answers `"tools:ask"` (asks for `"tools:list"`), `"tools:pick"` (picks a tool), `"tools:set"` (changes a setting), and `"tools:settings"` (picks a tool and opens its settings: `Messages.post("tools:settings", { tool = index })`). That's how the spawn menu shows the tools without knowing this mod's code.
- `Messages.post("base:protection", { on = false })`, on the server, lets everyone tool and remove anyone's things.
- Who gets it: Sandbox gives it by name, `Weapons.get("tool_gun")` in `server/starting_tools.luau`.

**Tools other mods add**

- Any mod can add a tool without touching this one: `Tools.define` in its `shared/` names the tool and its settings, and `Tools.onUse` (and `Tools.onRightUse`) on its server says what it does. See the [Tools](https://truedocs.studioblack.dev/api/tools/) page, [Make a tool](https://truedocs.studioblack.dev/start/tool/), and `examples/magnet_tool`.
- The tool gun lists every tool by its `order`, its own and the defined ones together, so R, the tool menu, and `tools:list` reach them like any other, and a tool's place in the list is the same on the server and on every player's game. Base's own tools have orders 1 to 33, and a mod's tool with no order (1000) comes after them.
- `shared/tools.luau` reads `Tools.all()` as it starts and again every second, since mods can load after this one or reload, and tells the other files when the list changed (`onToolsChanged`). The server keeps each player on the tool they had, by its name, and the tool menu makes its window again.
- A tool that catches one thing works like a whip, one that catches more like a lasso, with the same reach, wait, crack, and lasso line. One that aims at `"anything"` also catches the world: the map, or a thing you may not change, as a catch with no object, and its lasso line then runs to the point. On the last catch the server calls `Tools.use`, which checks you may change everything caught, asks the game mode, and runs the defining mod's hook. When it won't, you hear why in the chat (`chat:tell`). With `rightClick`, a right click uses it on one catch instead of letting go.
- Its settings card is drawn from the tool's settings list (`client/modules/setting_lists.luau` turns it into a list like the ones there). Values are kept in `Storage` with the rest, by the tool's full name, and sent to the server as `tool_defined_settings`. The server checks each one with `shared/setting_fit.luau`, the same check the tool menu uses, keeps each player's in `server/modules/player_settings.luau`, and fits them again at each use.
- A tool that places something can show a ghost of it: `Tools.onPreview` on the player's game says what it will place, and each frame `client/tools.luau` asks the tool in your hand (`Tools.preview`) about what you aim at, within the tool gun's reach (the `toolReach` player value), and draws the answer see-through with `Models.preview`.
- The tool gun's own joining tools (`tools:weld`, `tools:rope`, `tools:pulley`, `tools:winch`, `tools:hinge`, `tools:hydraulic`, `tools:no_collide`, `tools:ball`, `tools:slider`, `tools:elastic`, `tools:easy_weld`) placing tools (`tools:balloon`, `tools:hoverball`, `tools:thruster`), and the tools that change one thing about an object (`tools:material`, `tools:weight`, `tools:physical`, `tools:keep_upright`, `tools:light`, `tools:lamp`), and `tools:wheel`, `tools:button`, `tools:trail`, and `tools:emitter` are defined this way in `shared/tools.luau`, with `order` keeping each in its old place, and are worked examples: `Tools.onUse` in `server/tools.luau` (a joint holds the ragdoll bone a catch names, `catch.bone`), `Tools.onPreview` in `client/tools.luau`, a `note` on a card, and Strength's `maxTitle`, "Unbreakable".

**A tool gun of your own**

- To add a tool to this one's list, add it to `shared/tools.luau`, then add what it does to `LASSOS`, `WHIPS`, or (for a tool that holds what it picks) `PICKS` in `server/tools.luau`.
- For a tool gun of your own next to this one: press **Make a new mod** in the game's **Mods** window (Escape, then **Mods**), and write yours, learning from these files. Give the weapon a name of its own (like `name = "my_tool_gun"`), its spawn menu item a name of its own, and its Precision keys action names of their own (this one uses `precision_forward`, `precision_turn`, and the like), since two mods that use one action name share it. This mod only acts on the weapon named `tool_gun`, so the two never fight. Save, and try it: it reloads right away. Hand your version out too.
- If yours also posts `"tools:list"`, the spawn menu shows whichever list came last, and a tool picked there is picked in both. To have only yours, make a game mode with `content = "included"` that lists yours in `includes` and leaves `tools` out. See [Change a mod](https://truedocs.studioblack.dev/start/change-a-mod/).

## Files

Built only from the public modding API; every part explains why it does what it does.

- `source/make_tool_gun.py`: makes the caliper, `assets/models/tool_gun.glb`, and its spawn menu picture, in plain Python with no pictures. Its front is -Z and the top of its grip is at its origin, like Base's pistol, so it sits in the pistol hold the same way.
- `shared/tools.luau`: describes the weapon, lists the tools, and sets up the two messages the server sends to players (`Net.define`).
- `server/tools.luau`: what the tools do: its numbers and `tools:setup`, finding the object you look at (`Physics.raycast`), joining objects (`Physics.weld`, `Physics.rope`), removing them, painting (`entity.color`), and telling players about whips (`Net.sendTo`). Buttons come in through `Weapons.onAction`.
- `client/tool_menu.luau`: the tool menu, sending the tool you pick to the server (`Net.send`). `client/modules/menu_window.luau` makes its window in the game's soft look: quiet buttons for the tools, with the picked one the highlight pill (`style = "quiet"`, `selected`), and a raised card (`box = "card"`) for its settings. The window is made the first time it opens, and each tool's card the first time it's shown, not as the game starts: a script's start has the same time limit as any call (250 ms), and on a slow or busy computer making every card at once could run past it.
- `server/modules/duplicating.luau`: Duplicate (an interaction, gathering a selection's runs in one tick) saves the things with `Entities.save` and sends their models for the ghost; Paste (`Tools.onUse`) puts a copy down with `Entities.restore` (`freshGroups`, `owner`) and one undo entry. `client/modules/paste_view.luau` draws the ghost with `Models.previewGroup`.
- `client/modules/precision_handles.luau`: Precision's handles: drawn on top with `Lines.draw`, the one under the crosshair or pointer found with `Cameras.toScreen`, and a drag turned into a distance along the axis, or an angle round it, with `Cameras.rayAt` and `Input.pointer`, sent to `server/modules/precision.luau`, which snaps it, checks `allows`, and puts the drag on your undo list.
- `client/tools.luau`: what you see: the tool's name, what it does, and its keys (a rich `UI.label` whose `<key=reload>` tags draw the player's keys as caps; just the name when hints are off in the game's settings), with the lines of keys written by `client/modules/tool_hints.luau` and which actions have a key read by `client/modules/key_words.luau` (each action's `keyText`, once per change, never every frame), a flick of the wrist on a whip (`Arms.pose`), the lasso and whip lines from the tool gun's lens (`Effects.beam`, started at `Weapons.viewModelPoint(Shared.LENS)`), and paint on everyone's screen (`Materials`).
- `server/modules/player_settings.luau`: each player's settings for a tool, from the tool menu, forgotten when the player leaves; every tool below keeps its settings in one.
- `server/modules/key_binds.luau`: binds contraptions to keys: anything you build that needs working (thrusters, winches, hydraulics, hoverballs) gives it a key and a function to call, and it handles hold and toggle.
- `server/modules/strengths.luau`: every joining tool's Strength: keeps each player's, and turns "10 times the heavier one's weight" into the kilograms the engine takes (`Physics.weld(a, b, { strength = 200 })`, or `false` for unbreakable). When a joint snaps, the engine tells every mod (`Events.JointBroken`), and Base's breakables mod plays the snap.
- `server/modules/winches.luau`: the Winch, a rope whose length changes while you hold its keys (`rope.length`).
- `server/modules/hydraulics.luau`: the Hydraulic, a `Physics.piston` whose `length` slides toward out or back a little every physics step.
- `server/modules/hoverballs.luau`: the Hoverball, a spring toward a height plus enough lift to cancel gravity, each step. It's a kind of entity (`Entities.define`) whose settings and height are values, so it comes back from a save.
- `client/modules/setting_lists.luau`: each tool's settings as data (a number, switch, choice, or key, with its range and a sentence of help, and `maxText` for a word at the top of a slider, like Strength's "Unbreakable"), so any menu can draw them. `client/modules/tool_values.luau` keeps what they're set to (`Storage`, so they last between games), checks changes, and sends them to the server. `client/modules/settings_view.luau` draws them in the tool menu: sliders with a box to type in, switches, dropdowns, and key buttons, with the help as a `tooltip`.
- `client/modules/key_picker.luau`: the "click, then press a key" button the tool menu uses for every key setting.
- `server/modules/softness.luau`: Soft body and Pressure, setting `entity.soft` and `entity.mass` from each player's settings, with `pcall` because the engine refuses players, map pieces, and a world already full of soft objects.
- `server/modules/contraptions.luau`: balloons and thrusters, which keep working after you whip. Each is a kind of entity (`Entities.define`) that lifts or pushes in its `onStep` (`entity:push`), with its state in values, so it comes back from a save. A thruster is a welded `tool_thruster` model turned to face out of the surface (`turn`) that pushes itself (`toWorldDirection`), and `client/tools.luau` defines the same kind to draw its flame. The model comes from `tools/blender/make_thruster.py`. It's a module, so the game only runs it when `server/tools.luau` requires it.
- `server/modules/precision.luau`: Precision: picking up, moving on a grid, turning (`entity:turn`), squaring up, and setting things flush on a surface using their box (`entity.bounds`). `client/modules/precision_view.luau` draws the yellow box and turns arrow keys into moves along the world direction closest to where you look, using named actions (`Input.action`) so the keys can be changed.
- `server/modules/posing.luau`: Pose: picking the bone you aim at (`hit.bone`), turning it and the bones below it (`bone:turn`), freezing bones (`bone.frozen`), mirroring and resetting the whole pose (`entity:getPose`, `entity:setPose` with `mirrored`, `entity:restPose`), and putting on a pose your game sends. `server/modules/pose_undo.luau` notes the body before each change (its place, turn, pose, and frozen bones) and puts an entry on your undo list (`Undo.add`) that puts the note back.
- `client/modules/pose_view.luau`: marks the picked bone with a line to each bone below it (`bone.parent`), and turns keys and the mouse into turns around the way you look. While you hold the middle mouse button it frees the pointer (`Input.freeMouse`) and sends how far it moved (`UI.mouse`) twenty times a second, on the game's fixed clock, so a turn is as far at any frame rate.
- `client/modules/pose_library.luau`: the poses window: the built-in poses from `shared/pose_presets.luau`, which are plain data you can read and copy into your own mod, and the ones you save, kept in `Storage`.
- `server/modules/cameras.luau`: Camera: placing one with `camera` settings (`Entities.spawn` with `camera = { fieldOfView }`, using the `tool_camera` model from `tools/blender/make_camera.py`, its lens at its origin), aiming it (`entity.rotation` from your look), zooming and focusing (`entity.camera`, focusing at what a ray from its front hits), each on your undo list.
- `client/modules/camera_view.luau`: draws what each camera films (`Entities.cameras()`, `toWorldDirection`), and looks through them with a camera rig (`Cameras.rig({ through = camera })`), switching with `rig.through` or `rig:glideTo(camera, seconds)`, and a card that names the camera for a few seconds (`showFor`).
