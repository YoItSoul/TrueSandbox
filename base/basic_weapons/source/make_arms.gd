extends SceneTree

## Makes assets/models/arms.glb, the arms Basic Weapons' holds are seen with in first person: Base's
## mannequin (base/bodies, CC-BY 4.0, see CREDITS.md) with only its arms' mesh kept, and a clip for
## each moment of each hold. A clip places three bones: the gun (ik_hand_gun) from the eyes, and
## each hand (ik_hand_r, ik_hand_l) on the gun. The game bends the arms to the hands. Every number
## here is our own.
##
## Run from the repository: godot --headless --path . -s modding/base/basic_weapons/source/make_arms.gd

const BODY := "res://modding/base/bodies/assets/models/open_mannequin.glb"
const OUTPUT := "res://modding/base/basic_weapons/assets/models/arms.glb"
const MELEE_FEEL := "res://modding/base/basic_weapons/assets/feel/basic_melee.json"
## The melee hold's swing, as keys of [share of the swing, the gun's move, its turn in degrees],
## measured from where the hand holds it: up and back, down through the middle at the blow (0.3 of
## a second in), on through to the lower left, and back. +X is the holder's left, +Z ahead.
const SWING_KEYS := [
	[0.0, Vector3(), Vector3()],
	[0.22, Vector3(-0.05, 0.22, -0.05), Vector3(25, 0, -5)],
	[0.3, Vector3(0.0, 0.28, -0.35), Vector3(-130, 0, -10)],
	[0.45, Vector3(0.4, -0.25, 0.1), Vector3(-130, 0, -10)],
	[0.7, Vector3(0.12, -0.08, 0.05), Vector3(-50, 0, 0)],
	[1.0, Vector3(), Vector3()],
]
const SWING_SECONDS := 1.0
## The reload: how long it is, and when the left hand takes the magazine out and puts it back.
const RELOAD_SECONDS := 2.1
const RELOAD_TAKE := 0.45
const RELOAD_PUT := 1.6
const SWING_STEP := 1.0 / 60.0
const ARM_BONES := ["upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb", "weapon"]
## Where the game's first-person view sits on the head bone, in the bone's own axes: the same as
## kCameraInHead in host/src/view/fps/held_weapon_pose.cpp, so every grip is placed from the eyes
## the player actually looks from. On this body that's 2 cm up and 7.7 cm ahead of the head.
const CAMERA_IN_HEAD := Transform3D(Basis(Quaternion(0.5, -0.5, 0.5, 0.5)), Vector3(0.02, -0.077, 0.035))
const FORWARD := Vector3(0, 0, 1)
const RIGHT := Vector3(-1, 0, 0)
## Basic Weapons' guns turn around in their holdOffset, so the gun's bone faces the other way.
const KEYED_BONES := ["ik_hand_gun", "ik_hand_r", "ik_hand_l", "upperarm_r", "lowerarm_r", "hand_r", "upperarm_l", "lowerarm_l", "hand_l"]
const WEAPON_TURN := Transform3D(Basis(Vector3.UP, PI), Vector3())

## Each hold: where the gun's grip is from the eyes, and where each wrist is from the grip, in
## the gun (its barrel along -Z, made with its grip at the origin, +X to the shooter's right). A
## cupped left hand wraps the right one, as on a pistol; otherwise it holds the handguard from below.
## The rifle's left wrist is on rifle_basic's hand_l point (assets/models.toml), so the clip and
## the point agree. The melee hold swings a crowbar in the right hand, like the melee packs'
## one-handed chop: the left hand stays low out of sight, and since the feel says isOneHanded, it
## stays there while the swing moves the gun. The grenade hold keeps a grenade in the right hand,
## low to the right, and the left hand down out of sight too. "magwell" is where the left wrist is
## when the hand holds the gun's magazine (source/split_magazines.py makes it a node of its own):
## just under the magazine's base, so the reload can take it out and put it back.
const HOLDS := {
	"rifle": {"gun": Vector3(-0.085, -0.15, 0.30), "right": Vector3(0, -0.06, 0.08), "left": Vector3(-0.04, -0.05, -0.2), "magwell": Vector3(-0.035, -0.18, -0.06), "cupped": false},
	"pistol": {"gun": Vector3(-0.02, -0.15, 0.36), "right": Vector3(0, -0.05, 0.07), "left": Vector3(-0.05, -0.08, 0.05), "magwell": Vector3(-0.03, -0.15, 0.01), "cupped": true},
	"melee": {"gun": Vector3(-0.16, -0.24, 0.32), "right": Vector3(0, -0.03, 0.07), "left": Vector3(0.3, -0.45, 0.1), "cupped": false},
	"grenade": {"gun": Vector3(-0.14, -0.2, 0.34), "right": Vector3(0, -0.03, 0.03), "left": Vector3(0.3, -0.45, 0.1), "cupped": false},
}

