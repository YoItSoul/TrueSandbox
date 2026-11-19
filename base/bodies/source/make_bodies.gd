extends SceneTree

## Makes this mod's bodies (assets/models/robot.glb and open_mannequin.glb) from the files in this
## folder, on the game's standard body skeleton (decision 0008): bones named the way the game's
## body animations name them, each turned the way the standard body's bone is, and the model stood
## in the standard body's pose, so every body animation the game has plays on it unchanged
## (models.toml's animations_from). The standard body is read from the role-player body the
## licensed build makes; only its skeleton is read (bone names, turns, and joint places), never its
## mesh or clips.
##
## Any Godot 4.8 runs it, with or without the game's project:
##
##   Godot --headless --script <this file> -- [standard body .glb]
##
## Without a path, the standard body is read from the licensed build in the game's folder.

const STANDARD_BODY := "../../../../licensed/mods/kinemation_weapons/assets/models/role_player_body.glb"
const OUTPUT := "../assets/models/"
const SKELETON_NAME := "Skeleton3D"
const LOSSY_QUALITY := 0.9
const SIDES := {"l": 0, "r": 1}
const ROBOT := {
	"model": "robot",
	"file": "tps_robot/player.glb",
	"height": 1.9,
	"sides": [".L", ".R"],
	"bones": {
		"pelvis": "hips", "spine_01": "spine1", "spine_02": "spine2", "spine_03": "chest",
		"neck_01": "neck", "head": "head.001",
	},
	"sided_bones": {
		"clavicle_%s": "shoulder%s", "upperarm_%s": "upper_arm%s", "lowerarm_%s": "forearm%s",
		"hand_%s": "hand%s", "thigh_%s": "thigh%s", "calf_%s": "knee%s", "foot_%s": "foot%s",
		"ball_%s": "toe%s", "thumb_01_%s": "thumb.01%s", "thumb_02_%s": "thumb.02%s",
		"thumb_03_%s": "thumb.03%s", "index_metacarpal_%s": "palm.01%s", "index_01_%s": "f_index.01%s",
		"index_02_%s": "f_index.02%s", "index_03_%s": "f_index.03%s", "middle_metacarpal_%s": "palm.02%s",
		"middle_01_%s": "f_middle.01%s", "middle_02_%s": "f_middle.02%s", "middle_03_%s": "f_middle.03%s",
		"ring_metacarpal_%s": "palm.03%s", "ring_01_%s": "f_ring.01%s", "ring_02_%s": "f_ring.02%s",
		"ring_03_%s": "f_ring.03%s",
	},
	"textures": "tps_robot/textures/player_robot_%s.png",
}
const MANNEQUIN := {
	"model": "open_mannequin",
	"file": "open_mannequin/mannequiny-0.3.0.glb",
	"sides": [".l", ".r"],
	"bones": {"pelvis": "pelvis", "spine_01": "spine_01", "spine_02": "spine_02", "neck_01": "neck_01", "head": "head"},
	"sided_bones": {
		"clavicle_%s": "clavicle%s", "upperarm_%s": "upperarm%s", "lowerarm_%s": "lowerarm%s",
		"hand_%s": "hand%s", "thigh_%s": "thigh%s", "calf_%s": "calf%s", "foot_%s": "foot%s",
		"ball_%s": "ball%s", "thumb_01_%s": "thumb_01%s", "thumb_02_%s": "thumb_02%s",
		"thumb_03_%s": "thumb_03%s", "index_01_%s": "index_01%s", "index_02_%s": "index_02%s",
		"index_03_%s": "index_03%s", "middle_01_%s": "middle_01%s", "middle_02_%s": "middle_02%s",
		"middle_03_%s": "middle_03%s", "ring_01_%s": "ring_01%s", "ring_02_%s": "ring_02%s",
		"ring_03_%s": "ring_03%s",
	},
}
const POINTS_AT := {
	"pelvis": "spine_01", "spine_01": "spine_02", "spine_02": "spine_03", "spine_03": "neck_01",
	"neck_01": "head",
}
const SIDED_POINTS_AT := {
	"clavicle_%s": "upperarm_%s", "upperarm_%s": "lowerarm_%s", "lowerarm_%s": "hand_%s",
	"hand_%s": "middle_01_%s", "thigh_%s": "calf_%s", "calf_%s": "foot_%s", "foot_%s": "ball_%s",
	"thumb_01_%s": "thumb_02_%s", "thumb_02_%s": "thumb_03_%s", "index_metacarpal_%s": "index_01_%s",
	"index_01_%s": "index_02_%s", "index_02_%s": "index_03_%s", "middle_metacarpal_%s": "middle_01_%s",
	"middle_01_%s": "middle_02_%s", "middle_02_%s": "middle_03_%s", "ring_metacarpal_%s": "ring_01_%s",
	"ring_01_%s": "ring_02_%s", "ring_02_%s": "ring_03_%s",
}
const PALM_ACROSS := {"hand_%s": ["ring_01_%s", "index_01_%s"]}


