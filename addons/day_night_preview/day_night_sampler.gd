@tool
class_name DayNightSampler
extends RefCounted
## Stateless sampler that interpolates a DayNightProfile at any normalized time of day [0.0, 1.0)
## and applies the resulting lighting to DirectionalLight3D and Environment resources.


## Samples all interpolated lighting, sky, fog, and arc values for the given time_of_day.
## Returns a Dictionary with "valid": false if the profile is null, disabled, or invalid.
static func sample(profile: DayNightProfile, time_of_day: float) -> Dictionary:
	if profile == null or not profile.enabled:
		return {"valid": false}
	var presets := profile.get_ordered_presets()
	if presets.size() < 2:
		return {"valid": false}

	var wrapped := wrapf(time_of_day, 0.0, 1.0)
	var from_preset: DayNightPreset = presets[-1]
	var to_preset: DayNightPreset = presets[0]
	var from_phase := from_preset.time_of_day - 1.0
	var to_phase := to_preset.time_of_day
	var sample_phase := wrapped

	for index in range(presets.size() - 1):
		if wrapped >= presets[index].time_of_day and wrapped < presets[index + 1].time_of_day:
			from_preset = presets[index]
			to_preset = presets[index + 1]
			from_phase = from_preset.time_of_day
			to_phase = to_preset.time_of_day
			break

	if wrapped >= presets[-1].time_of_day:
		from_preset = presets[-1]
		to_preset = presets[0]
		from_phase = from_preset.time_of_day
		to_phase = to_preset.time_of_day + 1.0

	if to_phase > 1.0 and sample_phase < from_phase:
		sample_phase += 1.0

	var blend := clampf(inverse_lerp(from_phase, to_phase, sample_phase), 0.0, 1.0)

	# Day and night each sweep cleanly from east to west; energy fades to 0 at both horizon
	# seams so directional lights can reset azimuth without a visible jump.
	var dawn := profile.night_fraction * 0.5
	var dusk := 1.0 - dawn
	var is_day := wrapped >= dawn and wrapped < dusk
	var arc := inverse_lerp(dawn, dusk, wrapped) if is_day else inverse_lerp(
		dusk,
		dawn + 1.0,
		wrapped if wrapped >= dusk else wrapped + 1.0
	)
	arc = clampf(arc, 0.0, 1.0)

	var envelope := smoothstep(0.0, profile.arc_fade, arc) * smoothstep(0.0, profile.arc_fade, 1.0 - arc)
	var peak := profile.day_peak_elevation_degrees if is_day else profile.night_peak_elevation_degrees
	var elevation := lerpf(profile.arc_floor_elevation_degrees, peak, sin(PI * arc))
	var azimuth := 180.0 + profile.sun_azimuth_offset_degrees + (arc - 0.5) * profile.arc_azimuth_span_degrees
	var light_rotation := Vector3(-elevation, azimuth, 0.0)

	var day_color := from_preset.light_color.lerp(to_preset.light_color, blend)
	var day_energy := lerpf(from_preset.light_energy, to_preset.light_energy, blend) * envelope
	var day_shadow := lerpf(from_preset.shadow_opacity, to_preset.shadow_opacity, blend)
	var night_energy := lerpf(from_preset.moon_energy, to_preset.moon_energy, blend) * envelope

	var active_color := day_color if is_day else profile.moon_color
	var active_energy := day_energy if is_day else night_energy
	var active_shadow := day_shadow if is_day else profile.moon_shadow_opacity

	var period_label := ""
	if blend <= 0.005:
		period_label = from_preset.label
	elif blend >= 0.995:
		period_label = to_preset.label
	else:
		period_label = "%s -> %s" % [from_preset.label, to_preset.label]

	return {
		"valid": true,
		"time_of_day": wrapped,
		"clock_text": format_clock(wrapped),
		"is_day": is_day,
		"arc_name": "Day Arc" if is_day else "Night Arc",
		"arc_progress": arc,
		"envelope": envelope,
		"elevation_degrees": elevation,
		"azimuth_degrees": azimuth,
		"from_preset": from_preset.label,
		"to_preset": to_preset.label,
		"blend": blend,
		"period_label": period_label,
		"active_period_name": from_preset.label if blend < 0.5 else to_preset.label,
		"light_rotation_degrees": light_rotation,
		"light_color": active_color,
		"light_energy": active_energy,
		"shadow_opacity": active_shadow,
		"day_light_color": day_color,
		"day_light_energy": day_energy,
		"day_shadow_opacity": day_shadow,
		"moon_color": profile.moon_color,
		"moon_energy": night_energy,
		"moon_shadow_opacity": profile.moon_shadow_opacity,
		"ambient_color": from_preset.ambient_color.lerp(to_preset.ambient_color, blend),
		"ambient_energy": lerpf(from_preset.ambient_energy, to_preset.ambient_energy, blend),
		"sky_top_color": from_preset.sky_top_color.lerp(to_preset.sky_top_color, blend),
		"sky_horizon_color": from_preset.sky_horizon_color.lerp(to_preset.sky_horizon_color, blend),
		"ground_bottom_color": from_preset.ground_bottom_color.lerp(to_preset.ground_bottom_color, blend),
		"fog_color": from_preset.fog_color.lerp(to_preset.fog_color, blend),
		"fog_density": lerpf(from_preset.fog_density, to_preset.fog_density, blend),
		"glow_bloom": lerpf(from_preset.glow_bloom, to_preset.glow_bloom, blend),
		"night_factor": lerpf(from_preset.night_factor, to_preset.night_factor, blend),
	}


