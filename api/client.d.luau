export type UIAnchor =
    "top_left" | "top_center" | "top_right"
    | "center_left" | "center" | "center_right"
    | "bottom_left" | "bottom_center" | "bottom_right"
    | "fill"

export type UILayer = "over_look" | "under_look"

export type UILevel = "world" | "hud" | "menu" | "popup"

export type UILayout = "column" | "row" | "grid"

export type UIFocusSide = "up" | "down" | "left" | "right" -- experimental

export type UIAlign = "start" | "center" | "end"

export type UIStyle = "sharp" | "soft" | "dark" | "light" | "glass"

export type UITextRole = "title" | "heading" | "body" | "small" | "caption" | "label" | "number" | "hud"

export type UIBox = "window" | "card" | "inset" | "side" | "none"
    | "shade" | "line" | "accent" | "panel"

export type UIButtonStyle = "normal" | "primary" | "quiet"

export type UICardStyle = "normal" | "quiet" | "tile" | "marked"

-- What a card, image, or table's dropped signal gives: the widget that was dragged (the same
-- handle you made it with), its dragKind, the row dragged when it's a table, and the row it was
-- dropped on when the target is a table (nil below the last row).
export type UIDrop = {
    read source: UIWidget,
    read kind: string,
    read row: number?,
    read targetRow: number?,
    read item: string?, -- experimental
    read targetItem: string?, -- experimental
}

declare Log: LogService

-- backPressed fires on the menus' back key (ui_cancel: B on a controller) while the widget is on
-- screen, but not on Escape, which opens the pause menu. When the window holding the focus has a
-- widget listening, only that window hears it, so one press goes back one step. showFor shows it, then hides it after
-- that many seconds; showing it again starts over, and setting visible stops the wait.
declare extern type UIWidget with
    visible: boolean
    anchor: UIAnchor
    layer: UILayer
    level: UILevel
    offset: Point2
    width: number
    height: number
    tooltip: string?
    grow: boolean
    read backPressed: Signal<>
    function destroy(self): ()
    function isValid(self): boolean
    function focus(self): ()
    function setFocusNext(self, side: UIFocusSide, next: UIWidget?): () -- experimental
    function setFocusEntry(self, entry: UIWidget?): () -- experimental
    function showFor(self, seconds: number): ()
end

declare extern type UIBar extends UIWidget with
    read value: number
    write value: number | Binding<number>
    read max: number
    write max: number | Binding<number>
    color: Color
end

declare extern type Font with
end

-- With rich = true, the text is markup the game reads itself: <b>, <i>, <color=accent>,
-- <size=heading>, <link=id>, and <icon=assets/coin.png>, with &lt; &gt; &amp; for the letters.
-- linkPressed gives a link's id when the player presses it. Bad markup shows plain, with an error.
declare extern type UILabel extends UIWidget with
    text: string
    align: UIAlign
    verticalAlign: UIAlign
    role: UITextRole
    textSize: number
    font: Font?
    color: Color
    read rich: boolean
    read linkPressed: Signal<string>
end

declare extern type UIPanel extends UIWidget with
    layout: UILayout
    columns: number
    gap: number
    box: UIBox
    clickThrough: boolean
    function destroyChildren(self): ()
end

declare extern type UIScroll extends UIWidget with
    gap: number
    followEnd: boolean
    box: UIBox
    scrollTop: number
    read contentHeight: number
    read viewHeight: number
    read scrolled: Signal<number>
    function destroyChildren(self): ()
end

declare extern type UIButton extends UIWidget with
    text: string
    textSize: number
    font: Font?
    align: UIAlign
    role: UITextRole
    style: UIButtonStyle
    selected: boolean
    enabled: boolean
    read pressed: Signal<>
end

declare extern type UITextField extends UIWidget with
    text: string
    textSize: number
    font: Font?
    placeholder: string?
    enabled: boolean
    keepTyping: boolean
    read submitted: Signal<string>
    read changed: Signal<string>
end

declare extern type UISlider extends UIWidget with
    value: number
    min: number
    max: number
    step: number
    enabled: boolean
    read changed: Signal<number>
end

declare extern type UICheckbox extends UIWidget with
    text: string
    textSize: number
    font: Font?
    checked: boolean
    enabled: boolean
    read changed: Signal<boolean>
end

declare extern type UICard extends UIWidget with
    layout: UILayout
    columns: number
    gap: number
    box: UIBox
    style: UICardStyle
    selected: boolean
    dragKind: string?
    read dropKinds: { string }
    write dropKinds: { string }?
    read dropped: Signal<UIDrop>
    read pressed: Signal<>
    read secondaryPressed: Signal<>
    read hoverChanged: Signal<boolean>
    function destroyChildren(self): ()
end

declare extern type UITabs extends UIWidget with
    tabs: { string }
    selected: number
    enabled: boolean
    textSize: number
    font: Font?
    read changed: Signal<number>
end

declare extern type UIDropdown extends UIWidget with
    options: { string }
    selected: number
    enabled: boolean
    textSize: number
    font: Font?
    read changed: Signal<number>
end

declare extern type UISection extends UIWidget with
    title: string?
    expanded: boolean
    gap: number
    textSize: number
    font: Font?
    read toggled: Signal<boolean>
    function destroyChildren(self): ()
end

declare extern type UIMenu extends UIWidget with
    items: { string }
    read chosen: Signal<number>
    function open(self): ()
end

declare extern type UIImage extends UIWidget with
    read model: string?
    write model: string
    parts: { read [string]: string }
    partColors: { read [string]: Color }
    group: { ModelPreviewPart } -- experimental
    read camera: Camera?
    write camera: Camera
    dragKind: string?
    read dropKinds: { string }
    write dropKinds: { string }?
    read dropped: Signal<UIDrop>
end

--- Which mouse button a canvas heard: "primary" and "secondary" are the left and right buttons
--- as the system reports them (swapped for a left-handed mouse), "middle" the wheel's button.
export type UIPointerButton = "primary" | "secondary" | "middle" -- experimental

declare extern type UICanvas extends UIWidget with
    everyFrame: boolean
    write draw: (paint: Painter, width: number, height: number) -> ()
    function redraw(self): ()
    read pointerPressed: Signal<number, number, UIPointerButton> -- experimental
    read pointerReleased: Signal<number, number, UIPointerButton> -- experimental
    read pointerMoved: Signal<number, number> -- experimental
    read wheelTurned: Signal<number> -- experimental
    read hoverChanged: Signal<boolean> -- experimental
end

declare extern type Painter with
    function rect(self, options: PaintRectOptions): ()
    function line(self, options: PaintLineOptions): ()
    function circle(self, options: PaintCircleOptions): ()
    function shape(self, options: PaintShapeOptions): ()
    function image(self, options: PaintImageOptions): ()
    function text(self, options: PaintTextOptions): ()
end

export type PaintRectOptions = {
    read x: number?,
    read y: number?,
    read width: number?,
    read height: number?,
    read color: Color?,
    read corners: number?,
    read outline: number?,
}

export type PaintLineOptions = {
    read from: Point2,
    read to: Point2,
    read color: Color?,
    read width: number?,
}