class Standard:
	var names: Array[String] = []
	var parents := {}
	var globals := {}


class Source:
	var scene: Node3D
	var skeleton: Skeleton3D
	var meshes: Array[MeshInstance3D] = []
	var from_skeleton := Transform3D()
	var binds := {}
	var kept: Array[String] = []
	var kept_parent := {}
	var standard_of := {}


var here := ""


func _initialize() -> void:
	here = ProjectSettings.globalize_path(get_script().resource_path).get_base_dir() + "/"
	var arguments := OS.get_cmdline_user_args()
	var standard := read_standard(arguments[0] if arguments.size() > 0 else here + STANDARD_BODY)
	if standard == null:
		quit(1)
		return
	var failures := 0
	for body: Dictionary in [ROBOT, MANNEQUIN]:
		if not make_body(body, standard):
			failures += 1
	quit(1 if failures > 0 else 0)


func load_scene(path: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_file(path.simplify_path(), state)
	if error != OK:
		printerr("Could not read %s (error %d)." % [path, error])
		return null
	var scene := document.generate_scene(state) as Node3D
	make_meshes_plain(scene)
	return scene


## Godot run without a project reads meshes the way its editor imports them; this turns them into
## the meshes a game has, so the script works the same with or without one.
func make_meshes_plain(scene: Node) -> void:
	for imported in scene.find_children("*", "ImporterMeshInstance3D", true, false):
		var plain := MeshInstance3D.new()
		plain.name = imported.name
		plain.transform = imported.transform
		plain.mesh = imported.mesh.get_mesh()
		plain.skin = imported.skin
		plain.skeleton = imported.skeleton_path
		imported.replace_by(plain)
		imported.free()


func transform_in(node: Node, root: Node) -> Transform3D:
	var transform := Transform3D()
	var current := node
	while current != root and current != null:
		if current is Node3D:
			transform = (current as Node3D).transform * transform
		current = current.get_parent()
	return transform


func first_skeleton(scene: Node) -> Skeleton3D:
	var found := scene.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if found.size() > 0 else null


func read_standard(path: String) -> Standard:
	var scene := load_scene(path)
	if scene == null:
		printerr("Pass the standard body's .glb: the licensed build makes it in licensed/mods/kinemation_weapons/assets/models/.")
		return null
	var skeleton := first_skeleton(scene)
	var standard := Standard.new()
	var in_model := transform_in(skeleton, scene)
	for bone in parents_first(skeleton):
		var name := skeleton.get_bone_name(bone)
		var parent := skeleton.get_bone_parent(bone)
		standard.names.append(name)
		standard.parents[name] = skeleton.get_bone_name(parent) if parent >= 0 else ""
		standard.globals[name] = in_model * skeleton.get_bone_global_rest(bone)
	scene.free()
	return standard


func bone_map(body: Dictionary) -> Dictionary:
	var map: Dictionary = (body["bones"] as Dictionary).duplicate()
	var sources: Array = body["sides"]
	for pattern: String in body["sided_bones"]:
		for side: String in SIDES:
			map[pattern % side] = (body["sided_bones"][pattern] as String) % sources[SIDES[side]]
	return map


func sided(patterns: Dictionary) -> Dictionary:
	var all := {}
	for pattern: String in patterns:
		for side: String in SIDES:
			var value: Variant = patterns[pattern]
			all[pattern % side] = value % side if value is String else (value as Array).map(func(item: String) -> String: return item % side)
	return all


func read_source(body: Dictionary) -> Source:
	var scene := load_scene(here + body["file"])
	if scene == null:
		return null
	var source := Source.new()
	source.scene = scene
	source.skeleton = first_skeleton(scene)
	source.from_skeleton = transform_in(source.skeleton, scene)
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin != null:
			source.meshes.append(mesh)
	var map := bone_map(body)
	for standard_name: String in map:
		source.standard_of[map[standard_name]] = standard_name
	read_binds(source)
	keep_bones(source)
	return source


func bone_of(source: Source, skin: Skin, bind: int) -> int:
	var bone := skin.get_bind_bone(bind)
	return bone if bone >= 0 else source.skeleton.find_bone(skin.get_bind_name(bind))


func read_binds(source: Source) -> void:
	for mesh in source.meshes:
		for bind in mesh.skin.get_bind_count():
			var name := source.skeleton.get_bone_name(bone_of(source, mesh.skin, bind))
			source.binds[name] = source.from_skeleton * mesh.skin.get_bind_pose(bind).affine_inverse()


func weighted_bones(source: Source) -> Dictionary:
	var weighted := {}
	for mesh in source.meshes:
		for surface in mesh.mesh.get_surface_count():
			add_weighted(source, mesh, mesh.mesh.surface_get_arrays(surface), weighted)
	return weighted


func add_weighted(source: Source, mesh: MeshInstance3D, arrays: Array, weighted: Dictionary) -> void:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	for index in bones.size():
		if weights[index] > 0.0:
			weighted[source.skeleton.get_bone_name(bone_of(source, mesh.skin, bones[index]))] = true


func keep_bones(source: Source) -> void:
	var wanted := weighted_bones(source)
	for name: String in source.standard_of:
		wanted[name] = true
	for bone in parents_first(source.skeleton):
		var name := source.skeleton.get_bone_name(bone)
		if not wanted.has(name) or not source.binds.has(name):
			continue
		source.kept.append(name)
		source.kept_parent[name] = kept_ancestor(source, bone, wanted)


func kept_ancestor(source: Source, bone: int, wanted: Dictionary) -> String:
	var parent := source.skeleton.get_bone_parent(bone)
	while parent >= 0 and not wanted.has(source.skeleton.get_bone_name(parent)):
		parent = source.skeleton.get_bone_parent(parent)
	return source.skeleton.get_bone_name(parent) if parent >= 0 else ""


func parents_first(skeleton: Skeleton3D) -> Array[int]:
	var order: Array[int] = []
	for bone in skeleton.get_bone_count():
		if skeleton.get_bone_parent(bone) < 0:
			order.append(bone)
	var next := 0
	while next < order.size():
		order.append_array(skeleton.get_bone_children(order[next]))
		next += 1
	return order


func source_of(source: Source, standard_name: String, map: Dictionary) -> String:
	return map.get(standard_name, "") if source.binds.has(map.get(standard_name, "")) else ""


func pointed_at(source: Source, standard_name: String, map: Dictionary, points_at: Dictionary) -> String:
	var next: String = points_at.get(standard_name, "")
	while not next.is_empty() and source_of(source, next, map).is_empty():
		next = points_at.get(next, "")
	return next


## Stands the source model in the standard body's pose: each mapped bone, parents first, is turned
## the least it takes to point at its next bone the way the standard bone points at the same one.
## Hands are then rolled about their length so the palm faces the same way.
func stand_like(source: Source, standard: Standard, map: Dictionary) -> Dictionary:
	var points_at := POINTS_AT.merged(sided(SIDED_POINTS_AT))
	var across := sided(PALM_ACROSS)
	var posed := {}
	for name in source.kept:
		var parent: String = source.kept_parent[name]
		var bind: Transform3D = source.binds[name]
		var pose: Transform3D = bind if parent.is_empty() else (posed[parent] as Transform3D) * ((source.binds[parent] as Transform3D).affine_inverse() * bind)
		var standard_name: String = source.standard_of.get(name, "")
		var next := pointed_at(source, standard_name, map, points_at)
		if not next.is_empty():
			var along := pose.basis * (bind.affine_inverse() * (source.binds[map[next]] as Transform3D)).origin
			pose.basis = Basis(turn_onto(along, direction_between(standard, standard_name, next))) * pose.basis
		if across.has(standard_name) and not next.is_empty():
			pose.basis = Basis(roll_onto(source, standard, pose, map, across[standard_name], posed, standard_name, next)) * pose.basis
		posed[name] = pose
	return posed


func direction_between(standard: Standard, from: String, to: String) -> Vector3:
	return (standard.globals[to] as Transform3D).origin - (standard.globals[from] as Transform3D).origin


func turn_onto(from: Vector3, to: Vector3) -> Quaternion:
	if from.length() < 0.0001 or to.length() < 0.0001:
		return Quaternion()
	return Quaternion(from.normalized(), to.normalized())


func roll_onto(source: Source, standard: Standard, pose: Transform3D, map: Dictionary, pair: Array,
		posed: Dictionary, standard_name: String, next: String) -> Quaternion:
	var bind: Transform3D = source.binds[map[standard_name]]
	var axis := direction_between(standard, standard_name, next).normalized()
	var first: Vector3 = pose.basis * (bind.affine_inverse() * (source.binds[map[pair[0]]] as Transform3D)).origin
	var second: Vector3 = pose.basis * (bind.affine_inverse() * (source.binds[map[pair[1]]] as Transform3D)).origin
	var ours := (second - first).slide(axis)
	var theirs := direction_between(standard, pair[0], pair[1]).slide(axis)
	if ours.length() < 0.0001 or theirs.length() < 0.0001:
		return Quaternion()
	return Quaternion(axis, ours.normalized().signed_angle_to(theirs.normalized(), axis))


func skinning_of(source: Source, mesh: MeshInstance3D, posed: Dictionary) -> Array[Transform3D]:
	var moves: Array[Transform3D] = []
	for bind in mesh.skin.get_bind_count():
		var name := source.skeleton.get_bone_name(bone_of(source, mesh.skin, bind))
		moves.append((posed[name] as Transform3D) * (source.binds[name] as Transform3D).affine_inverse() if posed.has(name) else Transform3D())
	return moves


func skinned_point(moves: Array[Transform3D], bones: PackedInt32Array, weights: PackedFloat32Array,
		first: int, count: int, point: Vector3) -> Vector3:
	var moved := Vector3()
	for slot in count:
		moved += moves[bones[first + slot]] * point * weights[first + slot]
	return moved


func skinned_turn(moves: Array[Transform3D], bones: PackedInt32Array, weights: PackedFloat32Array,
		first: int, count: int, direction: Vector3) -> Vector3:
	var turned := Vector3()
	for slot in count:
		turned += moves[bones[first + slot]].basis * direction * weights[first + slot]
	return turned.normalized()


func weights_per_point(mesh: Mesh, surface: int) -> int:
	return 8 if (mesh.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) != 0 else 4


func height_range(source: Source, posed: Dictionary) -> Vector2:
	var lowest := INF
	var highest := -INF
	for mesh in source.meshes:
		var moves := skinning_of(source, mesh, posed)
		var in_model := transform_in(mesh, source.scene)
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var count := weights_per_point(mesh.mesh, surface)
			for index in points.size():
				var height := skinned_point(moves, arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS], index * count, count, in_model * points[index]).y
				lowest = minf(lowest, height)
				highest = maxf(highest, height)
	return Vector2(lowest, highest)


