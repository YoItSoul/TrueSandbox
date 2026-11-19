import bmesh
import bpy

EDGE_FADE_START = 0.8


def make_mesh_object(scene, name, mesh):
    data = bpy.data.meshes.new(name)
    mesh.to_mesh(data)
    mesh.free()
    model = bpy.data.objects.new(name, data)
    scene.collection.objects.link(model)
    return model


def make_domain(scene, preset):
    world_size = preset["world_size"]
    top = (1.0 - preset["base_height"]) * world_size * 0.96
    mesh = bmesh.new()
    bmesh.ops.create_cube(mesh, size=2.0)
    domain = make_mesh_object(scene, "Domain", mesh)
    domain.location = (0.0, 0.0, top / 2.0)
    domain.scale = (world_size * 0.47, world_size * 0.47, top / 2.0)
    settings = domain.modifiers.new("Fluid", "FLUID")
    settings.fluid_type = "DOMAIN"
    return domain, settings.domain_settings


def configure_domain(domain_settings, preset, cache_folder, last_frame):
    domain_settings.domain_type = "GAS"
    domain_settings.resolution_max = preset["resolution"]
    domain_settings.use_adaptive_domain = True
    domain_settings.use_collision_border_bottom = True
    domain_settings.alpha = preset["density_lift"]
    domain_settings.beta = preset["heat_lift"]
    domain_settings.vorticity = preset["vorticity"]
    domain_settings.burning_rate = preset["burning_rate"]
    domain_settings.flame_smoke = preset["flame_smoke"]
    domain_settings.flame_vorticity = preset["vorticity"]
    domain_settings.time_scale = preset["time_scale"]
    domain_settings.use_dissolve_smoke = True
    domain_settings.use_dissolve_smoke_log = True
    domain_settings.dissolve_speed = last_frame
    domain_settings.use_noise = preset["noise_scale"] > 1
    domain_settings.noise_scale = max(1, preset["noise_scale"])
    domain_settings.noise_strength = 1.0
    domain_settings.cache_type = "ALL"
    domain_settings.cache_directory = str(cache_folder)
    domain_settings.cache_frame_start = 1
    domain_settings.cache_frame_end = last_frame


def make_emitter(scene, preset):
    mesh = bmesh.new()
    bmesh.ops.create_icosphere(mesh, subdivisions=4, radius=1.0)
    emitter = make_mesh_object(scene, "Emitter", mesh)
    texture = bpy.data.textures.new("EmitterNoise", "CLOUDS")
    texture.noise_scale = 0.6
    displace = emitter.modifiers.new("Displace", "DISPLACE")
    displace.texture = texture
    displace.strength = 0.5
    squash = preset["emitter_squash"]
    for frame, radius in ((1, preset["core_start"]), (preset["emit_frames"], preset["core_radius"])):
        emitter.scale = (radius, radius, radius * squash)
        emitter.keyframe_insert("scale", frame=frame)
    emitter.rotation_euler = (0.0, 0.0, preset["seed"] * 1.7)
    emitter.hide_render = True
    return emitter


def add_flow(model, preset, source, emit_frames):
    flow = model.modifiers.new("Fluid", "FLUID")
    flow.fluid_type = "FLOW"
    settings = flow.flow_settings
    settings.flow_type = "BOTH"
    settings.flow_behavior = "INFLOW"
    settings.flow_source = source
    settings.temperature = preset["temperature"]
    settings.use_initial_velocity = True
    settings.subframes = 3
    settings.use_inflow = True
    settings.keyframe_insert("use_inflow", frame=emit_frames)
    settings.use_inflow = False
    settings.keyframe_insert("use_inflow", frame=emit_frames + 1)
    return settings


def configure_flow(emitter, preset):
    settings = add_flow(emitter, preset, "MESH", preset["emit_frames"])
    settings.surface_distance = 1.5
    settings.volume_density = 1.0
    settings.density = preset["smoke_amount"]
    settings.fuel_amount = preset["fuel_amount"]
    settings.velocity_normal = preset["burst_speed"]
    settings.velocity_coord = (0.0, 0.0, preset["lift_speed"])
    settings.velocity_random = preset["speed_randomness"]
    texture = bpy.data.textures.new("FuelNoise", "CLOUDS")
    texture.noise_scale = 0.08
    texture.noise_depth = 3
    settings.use_texture = True
    settings.noise_texture = texture
    settings.texture_map_type = "AUTO"
    settings.texture_offset = preset["seed"] * 0.37