export type PaintCircleOptions = {
    read x: number?,
    read y: number?,
    read radius: number,
    read color: Color?,
    read outline: number?,
}

export type PaintShapeOptions = {
    read points: { Point2 },
    read color: Color?,
}

export type PaintImageOptions = {
    read file: string,
    read x: number?,
    read y: number?,
    read width: number?,
    read height: number?,
    read rotation: number?,
    read region: { read x: number?, read y: number?, read width: number?, read height: number? }?,
    read tint: Color?,
    read tiles: boolean?,
    read fit: ("stretch" | "cover")?,
}

export type PaintTextOptions = {
    read text: string,
    read x: number?,
    read y: number?,
    read font: Font?,
    read textSize: number?,
    read color: Color?,
    read width: number?,
    read align: UIAlign?,
    read outline: number?,
    read outlineColor: Color?,
    read shadow: boolean?,
    read bold: boolean?,
}

export type UICanvasOptions = UIPosition & {
    read width: number,
    read height: number,
    read draw: (paint: Painter, width: number, height: number) -> (),
    read everyFrame: boolean?,
}

declare extern type Camera with -- experimental
    position: vector -- experimental
    rotation: vector -- experimental
    fieldOfView: number -- experimental
    function destroy(self): () -- experimental
    function isValid(self): boolean -- experimental
end

export type CameraOptions = { -- experimental
    read position: vector?, -- experimental
    read rotation: vector?, -- experimental
    read fieldOfView: number?, -- experimental
    read width: number?, -- experimental
    read height: number?, -- experimental
}

export type ViewOptions = {
    read position: vector,
    read lookAt: vector,
    read fieldOfView: number?,
}

-- What a camera rig is for, lowest first: how the game mode is seen, something the player is
-- using (a vehicle, a turret), and a short scene over everything (a death camera, an intro).
export type CameraLayer = "mode" | "tool" | "scene"

export type CameraProjection = "perspective" | "orthographic"

export type CameraTurn = "world" | "look" | "target"

export type CameraMovement = "look" | "camera" | "world"

export type CameraAim = "look" | "cursor"

export type CameraHearing = "camera" | "character"

export type CameraTarget = Player | Entity | vector

export type CameraBounds = {
    read min: vector,
    read max: vector,
}

export type CameraRigOptions = {
    read layer: CameraLayer?,
    read follow: CameraTarget?,
    read offset: vector?,
    read yaw: number?,
    read pitch: number?,
    read distance: number?,
    read turnWith: CameraTurn?,
    read position: vector?,
    read lookAt: vector?,
    read projection: CameraProjection?,
    read fieldOfView: number?,
    read size: number?,
    read minZoom: number?,
    read maxZoom: number?,
    read smoothSeconds: number?,
    read blendSeconds: number?,
    read collide: boolean?,
    read bounds: CameraBounds?,
    read movement: CameraMovement?,
    read aim: CameraAim?,
    read hearAt: CameraHearing?,
    read fadeWalls: boolean?,
    read fadeTag: string?,
    read roofTag: string?,
    read through: Entity?,
}

-- A camera the engine moves every frame (Cameras.rig). Change yaw, pitch, zoom, follow, or
-- offset and it eases there; destroy it to hand the view back.
declare extern type CameraRig with
    read layer: CameraLayer
    read isShown: boolean
    follow: CameraTarget
    offset: vector
    yaw: number
    pitch: number
    zoom: number
    position: vector?
    lookAt: vector?
    through: Entity?
    function glideTo(self, camera: Entity, seconds: number): ()
    function destroy(self): ()
    function isValid(self): boolean
end

export type CameraPickOptions = {
    read at: Point2?,
    read range: number?,
    read ignore: { read Entity | Player }?,
    read withTag: string?,
    read includeSelf: boolean?,
}

declare Cameras: {
    rig: (options: CameraRigOptions) -> CameraRig,
    toScreen: (position: vector) -> Point2?,
    rayAt: (point: Point2?) -> Ray?,
    pick: (options: CameraPickOptions?) -> RaycastHit?,
    create: (options: CameraOptions) -> Camera, -- experimental
    setView: (options: ViewOptions) -> (), -- deprecated: use Cameras.rig({ position, lookAt })
    clearView: () -> (), -- deprecated: use rig:destroy()
}

export type UIParent = UIPanel | UIScroll | UICard | UISection | UIWindow | UIScreen

-- A window players drag by its title bar and resize from its edges and corners (UI.window). It
-- holds widgets like a panel. resized fires at most once a frame while the player resizes it, and
-- closed when they press its close button, which hides it. With remember, it opens where the
-- player left it, kept in the mod's Storage as "window:" and the name.
declare extern type UIWindow extends UIWidget with
    title: string
    layout: UILayout
    columns: number
    gap: number
    minWidth: number
    minHeight: number
    maxWidth: number?
    maxHeight: number?
    movable: boolean
    resizable: boolean
    closable: boolean
    read remember: string?
    read resized: Signal<number, number>
    read closed: Signal<>
    function destroyChildren(self): ()
end

export type UITableCell = string | number

export type UITableSelection = "none" | "one" | "many"

export type UITableColumn = {
    read title: string,
    read width: number?,
    read align: UIAlign?,
    read sortable: boolean?,
}

-- Rows and columns that draw only the rows in view (UI.table), so thousands stay quick. Rows are
-- numbered as you gave them, whatever order they're shown in. selectionChanged gives the picked
-- rows' numbers; rowPressed is a double click, or Enter (A) in a table of one; rowSecondaryPressed
-- is a right click or Y; sorted gives the column and whether it's highest first.
declare extern type UITable extends UIWidget with
    columns: { UITableColumn }
    rows: { { UITableCell } }
    read rowCount: number
    selection: UITableSelection
    selected: { number }
    sortColumn: number?
    sortDescending: boolean
    rowHeight: number
    textSize: number
    font: Font?
    read selectionChanged: Signal<{ number }>
    read rowPressed: Signal<number>
    read rowSecondaryPressed: Signal<number>
    read sorted: Signal<number, boolean>
    dragKind: string?
    read dropKinds: { string }
    write dropKinds: { string }?
    read dropped: Signal<UIDrop>
    function setRow(self, row: number, cells: { UITableCell }): ()
    function addRow(self, cells: { UITableCell }): ()
    function removeRow(self, row: number): ()
    function showRow(self, row: number): ()
end

--- One item in a UI.tree: its id (unique in the tree), the text shown, a picture file in your mod
--- before it, the items under it, and whether its branch starts open.
export type UITreeItem = { -- experimental
    read id: string, -- experimental
    read text: string, -- experimental
    read icon: string?, -- experimental
    read children: { UITreeItem }?, -- experimental
    read open: boolean?, -- experimental
}

export type UITreeOptions = UIPlacement & { -- experimental
    read items: { UITreeItem }, -- experimental
    read selected: string?, -- experimental
    read rowHeight: number?, -- experimental
    read textSize: number?, -- experimental
    read font: Font?, -- experimental
    read dragKind: string?, -- experimental
    read dropKinds: { string }?, -- experimental
}