## Where the stood model goes: its feet on the ground and its hips over the standard body's. A
## body given a height is made that tall, and the game moves the standard animations' hips to its
## own hip height; any other is made as tall as puts its hips as high as the standard body's.
func fitting(body: Dictionary, source: Source, posed: Dictionary, standard: Standard, map: Dictionary) -> Transform3D:
	var hips: Vector3 = (posed[map["pelvis"]] as Transform3D).origin
	var standard_hips: Vector3 = (standard.globals["pelvis"] as Transform3D).origin
	var heights := height_range(source, posed)
	var size: float = body["height"] / (heights.y - heights.x) if body.has("height") else standard_hips.y / (hips.y - heights.x)
	var moved := Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3())
	moved.origin = Vector3(standard_hips.x, 0.0, standard_hips.z) - moved.basis * Vector3(hips.x, heights.x, hips.z)
	return moved


func new_name(source: Source, name: String, taken: Dictionary) -> String:
	if source.standard_of.has(name):
		return source.standard_of[name]
	var cleaned := name.to_lower().replace(".", "_").replace("-", "_").validate_node_name()
	return "extra_" + cleaned if taken.has(cleaned) else cleaned


## The new skeleton: every standard bone (those the model lacks sit where the standard body has
## them, with no part of the mesh on them), then the model's own bones the mesh hangs on that the
## standard body has no match for, each turned like the bone it hangs from.
func build_bones(source: Source, standard: Standard, posed: Dictionary, fit: Transform3D) -> Dictionary:
	var taken := {}
	for name in standard.names:
		taken[name] = true
	var globals := {}
	var parents := {}
	var placed_from := {}
	for name in source.kept:
		var standard_name: String = source.standard_of.get(name, "")
		if not standard_name.is_empty():
			placed_from[standard_name] = name
	for name in standard.names:
		var parent: String = standard.parents[name]
		var turn := (standard.globals[name] as Transform3D).basis.orthonormalized()
		var origin: Vector3
		if placed_from.has(name):
			origin = fit * (posed[placed_from[name]] as Transform3D).origin
		elif parent.is_empty():
			origin = (standard.globals[name] as Transform3D).origin
		else:
			origin = (globals[parent] as Transform3D).origin + direction_between(standard, parent, name)
		globals[name] = Transform3D(turn, origin)
		parents[name] = parent
	for name in source.kept:
		var parent_name := new_parent(source, name, taken, standard)
		var own := new_name(source, name, taken)
		parents[own] = parent_name
		if not source.standard_of.has(name):
			globals[own] = Transform3D((globals[parent_name] as Transform3D).basis, fit * (posed[name] as Transform3D).origin)
	return {"globals": globals, "parents": parents, "order": bone_order(standard, source, taken)}


