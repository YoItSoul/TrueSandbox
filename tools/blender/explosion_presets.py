PRESETS = {
    "frag": {
        "world_size": 7.0, "base_height": 0.15, "fps": 32, "frame_step": 1, "resolution": 160, "noise_scale": 2,
        "time_scale": 1.0, "core_start": 0.15, "core_radius": 1.3, "emitter_squash": 0.7, "emit_frames": 3,
        "smoke_amount": 3.0, "fuel_amount": 0.3, "temperature": 0.8, "burst_speed": 1.0, "lift_speed": 0.5,
        "speed_randomness": 0.3, "debris_count": 60, "debris_lifetime": 16, "debris_speed": 8.0,
        "debris_upward": 0.7, "debris_damping": 0.15, "debris_gravity": 1.0, "debris_size": 5.0,
        "debris_smoke": 3.0, "debris_fuel": 0.0, "density_lift": 0.0, "heat_lift": 0.3, "vorticity": 0.4,
        "updraft": 0.5, "turbulence": 1.0,
        "burning_rate": 0.95, "flame_smoke": 0.5, "smoke_thickness": 5.0, "smoke_color": (0.34, 0.29, 0.24),
        "fire_strength": 8.0, "flame_sharpness": 1.5, "coolest_flame": 1400.0, "hottest_flame": 3200.0,
        "fire_seconds": 0.12, "fade_from": 0.55, "map_albedo": 0.6, "fire_absorption": 1.0, "seed": 1,
    },
    "rocket": {
        "world_size": 12.0, "base_height": 0.15, "fps": 24, "frame_step": 1, "resolution": 160, "noise_scale": 2,
        "time_scale": 1.0, "core_start": 0.3, "core_radius": 3.0, "emitter_squash": 0.75, "emit_frames": 5,
        "smoke_amount": 1.5, "fuel_amount": 1.6, "temperature": 2.0, "burst_speed": 1.0, "lift_speed": 1.0,
        "speed_randomness": 0.5, "debris_count": 40, "debris_lifetime": 14, "debris_speed": 10.0,
        "debris_upward": 0.5, "debris_damping": 0.1, "debris_gravity": 1.0, "debris_size": 1.5,
        "debris_smoke": 1.0, "debris_fuel": 0.0, "density_lift": 0.2, "heat_lift": 1.0, "vorticity": 0.3,
        "updraft": 2.0, "turbulence": 1.5,
        "burning_rate": 0.6, "flame_smoke": 3.0, "smoke_thickness": 3.0, "smoke_color": (0.09, 0.085, 0.08),
        "fire_strength": 4.2, "flame_sharpness": 2.5, "coolest_flame": 900.0, "hottest_flame": 2800.0,
        "fire_seconds": 0.8, "fade_from": 0.6, "map_albedo": 0.35, "fire_absorption": 1.0, "seed": 1,
    },
    "bomb": {
        "world_size": 44.0, "base_height": 0.12, "fps": 24, "frame_step": 2, "resolution": 192, "noise_scale": 2,
        "time_scale": 1.0, "core_start": 1.5, "core_radius": 9.5, "emitter_squash": 0.8, "emit_frames": 10,
        "smoke_amount": 0.5, "fuel_amount": 2.5, "temperature": 4.0, "burst_speed": 2.0, "lift_speed": 3.0,
        "speed_randomness": 0.5, "debris_count": 60, "debris_lifetime": 24, "debris_speed": 35.0,
        "debris_upward": 0.25, "debris_damping": 0.08, "debris_gravity": 1.0, "debris_size": 1.5,
        "debris_smoke": 1.0, "debris_fuel": 0.0, "density_lift": 0.3, "heat_lift": 10.0, "vorticity": 0.35,
        "updraft": 6.0, "turbulence": 4.0,
        "burning_rate": 0.4, "flame_smoke": 2.5, "smoke_thickness": 1.5, "smoke_color": (0.1, 0.09, 0.08),
        "fire_strength": 0.5, "flame_sharpness": 2.5, "coolest_flame": 900.0, "hottest_flame": 2800.0,
        "fire_seconds": 2.5, "fade_from": 0.65, "map_albedo": 0.35, "fire_absorption": 1.0, "seed": 1,
    },
}

VARIATIONS = {
    "frag_b": ("frag", 2),
    "rocket_b": ("rocket", 3),
}
