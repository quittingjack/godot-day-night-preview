@tool
class_name DayNightPreset
extends Resource
## A single lighting keyframe along the 24-hour cycle (0.0 = 00:00 Midnight, 0.5 = 12:00 Noon).

## Display name shown in the editor preset bar and runtime HUD (e.g., "Dawn", "Noon", "Dusk").
@export var label: String = "Preset"
## Normalized time of day in [0.0, 1.0): 0.0 = 00:00, 0.25 = 06:00, 0.5 = 12:00, 0.75 = 18:00.
@export_range(0.0, 0.999, 0.001) var time_of_day: float = 0.5

@export_group("Direct Light")
## Key light color used during the daytime arc.
@export var light_color: Color = Color(1.0, 0.96, 0.88, 1.0)
## Key light energy during the daytime arc (multiplied by the horizon fade envelope).
@export_range(0.0, 16.0, 0.01, "or_greater") var light_energy: float = 1.1
## Directional shadow opacity during the daytime arc.
@export_range(0.0, 1.0, 0.01) var shadow_opacity: float = 0.85
## Moonlight energy used during the nighttime arc (applied to SunLight in single-light mode or MoonLight in dual-light mode).
@export_range(0.0, 8.0, 0.01, "or_greater") var moon_energy: float = 0.0

@export_group("Sky & Ambient")
## Ambient light tint written to Environment.ambient_light_color.
@export var ambient_color: Color = Color(0.74, 0.84, 0.98, 1.0)
## Ambient light energy written to Environment.ambient_light_energy.
@export_range(0.0, 4.0, 0.01) var ambient_energy: float = 0.48
## Zenith sky color written to ProceduralSkyMaterial.sky_top_color.
@export var sky_top_color: Color = Color(0.28, 0.50, 0.86, 1.0)
## Horizon sky color written to ProceduralSkyMaterial.sky_horizon_color and ground_horizon_color.
@export var sky_horizon_color: Color = Color(0.78, 0.86, 0.94, 1.0)
## Lower hemisphere color written to ProceduralSkyMaterial.ground_bottom_color.
@export var ground_bottom_color: Color = Color(0.18, 0.22, 0.28, 1.0)

@export_group("Fog & Atmosphere")
## Atmospheric fog color written to Environment.fog_light_color.
@export var fog_color: Color = Color(0.76, 0.85, 0.94, 1.0)
## Atmospheric fog density written to Environment.fog_density.
@export_range(0.0, 1.0, 0.0005, "or_greater") var fog_density: float = 0.003
## Glow bloom strength written to Environment.glow_bloom.
@export_range(0.0, 1.0, 0.005) var glow_bloom: float = 0.04
## Normalized darkness weight (0.0 = bright day, 1.0 = deep night) exposed to gameplay listeners and shaders.
@export_range(0.0, 1.0, 0.01) var night_factor: float = 0.0


## Creates a fully configured preset in code without relying on a saved .tres file.
static func create(
	preset_label: String,
	phase: float,
	p_light_color: Color,
	p_light_energy: float,
	p_shadow_opacity: float,
	p_moon_energy: float,
	p_ambient_color: Color,
	p_ambient_energy: float,
	p_sky_top_color: Color,
	p_sky_horizon_color: Color,
	p_ground_bottom_color: Color,
	p_fog_color: Color,
	p_fog_density: float,
	p_glow_bloom: float,
	p_night_factor: float
) -> DayNightPreset:
	var preset := DayNightPreset.new()
	preset.label = preset_label
	preset.time_of_day = phase
	preset.light_color = p_light_color
	preset.light_energy = p_light_energy
	preset.shadow_opacity = p_shadow_opacity
	preset.moon_energy = p_moon_energy
	preset.ambient_color = p_ambient_color
	preset.ambient_energy = p_ambient_energy
	preset.sky_top_color = p_sky_top_color
	preset.sky_horizon_color = p_sky_horizon_color
	preset.ground_bottom_color = p_ground_bottom_color
	preset.fog_color = p_fog_color
	preset.fog_density = p_fog_density
	preset.glow_bloom = p_glow_bloom
	preset.night_factor = p_night_factor
	return preset