func new_parent(source: Source, name: String, taken: Dictionary, standard: Standard) -> String:
	var parent: String = source.kept_parent[name]
	var standard_name: String = source.standard_of.get(name, "")
	if not standard_name.is_empty() and (parent.is_empty() or source.standard_of.has(parent)):
		return standard.parents[standard_name]
	if parent.is_empty():
		return standard.names[0]
	return new_name(source, parent, taken)


func bone_order(standard: Standard, source: Source, taken: Dictionary) -> Array[String]:
	var order: Array[String] = []
	order.append_array(standard.names)
	for name in source.kept:
		if not source.standard_of.has(name):
			order.append(new_name(source, name, taken))
	return order


func make_skeleton(bones: Dictionary) -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	skeleton.name = SKELETON_NAME
	var order: Array[String] = parent_sorted(bones["order"], bones["parents"])
	for name in order:
		skeleton.add_bone(name)
	for name in order:
		var bone := skeleton.find_bone(name)
		var parent: String = bones["parents"][name]
		var global: Transform3D = bones["globals"][name]
		if parent.is_empty():
			skeleton.set_bone_rest(bone, global)
			continue
		skeleton.set_bone_parent(bone, skeleton.find_bone(parent))
		skeleton.set_bone_rest(bone, (bones["globals"][parent] as Transform3D).affine_inverse() * global)
	skeleton.reset_bone_poses()
	return skeleton