var skeleton: Skeleton3D
var skeleton_path := ""
var player := AnimationPlayer.new()
var library := AnimationLibrary.new()


func _initialize() -> void:
	var scene := load_scene(BODY)
	skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	skeleton_path = String(scene.get_path_to(skeleton))
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mesh.mesh = arms_only(mesh)
	for hold: String in HOLDS:
		add_clips(hold, HOLDS[hold])
	player.name = "AnimationPlayer"
	player.add_animation_library("", library)
	scene.add_child(player)
	player.owner = scene
	print("eye offset from head: %s" % eye_in_head())
	write_melee_feel()
	save(scene)
	quit()


func load_scene(path: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	document.append_from_file(ProjectSettings.globalize_path(path), state)
	return document.generate_scene(state) as Node3D


func is_arm(bone: int) -> bool:
	if bone < 0:
		return false
	var bone_name := skeleton.get_bone_name(bone)
	return ARM_BONES.any(func(part: String) -> bool: return bone_name.begins_with(part))


## Keeps the triangles whose every corner is mostly moved by an arm's bone.
func arms_only(instance: MeshInstance3D) -> ArrayMesh:
	var skin := instance.skin
	var kept := ArrayMesh.new()
	for surface in instance.mesh.get_surface_count():
		var arrays := instance.mesh.surface_get_arrays(surface)
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var arm_points := arm_points_of(arrays, skin)
		var indices := PackedInt32Array()
		for start in range(0, corners.size(), 3):
			if arm_points[corners[start]] and arm_points[corners[start + 1]] and arm_points[corners[start + 2]]:
				indices.append_array([corners[start], corners[start + 1], corners[start + 2]])
		if indices.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = indices
		kept.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		kept.surface_set_material(kept.get_surface_count() - 1, instance.get_active_material(surface))
	return kept


func arm_points_of(arrays: Array, skin: Skin) -> Array[bool]:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var per_point := bones.size() / count
	var result: Array[bool] = []
	for point in count:
		var strongest := 0
		for slot in per_point:
			if weights[point * per_point + slot] > weights[point * per_point + strongest]:
				strongest = slot
		result.append(is_arm(bone_of_bind(skin, bones[point * per_point + strongest])))
	return result


func bone_of_bind(skin: Skin, bind: int) -> int:
	var bind_name := skin.get_bind_name(bind)
	return skeleton.find_bone(bind_name) if not bind_name.is_empty() else skin.get_bind_bone(bind)


func eyes() -> Vector3:
	return (skeleton.get_bone_global_rest(skeleton.find_bone("head")) * CAMERA_IN_HEAD).origin


func eye_in_head() -> Vector3:
	return skeleton.get_bone_global_rest(skeleton.find_bone("head")).affine_inverse() * eyes()


## The gun's place in the model: its grip where the hold says, its barrel forward.
func gun_place(hold: Dictionary, lift := Vector3(), tilt_degrees := 0.0) -> Transform3D:
	var turned := Basis(Vector3.UP, PI).rotated(RIGHT, deg_to_rad(tilt_degrees))
	return Transform3D(turned, eyes() + hold["gun"] + lift)


## A hand's turn: its fingers along `fingers` and its knuckles from index to ring along `across`,
## measured against the mannequin's own hand.
func hand_turn(side: String, fingers: Vector3, across: Vector3) -> Basis:
	var hand := skeleton.get_bone_global_rest(skeleton.find_bone("hand_" + side))
	var middle := skeleton.get_bone_global_rest(skeleton.find_bone("middle_01_" + side)).origin
	var index := skeleton.get_bone_global_rest(skeleton.find_bone("index_01_" + side)).origin
	var ring := skeleton.get_bone_global_rest(skeleton.find_bone("ring_01_" + side)).origin
	var rest_frame := frame((middle - hand.origin), index - ring)
	return frame(fingers, across) * rest_frame.inverse() * hand.basis.orthonormalized()


func frame(along: Vector3, across: Vector3) -> Basis:
	var x := along.normalized()
	var z := x.cross(across).normalized()
	return Basis(x, z.cross(x), z)


func hands_on(gun: Transform3D, hold: Dictionary) -> Dictionary:
	var down := gun.basis * Vector3.DOWN
	var ahead := gun.basis * Vector3(0, 0, -1)
	var outward := gun.basis * Vector3(1, 0, 0)
	var left_turn := hand_turn("l", outward + ahead * 0.3 + down * 0.3, down) if hold["cupped"] else hand_turn("l", outward + ahead * 0.5, ahead)
	return {
		"ik_hand_r": Transform3D(hand_turn("r", ahead + down * 0.4, down), gun * hold["right"]),
		"ik_hand_l": Transform3D(left_turn, gun * hold["left"]),
	}


## One clip: at each listed time, the gun's lift and tilt, and the left wrist moved by `reach`.
func add_clip(clip_name: String, hold: Dictionary, keys: Array, loops := false) -> void:
	var clip := Animation.new()
	clip.length = keys[-1][0]
	clip.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	var tracks := {}
	for bone_name in KEYED_BONES:
		tracks[bone_name] = [add_track(clip, bone_name, Animation.TYPE_POSITION_3D), add_track(clip, bone_name, Animation.TYPE_ROTATION_3D)]
	for key: Array in keys:
		var gun := gun_place(hold, key[1], key[2])
		var placed := hands_on(gun, hold)
		placed["ik_hand_gun"] = gun * WEAPON_TURN.affine_inverse()
		placed["ik_hand_l"] = Transform3D(placed["ik_hand_l"].basis, placed["ik_hand_l"].origin + gun.basis * key[3])
		placed.merge(arm_reaching("r", placed["ik_hand_r"]))
		placed.merge(arm_reaching("l", placed["ik_hand_l"]))
		for bone_name: String in placed:
			insert_key(clip, tracks[bone_name], key[0], local_of(bone_name, placed))
	library.add_animation(clip_name, clip)


## The arm bent so its wrist is at the hand's place, the elbow out and down: the first-person
## code places the gun from where the clip puts the right hand.
func arm_reaching(side: String, hand: Transform3D) -> Dictionary:
	var upper_rest := rest_of("upperarm_" + side)
	var lower_rest := rest_of("lowerarm_" + side)
	var hand_rest := rest_of("hand_" + side)
	var shoulder := upper_rest.origin
	var elbow := elbow_at(shoulder, hand.origin, upper_rest.origin.distance_to(lower_rest.origin), lower_rest.origin.distance_to(hand_rest.origin), side)
	var upper_turn := Quaternion(lower_rest.origin - shoulder, elbow - shoulder)
	var upper := Transform3D(Basis(upper_turn) * upper_rest.basis, shoulder)
	var lower_basis := Basis(upper_turn) * lower_rest.basis
	var lower_turn := Quaternion(Basis(upper_turn) * (hand_rest.origin - lower_rest.origin), hand.origin - elbow)
	return {
		"upperarm_" + side: upper,
		"lowerarm_" + side: Transform3D(Basis(lower_turn) * lower_basis, elbow),
		"hand_" + side: hand,
	}


func elbow_at(shoulder: Vector3, wrist: Vector3, upper: float, lower: float, side: String) -> Vector3:
	var reach := clampf(shoulder.distance_to(wrist), absf(upper - lower) + 0.001, upper + lower - 0.001)
	var along := (wrist - shoulder).normalized()
	var outward := RIGHT if side == "r" else -RIGHT
	var pole := Vector3.DOWN + outward * 0.6
	var bend := (pole - along * pole.dot(along)).normalized()
	var to_elbow := (upper * upper - lower * lower + reach * reach) / (2.0 * reach)
	return shoulder + along * to_elbow + bend * sqrt(maxf(upper * upper - to_elbow * to_elbow, 0.0))


func rest_of(bone_name: String) -> Transform3D:
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone_name))