## Samples the profile and applies lighting directly to the given nodes/resources.
## If moon is null, sun handles both day and night arcs (single shadow caster).
## If moon is provided, sun handles the day arc and moon handles the night arc.
static func apply(
	profile: DayNightProfile,
	time_of_day: float,
	sun: DirectionalLight3D,
	environment: Environment,
	moon: DirectionalLight3D = null
) -> bool:
	if sun == null:
		return false
	var data := sample(profile, time_of_day)
	if not data.get("valid", false):
		return false
	apply_sample(data, sun, environment, moon)
	return true


## Applies a previously computed sample Dictionary to target lights and environment.
static func apply_sample(
	data: Dictionary,
	sun: DirectionalLight3D,
	environment: Environment,
	moon: DirectionalLight3D = null
) -> void:
	if sun == null or not data.get("valid", false):
		return
	var is_day: bool = data["is_day"]
	var light_rot: Vector3 = data["light_rotation_degrees"]

	if moon == null:
		sun.rotation_degrees = light_rot
		sun.light_color = data["light_color"]
		sun.light_energy = data["light_energy"]
		sun.shadow_opacity = data["shadow_opacity"]
	else:
		if is_day:
			sun.rotation_degrees = light_rot
			sun.light_color = data["day_light_color"]
			sun.light_energy = data["day_light_energy"]
			sun.shadow_opacity = data["day_shadow_opacity"]
			moon.light_energy = 0.0
		else:
			sun.light_energy = 0.0
			moon.rotation_degrees = light_rot
			moon.light_color = data["moon_color"]
			moon.light_energy = data["moon_energy"]
			moon.shadow_opacity = data["moon_shadow_opacity"]

	if environment != null:
		environment.ambient_light_color = data["ambient_color"]
		environment.ambient_light_energy = data["ambient_energy"]
		environment.fog_light_color = data["fog_color"]
		environment.fog_density = data["fog_density"]
		environment.glow_bloom = data["glow_bloom"]
		if environment.sky != null and environment.sky.sky_material is ProceduralSkyMaterial:
			var sky := environment.sky.sky_material as ProceduralSkyMaterial
			var horizon: Color = data["sky_horizon_color"]
			sky.sky_top_color = data["sky_top_color"]
			sky.sky_horizon_color = horizon
			sky.ground_horizon_color = horizon
			sky.ground_bottom_color = data["ground_bottom_color"]


## Formats a normalized time_of_day in [0.0, 1.0) into a 24-hour HH:MM string.
static func format_clock(time_of_day: float) -> String:
	var wrapped := wrapf(time_of_day, 0.0, 1.0)
	var total_minutes := int(round(wrapped * 1440.0)) % 1440
	@warning_ignore("integer_division")
	var hours := total_minutes / 60
	var minutes := total_minutes % 60
	return "%02d:%02d" % [hours, minutes]