func parent_sorted(names: Array[String], parents: Dictionary) -> Array[String]:
	var placed := {}
	var sorted: Array[String] = []
	while sorted.size() < names.size():
		for name in names:
			if not placed.has(name) and (parents[name] == "" or placed.has(parents[name])):
				placed[name] = true
				sorted.append(name)
	return sorted


func make_skin(skeleton: Skeleton3D) -> Skin:
	var skin := Skin.new()
	for bone in skeleton.get_bone_count():
		skin.add_named_bind(skeleton.get_bone_name(bone), skeleton.get_bone_global_rest(bone).affine_inverse())
	return skin


func baked_mesh(source: Source, mesh: MeshInstance3D, posed: Dictionary, fit: Transform3D,
		skeleton: Skeleton3D, taken: Dictionary, materials: Dictionary) -> ArrayMesh:
	var moves := skinning_of(source, mesh, posed)
	var in_model := transform_in(mesh, source.scene)
	var renumbered := PackedInt32Array()
	for bind in mesh.skin.get_bind_count():
		var name := source.skeleton.get_bone_name(bone_of(source, mesh.skin, bind))
		renumbered.append(maxi(skeleton.find_bone(new_name(source, name, taken)), 0))
	var baked := ArrayMesh.new()
	for surface in mesh.mesh.get_surface_count():
		var arrays := mesh.mesh.surface_get_arrays(surface)
		var count := weights_per_point(mesh.mesh, surface)
		bake_surface(arrays, moves, count, in_model, fit, renumbered)
		var flags: int = mesh.mesh.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		var material := mesh.mesh.surface_get_material(surface)
		var name := material.resource_name if material else ""
		baked.surface_set_material(surface, materials.get(name, material))
		baked.surface_set_name(surface, name)
	return baked