func add_track(clip: Animation, bone_name: String, type: Animation.TrackType) -> int:
	var track := clip.add_track(type)
	clip.track_set_path(track, "%s:%s" % [skeleton_path, bone_name])
	return track


func insert_key(clip: Animation, track: Array, time: float, local: Transform3D) -> void:
	clip.position_track_insert_key(track[0], time, local.origin)
	clip.rotation_track_insert_key(track[1], time, local.basis.get_rotation_quaternion())


func local_of(bone_name: String, placed: Dictionary) -> Transform3D:
	var parent := skeleton.get_bone_parent(skeleton.find_bone(bone_name))
	var parent_name := skeleton.get_bone_name(parent)
	var parent_place: Transform3D = placed.get(parent_name, skeleton.get_bone_global_rest(parent))
	return parent_place.affine_inverse() * placed[bone_name]


## Each moment, as keys of [seconds, the gun's lift, its tilt down in degrees, the left wrist's
## move in the gun].
func add_clips(hold_name: String, hold: Dictionary) -> void:
	if hold_name == "grenade":
		add_throw_clips(hold)
		return
	var still := Vector3()
	var low := Vector3(0, -0.35, -0.1)
	var pouch: Vector3 = Vector3(0.04, -0.14, 0.2) - hold["left"]
	var magwell: Vector3 = hold.get("magwell", hold["left"]) - hold["left"]
	var tilted := Vector3(0, -0.04, 0)
	add_clip(hold_name + "_idle", hold, [[0.0, still, 0.0, still], [1.0, still, 0.0, still]], true)
	add_clip(hold_name + "_fire", hold, [[0.0, still, 0.0, still], [0.04, Vector3(0, 0.01, -0.035), -3.0, still], [0.2, still, 0.0, still]])
	add_clip(hold_name + "_draw", hold, [[0.0, low, 60.0, still], [0.45, still, 0.0, still]])
	add_clip(hold_name + "_holster", hold, [[0.0, still, 0.0, still], [0.4, low, 60.0, still]])
	# The left hand takes the magazine at RELOAD_TAKE, carries it down to the pouch and back, and
	# puts it back in at RELOAD_PUT: Basic Weapons' holds carry it in the hand between the two
	# (magazineInHand in shared/weapons.luau, the same times as shares of RELOAD_SECONDS).
	add_clip(hold_name + "_reload", hold, [
		[0.0, still, 0.0, still],
		[0.3, tilted, 12.0, magwell],
		[RELOAD_TAKE, tilted, 12.0, magwell],
		[0.85, tilted, 12.0, pouch],
		[1.25, tilted, 12.0, pouch],
		[RELOAD_PUT, tilted, 12.0, magwell],
		[1.85, tilted, 12.0, still],
		[RELOAD_SECONDS, still, 0.0, still],
	])