def make_debris(scene, preset):
    mesh = bmesh.new()
    bmesh.ops.create_icosphere(mesh, subdivisions=3, radius=preset["core_start"])
    bmesh.ops.delete(mesh, geom=[vertex for vertex in mesh.verts if vertex.co.z < -0.01], context="VERTS")
    debris = make_mesh_object(scene, "Debris", mesh)
    debris.hide_render = True
    debris.modifiers.new("Particles", "PARTICLE_SYSTEM")
    system = debris.particle_systems[0]
    system.seed = preset["seed"] * 7
    particles = system.settings
    particles.count = preset["debris_count"]
    particles.frame_start = 1
    particles.frame_end = 2
    particles.lifetime = preset["debris_lifetime"]
    particles.lifetime_random = 0.6
    particles.emit_from = "FACE"
    particles.normal_factor = preset["debris_speed"]
    particles.object_align_factor = (0.0, 0.0, preset["debris_speed"] * preset["debris_upward"])
    particles.factor_random = preset["debris_speed"] * 0.6
    particles.damping = preset["debris_damping"]
    particles.effector_weights.gravity = preset["debris_gravity"]
    particles.render_type = "NONE"
    system.point_cache.frame_end = 2 + preset["debris_lifetime"] * 2
    return debris, system


def make_turbulence(scene, preset):
    bpy.ops.object.effector_add(type="TURBULENCE", location=(0.0, 0.0, preset["world_size"] * 0.3))
    turbulence = bpy.context.object
    turbulence.field.strength = preset["turbulence"]
    turbulence.field.size = preset["world_size"] * 0.12
    turbulence.field.noise = 0.0
    turbulence.field.seed = preset["seed"]
    return turbulence


def configure_debris_flow(debris, system, preset):
    settings = add_flow(debris, preset, "PARTICLES", preset["debris_lifetime"])
    settings.particle_system = system
    settings.use_particle_size = False
    settings.particle_size = preset["debris_size"]
    settings.density = preset["debris_smoke"]
    settings.fuel_amount = preset["debris_fuel"]
    settings.velocity_factor = 0.6


def make_updraft(scene, preset, timing):
    bpy.ops.object.effector_add(type="WIND", location=(0.0, 0.0, 0.0))
    updraft = bpy.context.object
    field = updraft.field
    field.falloff_type = "TUBE"
    field.use_radial_max = True
    field.radial_max = preset["core_radius"] * 1.2
    field.radial_falloff = 1.0
    field.use_max_distance = True
    field.distance_max = preset["world_size"] * 0.6
    strength = preset["updraft"]
    for frame, value in ((1, strength), (timing["fire_end"], strength), (timing["last_frame"], strength * 0.3)):
        field.strength = value
        field.keyframe_insert("strength", frame=frame)
    return updraft


def key_value(socket, frames_and_values):
    for frame, value in frames_and_values:
        socket.default_value = value
        socket.keyframe_insert("default_value", frame=frame)


def math_node(tree, operation, first, second):
    node = tree.nodes.new("ShaderNodeMath")
    node.operation = operation
    for index, value in enumerate((first, second)):
        if isinstance(value, float):
            node.inputs[index].default_value = value
        else:
            tree.links.new(value, node.inputs[index])
    return node.outputs[0]


def edge_ramp(tree, value):
    node = tree.nodes.new("ShaderNodeMapRange")
    node.interpolation_type = "SMOOTHSTEP"
    tree.links.new(value, node.inputs["Value"])
    node.inputs["From Min"].default_value = EDGE_FADE_START
    node.inputs["From Max"].default_value = 1.0
    node.inputs["To Min"].default_value = 1.0
    node.inputs["To Max"].default_value = 0.0
    return node.outputs[0]