declare extern type UITree extends UIWidget with -- experimental
    items: { UITreeItem } -- experimental
    selected: string? -- experimental
    rowHeight: number? -- experimental
    dragKind: string? -- experimental
    read dropKinds: { string } -- experimental
    write dropKinds: { string }? -- experimental
    read dropped: Signal<UIDrop> -- experimental
    read selectionChanged: Signal<string?> -- experimental
    read itemPressed: Signal<string> -- experimental
    read itemSecondaryPressed: Signal<string> -- experimental
    read openChanged: Signal<string, boolean> -- experimental
    function setOpen(self, id: string, isOpen: boolean): () -- experimental
end

export type UITableOptions = UIPlacement & {
    read columns: { UITableColumn },
    read rows: { { UITableCell } }?,
    read selection: UITableSelection?,
    read selected: { number }?,
    read sortColumn: number?,
    read sortDescending: boolean?,
    read rowHeight: number?,
    read dragKind: string?,
    read dropKinds: { string }?,
    read textSize: number?,
    read font: Font?,
}

-- A color picker (UI.colorPicker): a square of hue across and saturation down, a brightness bar,
-- an alpha bar, a hex field, and the mod's recent colors. changed fires while the player picks, at
-- most once a frame; picked when they let go, press Enter (A), or leave it after using the keys,
-- and puts the color first in recent, which each mod keeps in its Storage as "colorPicker:recent".
declare extern type UIColorPicker extends UIWidget with
    color: Color
    alpha: boolean
    recent: { Color }
    read changed: Signal<Color>
    read picked: Signal<Color>
end

export type UIColorPickerOptions = UIPlacement & {
    read color: Color?,
    read alpha: boolean?,
    read recent: { Color }?,
}

export type UIKeyBinderDevice = "keyboard_mouse" | "controller"

-- The game's key binder for one of the mod's own actions (UI.keyBinder). The player clicks it and
-- presses a key (keyboard) or a button, trigger, or stick direction (controller), which goes on the
-- action as on the Keys page. Only the player's press changes it. changed gives the new input's name,
-- or nil for none; conflicts names the other actions on the same input.
declare extern type UIKeyBinder extends UIWidget with
    action: string
    device: UIKeyBinderDevice
    enabled: boolean
    textSize: number
    font: Font?
    read input: string?
    read text: string
    read conflicts: { string }
    read isListening: boolean
    read changed: Signal<string?>
end

export type UIKeyBinderOptions = UIPlacement & {
    read action: string,
    read device: UIKeyBinderDevice?,
    read enabled: boolean?,
    read textSize: number?,
    read font: Font?,
}

-- The key or button for an action as the player sees it right now (UI.keyIcon): a key cap, a
-- mouse, or the controller's own button, drawn in the theme. It changes by itself with the device
-- in use and when the player rebinds the action. keyText is what it shows as text, nil (and the
-- icon takes no room) when the device in use has nothing for the action.
declare extern type UIKeyIcon extends UIWidget with -- experimental
    action: string -- experimental
    read keyText: string? -- experimental
end

export type UIKeyIconOptions = UIPlacement & { -- experimental
    read action: string, -- experimental
}

export type UIWindowOptions = {
    read title: string,
    read anchor: UIAnchor?,
    read offset: Point2?,
    read width: number?,
    read height: number?,
    read minWidth: number?,
    read minHeight: number?,
    read maxWidth: number?,
    read maxHeight: number?,
    read movable: boolean?,
    read resizable: boolean?,
    read closable: boolean?,
    read remember: string?,
    read layout: UILayout?,
    read columns: number?,
    read gap: number?,
    read layer: UILayer?,
    read level: UILevel?,
    read visible: boolean?,
    read tooltip: string?,
}

-- A picture in the world holding widgets like a panel (UI.screen). Give it to widgets as their
-- parent. It's placed in the world, so it has no anchor, offset, layer, level, or tooltip.
declare extern type UIScreen with
    visible: boolean
    width: number
    height: number
    layout: UILayout
    columns: number
    gap: number
    box: UIBox
    everyFrame: boolean
    function destroy(self): ()
    function destroyChildren(self): ()
    function isValid(self): boolean
end

export type UIBillboard = boolean | "upright"

export type UIScreenOptions = {
    read position: vector?,
    read entity: (Entity | Player)?,
    read rotation: vector?,
    read billboard: UIBillboard?,
    read constantSize: boolean?,
    read onTop: boolean?,
    read size: Point2?,
    read surface: string?,
    read width: number?,
    read height: number?,
    read interactive: boolean?,
    read reach: number?,
    read everyFrame: boolean?,
    read layout: UILayout?,
    read columns: number?,
    read gap: number?,
    read box: UIBox?,
    read visible: boolean?,
}

-- Text floating in the world (UI.worldLabel), drawn by the world, not the HUD: cheap enough for
-- a name over every player.
declare extern type UIWorldLabel with
    text: string
    textSize: number
    color: Color
    visible: boolean
    position: vector
    function destroy(self): ()
    function isValid(self): boolean
end

export type UIWorldLabelOptions = {
    read text: string?,
    read position: vector?,
    read entity: (Entity | Player)?,
    read rotation: vector?,
    read billboard: UIBillboard?,
    read constantSize: boolean?,
    read onTop: boolean?,
    read textSize: number?,
    read color: Color?,
    read outline: number?,
    read outlineColor: Color?,
    read visible: boolean?,
}

declare Zones: {
    all: () -> { Zone },
    withTag: (tag: string) -> { Zone },
    at: (position: vector) -> { Zone },
}

-- The game's own card about letting others join, which the game fills in (UI.hostingCard).
declare extern type UIHostingCard with
    width: number
    function destroy(self): ()
    function isValid(self): boolean
end

export type UIHostingCardOptions = {
    read parent: UIParent,
    read width: number?,
}

-- keyText is what to call the action's key in a hint, for what the player last played with and
-- the keys they chose: "E", "Left click", "RB", or a PlayStation pad's "R1" and "✕". keyWords says
-- the same in words, for a tooltip or a screen reader: "Right bumper", "Cross button". Both are
-- nil when it has no key there.
declare extern type InputAction with
    read name: string
    read keyText: string?
    read keyWords: string?
    read pressed: Signal<>
    read released: Signal<>
    function isDown(self): boolean
end

-- Where a widget goes. Without a parent, anchor is where on the screen (top_left unless you
-- say); with one, it lines up inside the parent.
export type UIPosition = {
    read anchor: UIAnchor?,
    read parent: UIParent?,
    read offset: Point2?,
    read layer: UILayer?,
    read level: UILevel?,
    read visible: boolean?,
    read tooltip: string?,
    read grow: boolean?,
}

export type UIPlacement = UIPosition & {
    read width: number?,
    read height: number?,
}

export type UIBarOptions = UIPlacement & {
    read value: number | Binding<number>,
    read max: number | Binding<number>,
    read color: Color?,
}

export type UILabelOptions = UIPlacement & {
    read text: string,
    read role: UITextRole?,
    read textSize: number?,
    read font: Font?,
    read color: Color?,
    read align: UIAlign?,
    read verticalAlign: UIAlign?,
    read rich: boolean?,
}