## The grenade's moments: the grenade leaves as fire is pressed, so the throw is the arm snapping
## forward and over, ending low; the reload brings the next one up from below.
func add_throw_clips(hold: Dictionary) -> void:
	var still := Vector3()
	var low := Vector3(0, -0.4, 0.1)
	add_clip("grenade_idle", hold, [[0.0, still, 0.0, still], [1.0, still, 0.0, still]], true)
	add_clip("grenade_fire", hold, [[0.0, Vector3(0.02, 0.1, -0.08), -30.0, still], [0.1, Vector3(0, 0.12, 0.22), 30.0, still], [0.22, Vector3(-0.02, -0.12, 0.3), 70.0, still], [0.4, low, 80.0, still]])
	add_clip("grenade_draw", hold, [[0.0, low, 60.0, still], [0.4, still, 0.0, still]])
	add_clip("grenade_holster", hold, [[0.0, still, 0.0, still], [0.35, low, 60.0, still]])
	add_clip("grenade_reload", hold, [[0.0, low, 80.0, still], [0.25, low, 60.0, still], [0.6, still, 0.0, still]])


## The feel file the melee hold reads its swing from: the gun's move and turn, a sample every
## SWING_STEP.
func write_melee_feel() -> void:
	var positions := []
	var rotations := []
	for step in int(SWING_SECONDS / SWING_STEP) + 1:
		var pose := swing_at(step * SWING_STEP / SWING_SECONDS)
		positions.append([pose[0].x, pose[0].y, pose[0].z])
		var turn := Quaternion.from_euler(pose[1] * PI / 180.0)
		rotations.append([turn.x, turn.y, turn.z, turn.w])
	var feel := {"settings": {"isOneHanded": 1}, "melee_motion": {"seconds": SWING_STEP, "positions": positions, "rotations": rotations}}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MELEE_FEEL).get_base_dir())
	FileAccess.open(MELEE_FEEL, FileAccess.WRITE).store_string(JSON.stringify(feel, "	"))


func swing_at(share: float) -> Array:
	for index in range(1, SWING_KEYS.size()):
		var from: Array = SWING_KEYS[index - 1]
		var to: Array = SWING_KEYS[index]
		if share <= to[0]:
			var blend := smoothstep(from[0], to[0], share)
			return [(from[1] as Vector3).lerp(to[1], blend), (from[2] as Vector3).lerp(to[2], blend)]
	return [Vector3(), Vector3()]


func save(scene: Node3D) -> void:
	for node in scene.find_children("*", "", true, false):
		node.owner = scene
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	document.append_from_scene(scene, state)
	document.write_to_filesystem(state, ProjectSettings.globalize_path(OUTPUT))
	print("wrote %s" % OUTPUT)