def edge_falloff(tree):
    coordinates = tree.nodes.new("ShaderNodeTexCoord")
    separate = tree.nodes.new("ShaderNodeSeparateXYZ")
    tree.links.new(coordinates.outputs["Object"], separate.inputs[0])
    sides = math_node(tree, "MULTIPLY", edge_ramp(tree, math_node(tree, "ABSOLUTE", separate.outputs["X"], 0.0)),
                      edge_ramp(tree, math_node(tree, "ABSOLUTE", separate.outputs["Y"], 0.0)))
    return math_node(tree, "MULTIPLY", sides, edge_ramp(tree, separate.outputs["Z"]))


def value_node(tree, value):
    node = tree.nodes.new("ShaderNodeValue")
    node.outputs[0].default_value = value
    return node.outputs[0]


def fire_emission(tree, shader, preset, fire_fade):
    flame = tree.nodes.new("ShaderNodeAttribute")
    flame.attribute_name = "flame"
    temperature = tree.nodes.new("ShaderNodeMapRange")
    tree.links.new(flame.outputs["Fac"], temperature.inputs["Value"])
    temperature.inputs["To Min"].default_value = preset["coolest_flame"]
    temperature.inputs["To Max"].default_value = preset["hottest_flame"]
    blackbody = tree.nodes.new("ShaderNodeBlackbody")
    tree.links.new(temperature.outputs[0], blackbody.inputs["Temperature"])
    tree.links.new(blackbody.outputs["Color"], shader.inputs["Emission Color"])
    brightness = math_node(tree, "POWER", flame.outputs["Fac"], preset["flame_sharpness"])
    strength = math_node(tree, "MULTIPLY", brightness, fire_fade)
    tree.links.new(math_node(tree, "MULTIPLY", strength, preset["fire_strength"]), shader.inputs["Emission Strength"])


def make_domain_material(domain, preset, timing):
    material = bpy.data.materials.new("Explosion")
    tree = material.node_tree
    tree.nodes.clear()
    shader = tree.nodes.new("ShaderNodeVolumePrincipled")
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs[0], output.inputs["Volume"])
    smoke_fade = value_node(tree, 1.0)
    fire_fade = value_node(tree, 1.0)
    key_value(smoke_fade, [(timing["fade_start"], 1.0), (timing["last_frame"], 0.0)])
    key_value(fire_fade, [(timing["fire_hold"], 1.0), (timing["fire_end"], 0.0)])
    absorption = value_node(tree, 1.0)
    density = math_node(tree, "MULTIPLY", edge_falloff(tree), math_node(tree, "MULTIPLY", smoke_fade, absorption))
    tree.links.new(math_node(tree, "MULTIPLY", density, preset["smoke_thickness"]), shader.inputs["Density"])
    shader.inputs["Anisotropy"].default_value = 0.0
    emission_switch = value_node(tree, 1.0)
    hide_direct = value_node(tree, 0.0)
    light_path = tree.nodes.new("ShaderNodeLightPath")
    seen = math_node(tree, "MULTIPLY", hide_direct, light_path.outputs["Is Camera Ray"])
    visible = math_node(tree, "MULTIPLY", emission_switch, math_node(tree, "SUBTRACT", 1.0, seen))
    fire_level = math_node(tree, "MULTIPLY", math_node(tree, "MULTIPLY", fire_fade, smoke_fade), visible)
    fire_emission(tree, shader, preset, fire_level)
    domain.data.materials.append(material)
    return {"shader": shader, "emission_switch": emission_switch, "hide_direct": hide_direct, "absorption": absorption}


LAYER_SUNS = {
    "fire": (),
    "positive": ("right", "top", "back"),
    "negative": ("left", "bottom", "front"),
    "glow": (),
}


def set_layer(material_parts, suns, preset, layer):
    gray = preset["map_albedo"]
    color = (0.0, 0.0, 0.0, 1.0) if layer == "fire" else (gray, gray, gray, 1.0)
    material_parts["shader"].inputs["Color"].default_value = color
    material_parts["emission_switch"].default_value = 1.0 if layer in ("fire", "glow") else 0.0
    material_parts["hide_direct"].default_value = 1.0 if layer == "glow" else 0.0
    material_parts["absorption"].default_value = preset["fire_absorption"] if layer == "fire" else 1.0
    for name, sun in suns.items():
        sun.hide_render = name not in LAYER_SUNS[layer]