export type UIPanelOptions = UIPlacement & {
    read layout: UILayout?,
    read columns: number?,
    read gap: number?,
    read box: UIBox?,
    read clickThrough: boolean?,
}

export type UIScrollOptions = UIPosition & {
    read width: number?,
    read height: number,
    read gap: number?,
    read followEnd: boolean?,
    read box: UIBox?,
    read scrollTop: number?,
}

export type UIButtonOptions = UIPlacement & {
    read text: string,
    read role: UITextRole?,
    read style: UIButtonStyle?,
    read selected: boolean?,
    read textSize: number?,
    read font: Font?,
    read enabled: boolean?,
    read align: UIAlign?,
}

export type UITextFieldOptions = UIPlacement & {
    read text: string?,
    read textSize: number?,
    read font: Font?,
    read placeholder: string?,
    read enabled: boolean?,
    read secret: boolean?,
    read keepTyping: boolean?,
}

export type UISliderOptions = UIPlacement & {
    read value: number?,
    read min: number?,
    read max: number?,
    read step: number?,
    read enabled: boolean?,
}

export type UICheckboxOptions = UIPlacement & {
    read text: string,
    read textSize: number?,
    read font: Font?,
    read checked: boolean?,
    read enabled: boolean?,
}

export type UICardOptions = UIPlacement & {
    read layout: UILayout?,
    read columns: number?,
    read gap: number?,
    read box: UIBox?,
    read style: UICardStyle?,
    read selected: boolean?,
    read dragKind: string?,
    read dropKinds: { string }?,
}

export type UITabsOptions = UIPlacement & {
    read tabs: { string },
    read selected: number?,
    read enabled: boolean?,
    read textSize: number?,
    read font: Font?,
}

export type UIDropdownOptions = UIPlacement & {
    read options: { string },
    read selected: number?,
    read enabled: boolean?,
    read textSize: number?,
    read font: Font?,
}

export type UISectionOptions = UIPlacement & {
    read title: string,
    read expanded: boolean?,
    read gap: number?,
    read textSize: number?,
    read font: Font?,
}

export type UIMenuOptions = UIPlacement & {
    read items: { string },
}

export type UIImageOptions = UIPlacement & {
    read model: string?,
    read parts: { read [string]: string }?,
    read partColors: { read [string]: Color }?,
    read group: { ModelPreviewPart }?, -- experimental
    read file: string?,
    read camera: Camera?,
    read dragKind: string?,
    read dropKinds: { string }?,
}

-- What UI.fit measures with, like UI.measure, and how many lines the text may take (1 to start).
export type UIFitOptions = {
    read font: Font?,
    read textSize: number?,
    read bold: boolean?,
    read lines: number?,
}

export type UIThemeColors = {
    panel: Color,
    side: Color,
    raised: Color,
    hover: Color,
    hoverSoft: Color,
    sunken: Color,
    line: Color,
    lineStrong: Color,
    text: Color,
    muted: Color,
    dim: Color,
    accent: Color,
    accentHover: Color,
    accentPressed: Color,
    accentSoft: Color,
    onAccent: Color,
    red: Color,
    green: Color,
    blue: Color,
    yellow: Color,
    teal: Color,
    focus: Color,
}

export type UIThemeSizes = {
    titleText: number,
    headingText: number,
    bodyText: number,
    smallText: number,
    row: number,
    control: number,
    corner: number,
    smallCorner: number,
    switchWidth: number,
    switchHeight: number,
    track: number,
    knob: number,
    focusRing: number,
    focusGap: number,
    gapTiny: number,
    gapSmall: number,
    gapMedium: number,
    gapLarge: number,
    gapHuge: number,
    gapGiant: number,
    hudText: number,
}

export type UITheme = {
    style: UIStyle,
    accent: Color,
    scale: number,
    colors: UIThemeColors,
    sizes: UIThemeSizes,
}

export type UIThemeSettings = {
    read style: UIStyle?,
    read accent: Color?,
    read scale: number?,
}

export type UIThemeOptions = UIThemeSettings -- deprecated: use UIThemeSettings

export type MaterialValue = number | Color | vector

export type LookProfile = "default" | "bodycam" | "cinematic"

export type ClientEvents = CommonEvents & {
    AnimationMarkerReached: Signal<Player, string, string>, -- experimental
    LocalPlayerSpawned: Signal<Player>,
    LocalPlayerDied: Signal<Player>,
    EntityStreamedIn: Signal<Entity>,
    EntityStreamedOut: Signal<number>,
    KeyPressed: Signal<KeyName>,
    KeyReleased: Signal<KeyName>,
    PlayerJoined: Signal<Player>,
    PlayerLeft: Signal<Player>,
    PlayerSpawned: Signal<Player>,
    PlayerDied: Signal<Player>,
    ActiveWeaponChanged: Signal<Player, Weapon?>,
    EntityRemoved: Signal<Entity>,
    SettingsOpened: Signal<>,
    SettingsClosed: Signal<>,
    ServerListChanged: Signal<>,
    InputDeviceChanged: Signal<InputDevice>,
    MouseFreeChanged: Signal<boolean>,
    TalkingChanged: Signal<Player, boolean>,
    ScreenResized: Signal<number, number>,
    ToastShown: Signal<Toast>, -- experimental
    HeldLookMoved: Signal<number, number>, -- experimental
    PermissionsChanged: Signal<Player>,
    RolesChanged: Signal<Player, { string }, { string }>,
    StatusAdded: Signal<Entity, AppliedStatus>,
    StatusChanged: Signal<Entity, AppliedStatus>,
    StatusRemoved: Signal<Entity, AppliedStatus>,
}

export type ClientNet = NetDefinitions & {
    send: <T>(descriptor: NetDescriptor<T>, payload: T) -> (),
    listen: <T>(descriptor: NetDescriptor<T>, handler: (payload: T) -> ()) -> Connection,
}

declare Players: PlayerRegistry<Player> & {
    shownNameOf: (matchId: string, name: string) -> string,
    shownText: (text: string) -> string,
}
declare Movement: SharedMovement -- experimental
--- Marks on the ground, on this screen only.
declare Decals: { -- experimental
    add: (options: DecalOptions) -> Decal, -- experimental
} -- experimental

--- What the tool gun aims at on a player's game (Tools.preview): the entity, or nil for the world,
--- the point and the surface's normal there, and the ragdoll's bone it's on, if any.
export type ToolCatch = { -- experimental
    read entity: Entity?, -- experimental
    read point: vector, -- experimental
    read normal: vector, -- experimental
    read bone: string?, -- experimental
}

--- What a tool will place, drawn see-through before the click (Tools.onPreview): a model, where it
--- goes, and how it's turned, in degrees.
export type ToolGhost = { -- experimental
    read model: string, -- experimental
    read position: vector, -- experimental
    read rotation: vector?, -- experimental
}

--- Tools for the tool gun, on a player's game. onPreview says what one of your tools will place,
--- from what the player aims at and their settings, or nil for nothing; preview asks the defining
--- mod's hook, as the tool gun does each frame.
declare Tools: SharedTools & { -- experimental
    onPreview: (tool: string, hook: (catch: ToolCatch, settings: { read [string]: number | boolean | string }) -> ToolGhost?) -> Connection, -- experimental
    preview: (tool: string, catch: ToolCatch, settings: { read [string]: number | boolean | string }) -> ToolGhost?, -- experimental
} -- experimental