func bake_surface(arrays: Array, moves: Array[Transform3D], count: int, in_model: Transform3D,
		fit: Transform3D, renumbered: PackedInt32Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var model_turn := in_model.basis.orthonormalized()
	for index in points.size():
		points[index] = fit * skinned_point(moves, bones, weights, index * count, count, in_model * points[index])
		normals[index] = skinned_turn(moves, bones, weights, index * count, count, model_turn * normals[index])
		if not tangents.is_empty():
			var tangent := skinned_turn(moves, bones, weights, index * count, count, model_turn * Vector3(tangents[index * 4], tangents[index * 4 + 1], tangents[index * 4 + 2]))
			tangents[index * 4] = tangent.x
			tangents[index * 4 + 1] = tangent.y
			tangents[index * 4 + 2] = tangent.z
	for slot in bones.size():
		bones[slot] = renumbered[bones[slot]]
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents if not tangents.is_empty() else null
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_COLOR] = null
	for custom in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
		arrays[custom] = null


func robot_materials(body: Dictionary) -> Dictionary:
	var pattern: String = here + body["textures"]
	var paint := StandardMaterial3D.new()
	paint.resource_name = "robot_paint"
	paint.albedo_texture = picture(pattern % "albedo")
	paint.metallic = 1.0
	paint.metallic_texture = picture(pattern % "orm")
	paint.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	paint.roughness_texture = paint.metallic_texture
	paint.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	paint.ao_enabled = true
	paint.ao_texture = paint.metallic_texture
	paint.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	paint.normal_enabled = true
	paint.normal_texture = picture(pattern % "normal")
	paint.emission_enabled = true
	paint.emission = Color.WHITE
	paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	paint.emission_texture = picture(pattern % "emissive")
	var glow := StandardMaterial3D.new()
	glow.resource_name = "robot_glow"
	glow.albedo_color = Color(0.196, 0.388, 0.639)
	glow.roughness = 0.1
	glow.emission_enabled = true
	glow.emission = Color(0.196, 0.388, 0.639)
	glow.emission_energy_multiplier = 6.0
	return {"playerobot": paint, "robotemitter": glow}


func picture(path: String) -> ImageTexture:
	return ImageTexture.create_from_image(Image.load_from_file(path))


func plain_materials(source: Source) -> Dictionary:
	var materials := {}
	for mesh in source.meshes:
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if material != null:
				var plain := material.duplicate() as BaseMaterial3D
				plain.vertex_color_use_as_albedo = false
				materials[material.resource_name] = plain
	return materials


func make_body(body: Dictionary, standard: Standard) -> bool:
	var source := read_source(body)
	if source == null:
		return false
	var map := bone_map(body)
	var missing := map.values().filter(func(name: String) -> bool: return not source.binds.has(name))
	if not missing.is_empty():
		printerr("%s lacks the bones %s." % [body["file"], missing])
		return false
	var posed := stand_like(source, standard, map)
	var fit := fitting(body, source, posed, standard, map)
	var bones := build_bones(source, standard, posed, fit)
	var root := Node3D.new()
	root.name = body["model"]
	var skeleton := make_skeleton(bones)
	root.add_child(skeleton)
	skeleton.owner = root
	var skin := make_skin(skeleton)
	var taken := {}
	for name in standard.names:
		taken[name] = true
	var materials := robot_materials(body) if body.has("textures") else plain_materials(source)
	for mesh in source.meshes:
		var part := MeshInstance3D.new()
		part.name = mesh.name
		part.mesh = baked_mesh(source, mesh, posed, fit, skeleton, taken, materials)
		part.skin = skin
		skeleton.add_child(part)
		part.owner = root
		part.skeleton = NodePath("..")
	source.scene.free()
	var saved := save_glb(root, (here + OUTPUT + "%s.glb" % body["model"]).simplify_path())
	print("%s: %d bones, %d meshes, hips %.2f m high" % [body["model"], skeleton.get_bone_count(), root.get_child(0).get_child_count(), height_of(skeleton)])
	root.free()
	return saved


func height_of(skeleton: Skeleton3D) -> float:
	return skeleton.get_bone_global_rest(skeleton.find_bone("pelvis")).origin.y


func save_glb(root: Node, path: String) -> bool:
	var document := GLTFDocument.new()
	document.image_format = "Lossy WebP"
	document.lossy_quality = LOSSY_QUALITY
	var state := GLTFState.new()
	var error := document.append_from_scene(root, state)
	if error == OK:
		error = document.write_to_filesystem(state, path)
	if error != OK:
		printerr("Could not write %s (error %d)." % [path, error])
	return error == OK