--- A kind of entity on a player's game (Entities.define, by the same name as on the server): its
--- model, and what players' games do with it. onSpawned runs when one comes into reach or the kind
--- is defined, onStep each frame it's in reach, and onRemoved when it leaves reach or is removed.
export type ClientEntityDefinition = { -- experimental
    read model: string, -- experimental
    read onSpawned: ((entity: Entity) -> ())?, -- experimental
    read onStep: ((entity: Entity, seconds: number) -> ())?, -- experimental
    read onRemoved: ((entity: Entity) -> ())?, -- experimental
}

--- A kind of entity on a player's game: its full name, and all to list those in reach.
export type ClientEntityKind = { -- experimental
    read name: string, -- experimental
    all: (self: ClientEntityKind) -> { Entity }, -- experimental
}

declare Entities: EntityRegistry<Entity> & {
    personOf: (entity: Entity) -> Player?,
    define: (name: string, definition: ClientEntityDefinition) -> ClientEntityKind, -- experimental
}
declare Physics: PhysicsQueries & {
    jointsOf: (entity: Entity) -> { Joint },
}
declare Events: ClientEvents
declare Sounds: SoundPlayer & {
    mix: () -> CurrentSoundMix,
    output: () -> "speakers" | "headphones",
}
declare Net: ClientNet
declare Permissions: {
    has: (player: Player, name: string | PermissionDescriptor) -> boolean,
}
-- The freedoms this server has, as they are for LocalPlayer: whether they may use each, why not (reason),
-- and whether it's on.
export type OwnFreedom = {
    read name: string,
    read title: string,
    read isAllowed: boolean,
    read isOn: boolean,
    read reason: string?,
}
declare Freedoms: {
    all: () -> { OwnFreedom },
}
declare Undo: {
    entriesOf: (player: Player) -> { UndoEntry },
}
declare Use: {
    read range: number,
    targetOf: (player: Player) -> Entity?,
    target: () -> Entity?, -- deprecated: use targetOf(LocalPlayer)
}

-- A status on something, as this player's game was told: only the
-- statuses its visibleTo lets this player see.
export type AppliedStatus = {
    read name: string,
    read stacks: number,
    read secondsLeft: number,
    read duration: number,
}

declare Status: {
    of: (target: Entity) -> { AppliedStatus },
    get: (target: Entity, status: string | StatusDescriptor) -> AppliedStatus?,
}

-- One line of the interaction menu, from Interactions.ask. text and
-- group come translated into the player's language.
export type OfferedInteraction = {
    read name: string,
    read text: string,
    read group: string?,
    read icon: string?,
    read count: number?, -- experimental
    read refusal: string?, -- experimental
}

export type InteractionOffer = {
    read target: Entity?,
    read interactions: { OfferedInteraction },
    read targets: { Entity }?, -- experimental
    read waitSeconds: number?,
}

export type InteractionAskOptions = { -- experimental
    read targets: { Entity }?, -- experimental
}

declare Interactions: {
    read range: number,
    ask: (answer: (offer: InteractionOffer) -> (), options: InteractionAskOptions?) -> (),
    run: (name: string, answer: ((answer: RequestAnswer) -> ())?) -> (),
}

export type ToastOptions = {
    read seconds: number?,
    read key: string?,
}

-- A toast as the drawer gets it (Events.ToastShown): its text in the player's language, how
-- long to show it, the mod that made it, its key if it has one, and whether the server sent it.
export type Toast = {
    read text: string,
    read seconds: number,
    read mod: string,
    read key: string?,
    read isFromServer: boolean,
}

declare Toasts: { -- experimental
    show: (text: string, options: ToastOptions?) -> (), -- experimental
}

declare LocalPlayer: Player

declare UI: {
    bar: (options: UIBarOptions) -> UIBar,
    label: (options: UILabelOptions) -> UILabel,
    panel: (options: UIPanelOptions) -> UIPanel,
    scroll: (options: UIScrollOptions) -> UIScroll,
    window: (options: UIWindowOptions) -> UIWindow,
    table: (options: UITableOptions) -> UITable,
    tree: (options: UITreeOptions) -> UITree, -- experimental
    colorPicker: (options: UIColorPickerOptions) -> UIColorPicker,
    keyBinder: (options: UIKeyBinderOptions) -> UIKeyBinder,
    keyIcon: (options: UIKeyIconOptions) -> UIKeyIcon, -- experimental
    button: (options: UIButtonOptions) -> UIButton,
    textField: (options: UITextFieldOptions) -> UITextField,
    slider: (options: UISliderOptions) -> UISlider,
    checkbox: (options: UICheckboxOptions) -> UICheckbox,
    copy: (text: string) -> (),
    report: (player: Player?) -> (),
    openVoiceSettings: () -> (),
    openSettings: () -> (),
    openMods: (modId: string?) -> (),
    openHelp: (address: string) -> (),
    card: (options: UICardOptions) -> UICard, -- experimental
    hostingCard: (options: UIHostingCardOptions) -> UIHostingCard,
    image: (options: UIImageOptions) -> UIImage, -- experimental
    screen: (options: UIScreenOptions) -> UIScreen,
    worldLabel: (options: UIWorldLabelOptions) -> UIWorldLabel,
    canvas: (options: UICanvasOptions) -> UICanvas,
    tabs: (options: UITabsOptions) -> UITabs,
    dropdown: (options: UIDropdownOptions) -> UIDropdown,
    section: (options: UISectionOptions) -> UISection,
    menu: (options: UIMenuOptions) -> UIMenu,
    mouse: () -> Point2,
    screenSize: () -> (number, number),
    toScreen: (position: vector) -> Point2?, -- deprecated: use Cameras.toScreen
    font: (options: { read file: string }) -> Font,
    measure: (
        text: string,
        options: { read font: Font?, read textSize: number?, read bold: boolean? }?
    ) -> (number, number),
    fit: (text: string, width: number, options: UIFitOptions?) -> string,
    escape: (text: string) -> string,
    setTheme: (theme: UIThemeSettings) -> (), -- experimental
    getTheme: () -> UITheme,
}

declare Spawnlist: SharedSpawnlist & {
    canUse: (item: SpawnItem | string, player: Player?) -> boolean,
    request: (item: SpawnItem | string, answer: ((answer: RequestAnswer) -> ())?) -> (),
}

export type SessionStartOptions = {
    read gameMode: string,
    read map: string?,
    read hosted: boolean?,
    read listed: boolean?,
    read title: string?,
    read voiceQuality: VoiceQuality?,
    read password: string?,
    read rating: AgeRating?,
    read name: string?,
    read maxPlayers: number?,
    read bots: BotFill?,
    read settings: { read [string]: ModeSettingValue }?,
}

export type SessionJoinOptions = {
    read address: string,
    read port: number?,
    read name: string?,
    read password: string?,
}

-- The game mode's line on the player's Discord, under the game's own "Traitor on Foundry".
-- Leave state out to go back to the game's own line.
export type PresenceOptions = {
    read state: string?,
}

export type RecentServer = {
    read address: string,
    read title: string,
}

export type RecentGame = {
    read gameMode: string,
    read map: string,
    read hosted: boolean,
    read listed: boolean,
    read maxPlayers: number?,
    read playedAt: number,
    read bots: BotFill?,
    read settings: { read [string]: ModeSettingValue }?,
}

export type ListedServer = {
    read address: string,
    read port: number,
    read title: string,
    read description: string?,
    read gameMode: string?,
    read subName: string?,
    read map: string?,
    read players: number,
    read maxPlayers: number,
    read rating: AgeRating?,
    read hasPassword: boolean,
    read version: string?,
    read pingSeconds: number?,
    read tags: { string },
    read isFavorite: boolean,
    read isListed: boolean,
    read mode: string?, -- deprecated: use gameMode
    read subMode: string?, -- deprecated: use subName
}

export type ServerAddress = {
    read address: string,
    read port: number,
}

export type ServerListState = "idle" | "finding" | "ready" | "unreachable"

export type ServerList = {
    read state: ServerListState,
    read servers: { ListedServer },
    read isAsking: boolean,
    read problem: string?,
    read helpPage: string?,
}

declare Voice: {
    startTalking: () -> (),
    stopTalking: () -> (),
    talk: (isTalking: boolean) -> (), -- deprecated: use startTalking or stopTalking
    isTalking: (player: Player) -> boolean,
    mute: (player: Player) -> (),
    unmute: (player: Player) -> (),
    setMuted: (player: Player, isMuted: boolean) -> (), -- deprecated: use mute or unmute
    isMuted: (player: Player) -> boolean,
    isAllowed: () -> boolean,
    hearers: () -> { Player },
    getReach: () -> VoiceReach,
    getReachMeters: () -> number,
    quality: () -> VoiceQuality,
}

declare Session: {
    current: () -> SessionDescriptor?,
    isReplay: () -> boolean,
    getGravity: () -> vector, -- experimental
    getTimeScale: () -> number, -- experimental
    gameModes: () -> { GameModeDescriptor },
    maps: (gameMode: string?) -> { MapDescriptor },
    mapFit: (gameMode: string, map: string) -> MapFit,
    start: (options: SessionStartOptions) -> (),
    join: (options: SessionJoinOptions) -> (),
    recentGames: () -> { RecentGame },
    forgetRecentGame: (gameMode: string, map: string) -> (),
    recentServers: () -> { RecentServer },
    forgetRecentServer: (address: string) -> (),
    serverList: () -> ServerList,
    refreshServerList: () -> (),
    addFavorite: (server: ServerAddress) -> (),
    removeFavorite: (server: ServerAddress) -> (),
    playerName: () -> string?,
    leave: () -> (),
    setPresence: (options: PresenceOptions) -> (),
    quit: () -> (),
    hasMapEditor: () -> boolean,
    openMapEditor: (map: string?) -> (),
}

export type ControllerButton =
    "A" | "B" | "X" | "Y" | "LeftShoulder" | "RightShoulder" | "LeftStick" | "RightStick"
    | "Back" | "Start" | "DpadUp" | "DpadDown" | "DpadLeft" | "DpadRight"
    | "LeftTrigger" | "RightTrigger"
    | "LeftStickUp" | "LeftStickDown" | "LeftStickLeft" | "LeftStickRight"
    | "RightStickUp" | "RightStickDown" | "RightStickLeft" | "RightStickRight"

-- A controller's buttons, triggers and stick pushes as keys (Events.KeyPressed and key settings):
-- the button's name with "Pad" before it, so "PadY" is never the keyboard's "Y".
export type PadKeyName =
    "PadA" | "PadB" | "PadX" | "PadY" | "PadLeftShoulder" | "PadRightShoulder" | "PadLeftStick"
    | "PadRightStick" | "PadBack" | "PadStart" | "PadDpadUp" | "PadDpadDown" | "PadDpadLeft"
    | "PadDpadRight" | "PadLeftTrigger" | "PadRightTrigger"
    | "PadLeftStickUp" | "PadLeftStickDown" | "PadLeftStickLeft" | "PadLeftStickRight"
    | "PadRightStickUp" | "PadRightStickDown" | "PadRightStickLeft" | "PadRightStickRight"

-- The game's names for keys, mouse buttons and a controller's buttons as keys. The key under
-- Escape opens the console, so it has no name here.
export type KeyName =
    "A" | "B" | "C" | "D" | "E" | "F" | "G" | "H" | "I" | "J" | "K" | "L" | "M"
    | "N" | "O" | "P" | "Q" | "R" | "S" | "T" | "U" | "V" | "W" | "X" | "Y" | "Z"
    | "0" | "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9"
    | "F1" | "F2" | "F3" | "F4" | "F5" | "F6" | "F7" | "F8" | "F9" | "F10" | "F11" | "F12"
    | "F13" | "F14" | "F15" | "F16" | "F17" | "F18" | "F19" | "F20" | "F21" | "F22" | "F23"
    | "F24"
    | "Space" | "Enter" | "Escape" | "Tab" | "Backspace" | "Insert" | "Delete" | "Home" | "End"
    | "PageUp" | "PageDown" | "Up" | "Down" | "Left" | "Right"
    | "Shift" | "Ctrl" | "Alt" | "Meta" | "CapsLock" | "NumLock" | "ScrollLock" | "Pause"
    | "PrintScreen" | "Menu"
    | "Minus" | "Equal" | "BracketLeft" | "BracketRight" | "Backslash" | "Semicolon"
    | "Apostrophe" | "Comma" | "Period" | "Slash"
    | "Numpad0" | "Numpad1" | "Numpad2" | "Numpad3" | "Numpad4" | "Numpad5" | "Numpad6"
    | "Numpad7" | "Numpad8" | "Numpad9" | "NumpadAdd" | "NumpadSubtract" | "NumpadMultiply"
    | "NumpadDivide" | "NumpadPeriod" | "NumpadEnter"
    | "MouseLeft" | "MouseRight" | "MouseMiddle" | "WheelUp" | "WheelDown" | "MouseBack"
    | "MouseForward"
    | PadKeyName

-- pushToTalk = true makes it a talk key: Voice.startTalking() works while it's held. Its keys and
-- buttons must be ones no other action has.
export type InputActionOptions = {
    read keys: { KeyName }?,
    read buttons: { ControllerButton }?,
    read title: string?,
    read category: string?,
    read pushToTalk: boolean?,
}

export type InputActionDescriptor = {
    read name: string,
    read title: string,
    read category: string,
    read keys: { KeyName },
    read buttons: { ControllerButton },
    read isChanged: boolean,
    read isPushToTalk: boolean,
}

export type InputDevice = "keyboard_mouse" | "controller"

export type LookSettings = {
    read mouseSensitivity: number,
    read stickSensitivity: number,
    read invertY: boolean,
    read fieldOfView: number,
}

export type DefaultKeySettings = {
    read keys: { KeyName }?,
    read buttons: { ControllerButton }?,
}

export type KeyChoice = DefaultKeySettings -- deprecated: use DefaultKeySettings

-- action makes the action if no one has yet; getAction only looks one up, and gives nil for an
-- action the game or a mod hasn't made.
declare Input: {
    action: (name: string, options: InputActionOptions?) -> InputAction,
    getAction: (name: string) -> InputAction?,
    actions: () -> { InputActionDescriptor },
    lastDevice: () -> InputDevice,
    setDefaultKeys: (name: string, keys: DefaultKeySettings) -> (),
    look: () -> LookSettings,
    freeMouse: () -> (),
    captureMouse: () -> (),
    setMouseFree: (isFree: boolean) -> (), -- deprecated: use freeMouse or captureMouse
    isMouseFree: () -> boolean,
    holdLook: (isHeld: boolean) -> (), -- experimental
    pointer: () -> Point2?, -- experimental
}

-- What Materials.setParameter can change. Each preset has some of them: paint has color;
-- wind_foliage has windStrength, windSpeed, and color; water has color, waveHeight, and
-- waveSpeed; glass has color and roughness; emissive has color and brightness.
export type MaterialParameter =
    "color" | "windStrength" | "windSpeed" | "waveHeight" | "waveSpeed" | "roughness"
    | "brightness"

declare Materials: {
    usePreset: (entity: Entity, preset: MaterialPreset) -> (),
    setParameter: (entity: Entity, name: MaterialParameter | string, value: MaterialValue | boolean | string) -> (),
    useShader: (entity: Entity, shader: string?, parameters: ShaderParameters?) -> (), -- experimental
    shaders: () -> { string }, -- experimental
}

export type FlashOptions = {
    read color: Color?,
    read duration: number,
}

export type GraphicsPreset = "low" | "medium" | "high" | "ultra"
export type ShadowQuality = "low" | "medium" | "high" | "ultra"
export type FogDetail = "low" | "high"
export type CornerShading = "map" | "on" | "high"
export type BounceLight = "map" | "on"
export type Reflections = "off" | "half" | "full"
export type ModelDetail = "low" | "high"
export type EdgeSmoothing = "off" | "fxaa" | "smaa"
export type Upscaler = "fsr1" | "fsr2"
export type VsyncMode = "off" | "on" | "adaptive" | "mailbox"
export type DisplayMode = "windowed" | "borderless" | "fullscreen"

export type CurrentGraphics = {
    read preset: GraphicsPreset | "custom",
    read liveLighting: boolean,
    read shadows: ShadowQuality,
    read fog: boolean,
    read fogDetail: FogDetail,
    read screenEffects: boolean,
    read occlusion: CornerShading,
    read bounceLight: BounceLight,
    read reflections: Reflections,
    read modelDetail: ModelDetail,
    read renderScale: number,
    read msaa: number,
    read edgeSmoothing: EdgeSmoothing,
    read taa: boolean,
    read upscaler: Upscaler,
    read textureFiltering: number,
    read hdTextures: boolean,
    read vsync: VsyncMode,
    read displayMode: DisplayMode,
    read frameLimit: number,
    read variableRefresh: boolean,
    read photo: boolean,
    read photoScale: number,
    read focusDistance: number,
}

export type ColorBlindMode = "off" | "protanopia" | "deuteranopia" | "tritanopia"

export type CurrentAccessibility = {
    read textScale: number,
    read highContrast: boolean,
    read colorBlind: ColorBlindMode,
    read calmerFlashes: boolean?,
    read cameraShake: number,
    read viewBob: number,
    read captions: boolean,
    read streamerMode: boolean,
    read lessBlood: boolean?,
    read hints: boolean,
    read showFps: boolean,
    read showPing: boolean,
    read toggleCrouch: boolean,
    read toggleRun: boolean,
    read toggleAim: boolean,
    read toggleTalk: boolean,
    read aimSensitivity: number,
    read stickDeadzone: number,
}

declare Accessibility: {
    current: () -> CurrentAccessibility,
}

declare Graphics: {
    current: () -> CurrentGraphics,
}

export type UnderwaterSettings = {
    read murk: Color?,
    read sightRange: number?,
    read muffle: boolean?,
}

export type UnderwaterLook = UnderwaterSettings -- deprecated: use UnderwaterSettings

-- How Looks.setBackdrop blurs and darkens the world behind your menu, each from 0 to 1: blur 1
-- and shade 0.35 by default. The blur needs screen effects on in the player's graphics settings;
-- without them it only darkens. It never goes darker than 0.8, and it's under every window.
export type BackdropSettings = {
    read blur: number?,
    read shade: number?,
}

--- Fog of war (Looks.setFogOfWar): the area it covers, its middle and its size in meters (x and z
--- across, y how far up and down), the size of its cells (1 m by default, at most 512 cells on a
--- side), how far the player sees (10 m by default, up to 100), and how bright a place explored
--- before is while out of sight, from 0 to 1 (0.35 by default).
export type FogOfWarSettings = { -- experimental
    read position: vector, -- experimental
    read size: vector, -- experimental
    read cellSize: number?, -- experimental
    read sightRange: number?, -- experimental
    read exploredBrightness: number?, -- experimental
}

declare Looks: {
    apply: (profile: LookProfile) -> (),
    current: () -> LookProfile,
    set: (settings: ScreenLook?) -> (),
    get: () -> ScreenLook,
    flash: (options: FlashOptions) -> (),
    setUnderwater: (settings: UnderwaterSettings | false) -> (),
    setBackdrop: (settings: BackdropSettings | false) -> (),
    setFogOfWar: (settings: FogOfWarSettings | false) -> (), -- experimental
    getFogOfWar: () -> FogOfWarSettings?, -- experimental
    revealFogOfWar: (position: vector, radius: number) -> (), -- experimental
}

export type WeaponPositions = {
    read holdOffset: { read position: vector?, read rotation: vector? }?,
    read aimPoint: (vector | false)?,
    read muzzlePoint: (vector | false)?,
    read ejectPoint: (vector | false)?,
}

export type CurrentWeaponPositions = {
    read holdOffset: { read position: vector, read rotation: vector },
    read aimPoint: vector?,
    read muzzlePoint: vector?,
    read ejectPoint: vector?,
}

declare Weapons: WeaponsService & {
    tune: (weapon: WeaponDescriptor | string, positions: WeaponPositions) -> CurrentWeaponPositions, -- experimental
    positionsOf: (weapon: WeaponDescriptor | string) -> CurrentWeaponPositions, -- experimental
    viewModelPoint: (point: vector) -> vector?, -- experimental
    inspect: () -> (), -- experimental
}

--- How Arms.pose eases in, and, for an animation pack's clip, whether it goes round, how fast, and
--- which bones it moves (each with every bone under it, by the arms' names or the humanoid's).
export type ArmsPoseOptions = { -- experimental
    read blendSeconds: number?, -- experimental
    read looping: boolean?, -- experimental
    read speed: number?, -- experimental
    read bones: { string }?, -- experimental
}

--- How fast Arms.play plays, and, for an animation pack's clip, which bones it moves.
export type ArmsPlayOptions = { -- experimental
    read speed: number?, -- experimental
    read bones: { string }?, -- experimental
}

-- Arms poses are named layers that stack. Each mod's names are its own, so two mods' "aim"
-- poses never replace each other.
declare Arms: {
    pose: (name: string, bones: { [string]: vector } | string, options: ArmsPoseOptions?) -> (), -- experimental
    clear: (name: string, options: { read blendSeconds: number? }?) -> (), -- experimental
    play: (clip: string, options: ArmsPlayOptions?) -> (), -- experimental
    bonePosition: (bone: string) -> vector?, -- experimental
    boneOffset: (bone: string, point: vector) -> vector?, -- experimental
}

declare Console: {
    run: (code: string, realm: Realm?) -> (), -- experimental
    command: (name: string, options: ConsoleCommandOptions, handler: (text: string) -> ()) -> Connection,
    runCommand: (text: string) -> boolean,
    commands: () -> { ConsoleCommandDescriptor },
}

export type ModelDescriptor = {
    read name: string,
    read kind: "prop" | "rig",
    read surface: string?,
    read mass: number?,
    read health: number?,
    read pieces: { string },
    read parts: { ModelPartDescriptor },
    read bones: { BoneDescriptor },
    read clips: { ClipDescriptor },
    read shapes: { string },
}

export type ModelFacts = ModelDescriptor -- deprecated: use ModelDescriptor

export type ModelPreviewOptions = {
    read rotation: vector?,
}

-- One model of a preview group, placed from the group's position and turned with it.
export type ModelPreviewPart = {
    read model: string,
    read offset: vector?,
    read rotation: vector?,
}

-- Where a bone goes in the world, and how it's turned (ModelPreview:setBones).
export type BonePlace = {
    read position: vector,
    read rotation: vector,
}

export type ModelPreviewPlayOptions = {
    read time: number?,
    read speed: number?,
}

declare extern type ModelPreview with
    read id: number
    position: vector
    rotation: vector
    seeThrough: number
    color: Color?
    read time: number
    function isValid(self): boolean
    function play(self, clip: string, options: ModelPreviewPlayOptions?): ()
    function stop(self): ()
    function setPose(self, bones: Pose): ()
    function setBones(self, bones: { [string]: BonePlace } | { EntityBone }): ()
    function bonePosition(self, bone: string): vector?
    function bonePositions(self): { [string]: vector }
    function destroy(self): ()
end

declare Models: {
    names: (filter: { read kind: ("rig" | "prop")? }?) -> { string },
    get: (name: string) -> ModelDescriptor?,
    define: (name: string, definition: ModelDefinition) -> string, -- experimental
    preview: (name: string, position: vector, options: ModelPreviewOptions?) -> ModelPreview, -- experimental
    previewGroup: (parts: { ModelPreviewPart }, position: vector, options: ModelPreviewOptions?) -> ModelPreview, -- experimental
    points: (model: string) -> { [string]: ModelPoint }, -- experimental
}

--- A clip a body can play (Animation.clips): its name, its duration in seconds, whether it goes round
--- by itself, and its markers, by name, in seconds into the clip.
export type AnimationClip = { -- experimental
    read name: string, -- experimental
    read duration: number, -- experimental
    read isLooping: boolean, -- experimental
    read markers: { read [string]: number }, -- experimental
}

--- What plays on one layer of a person, as this game shows it (Animation.playing): the server
--- decides it, and its time is the server's clock.
export type AnimationPlaying = { -- experimental
    read clip: string, -- experimental
    read layer: number, -- experimental
    read time: number, -- experimental
    read speed: number, -- experimental
    read weight: number, -- experimental
    read duration: number, -- experimental
    read isLooping: boolean, -- experimental
}

--- Animation on a player's game: what the server plays, read here. rigOf works as on the
--- server. setMoveClips changes what bodies on this game play while they move, land, swim,
--- climb, sit, drive, or talk, any you leave out staying as they were, and false turns them all off.
--- A person the server gave moves of their own (Animation.setMoves) plays those first; movesOf
--- names them, or nil.
--- Events.AnimationMarkerReached fires with the person, the marker, and the clip each time a clip
--- this game shows passes a marker, on the tick the server's clock reaches it, for footsteps and
--- dust in step.
declare Animation: SharedAnimation & { -- experimental
    clips: (personOrModel: Player | string) -> { AnimationClip }, -- experimental
    playing: (person: Player) -> { AnimationPlaying }, -- experimental
    rigOf: (personOrModel: Player | string) -> AnimationRig?, -- experimental
    setMoveClips: (clips: AnimationMoveClips | false) -> (), -- experimental
    movesOf: (person: Player) -> string?, -- experimental
} -- experimental

export type LineOptions = {
    read color: Color?,
    read width: number?,
    read onTop: boolean?,
}

declare Profiler: {
    report: () -> ProfileReport,
    memory: () -> ProfileMemory, -- experimental
    reset: () -> (),
    startDetail: () -> (),
    stopDetail: () -> (),
    startRecording: (options: ProfileRecordingOptions?) -> (), -- experimental
    stopRecording: () -> (), -- experimental
    samples: () -> ProfileSamples, -- experimental
    measure: (name: string, work: (...any) -> ...any, ...any) -> ...any, -- experimental
}

declare extern type LightHandle with
    position: vector
    direction: vector
    enabled: boolean
    brightness: number
    color: Color
    function isValid(self): boolean
    function destroy(self): ()
    function remove(self): () -- deprecated: use destroy
end

export type LightOptions = {
    read color: Color?,
    read brightness: number?,
    read range: number?,
    read angle: number?,
    read shadows: boolean?,
    read flicker: number?,
}

declare Lights: {
    spot: (options: LightOptions?) -> LightHandle,
    point: (options: LightOptions?) -> LightHandle,
}

-- How a jiggle chain springs (entity:jiggle): stiffness pulls it back to its pose (0 to 4, 1 to
-- start), damping loosens it toward its tip (0 to 1, 0 to start), gravity pulls it down in metres
-- a second squared (-10 to 10, 0 to start; below 0 pulls up), drag slows its swing (0 to 1, 0.4
-- to start), radius is each bone's size for colliding (0 to 1 m, 0.02 to start), and tip is the
-- last bone (the end of its first children to start).
export type JiggleOptions = {
    read stiffness: number?,
    read damping: number?,
    read gravity: number?,
    read drag: number?,
    read radius: number?,
    read tip: string?,
}

-- What a jiggle chain bumps into (entity:jiggleCollider): a sphere of a radius around the bone,
-- or a capsule of a radius running height metres along the bone, rounded ends included.
export type JiggleCollider = { read sphere: number } | { read capsule: number, read height: number }

-- How a part sways (entity:wobble): amount is how far (0 to 1, 0.3 to start), speed how many
-- sways a second (0.1 to 10, 2 to start), and axis the part's own up (vector.create(0, 1, 0) to
-- start).
export type WobbleOptions = {
    read amount: number?,
    read speed: number?,
    read axis: vector?,
    read mask: ("red" | "green" | "blue" | "alpha")?, -- experimental
}

declare Lines: {
    draw: (from: vector, to: vector, options: LineOptions?) -> (),
}

export type Anchor = UIAnchor -- deprecated: use UIAnchor
export type ShaderPreset = MaterialPreset -- deprecated: use MaterialPreset
