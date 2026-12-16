@tool
class_name DayNightProfile
extends Resource
## Reusable 24-hour lighting profile containing time-of-day keyframes and sun/moon orbital arc settings.

## Master switch. When false, DayNightSampler and DayNightRig leave scene lighting unchanged.
@export var enabled: bool = true

@export_group("Time Of Day Presets")
## Ordered or unordered lighting keyframes across [0.0, 1.0). Requires at least 2 keyframes with unique time_of_day values.
@export var presets: Array[DayNightPreset] = []

@export_group("Sun & Moon Arc")
## Portion of the 24-hour cycle spent on the night arc, centered around midnight (0.0).
## Dawn transition occurs at night_fraction * 0.5; dusk transition occurs at 1.0 - night_fraction * 0.5.
@export_range(0.05, 0.95, 0.01) var night_fraction: float = 0.38
## Azimuth rotation offset (degrees) applied to the entire east-to-west sky arc.
@export_range(-180.0, 180.0, 0.5) var sun_azimuth_offset_degrees: float = -35.0
## Total horizontal azimuth sweep (degrees) from rise to set across one arc.
@export_range(0.0, 360.0, 1.0) var arc_azimuth_span_degrees: float = 150.0
## Minimum elevation angle (degrees) at the horizon turnaround to avoid extreme low-angle shadow artifacts.
@export_range(1.0, 85.0, 0.5) var arc_floor_elevation_degrees: float = 16.0
## Peak elevation angle (degrees) reached by the sun at noon.
@export_range(1.0, 89.0, 0.5) var day_peak_elevation_degrees: float = 64.0
## Peak elevation angle (degrees) reached by the moon at midnight.
@export_range(1.0, 89.0, 0.5) var night_peak_elevation_degrees: float = 52.0
## Fraction of each arc spent smoothly fading energy in from 0 at rise and back to 0 at set.
@export_range(0.01, 0.5, 0.01) var arc_fade: float = 0.05

@export_group("Moon Light")
## Direct light color used during the night arc.
@export var moon_color: Color = Color(0.56, 0.72, 1.0, 1.0)
## Directional shadow opacity used during the night arc.
@export_range(0.0, 1.0, 0.01) var moon_shadow_opacity: float = 0.70


## Returns presets sorted by ascending time_of_day, or an empty array if invalid.
func get_ordered_presets() -> Array[DayNightPreset]:
	if presets.size() < 2:
		return []
	var ordered: Array[DayNightPreset] = []
	for preset in presets:
		if preset == null:
			return []
		if preset.time_of_day < 0.0 or preset.time_of_day >= 1.0:
			return []
		ordered.append(preset)
	ordered.sort_custom(func(a: DayNightPreset, b: DayNightPreset) -> bool:
		return a.time_of_day < b.time_of_day)
	for index in range(ordered.size() - 1):
		if is_equal_approx(ordered[index].time_of_day, ordered[index + 1].time_of_day):
			return []
	return ordered


## Finds the first preset matching the given label (case-insensitive).
func find_preset(preset_label: String) -> DayNightPreset:
	var target := preset_label.strip_edges().to_lower()
	for preset in presets:
		if preset != null and preset.label.strip_edges().to_lower() == target:
			return preset
	return null


## Returns a human-readable validation error, or an empty string if the profile is valid.
func get_validation_error() -> String:
	if presets.size() < 2:
		return "Profile needs at least 2 presets in 'presets'."
	for index in range(presets.size()):
		var preset := presets[index]
		if preset == null:
			return "Preset at index %d is empty." % index
		if preset.time_of_day < 0.0 or preset.time_of_day >= 1.0:
			return "Preset '%s' time_of_day must be in [0.0, 1.0)." % preset.label
	var ordered := get_ordered_presets()
	if ordered.is_empty():
		return "All presets must have unique time_of_day values."
	return ""


## Builds a signature array used by the editor plugin to detect live Inspector edits.
func compute_signature() -> Array:
	var sig: Array = [
		enabled,
		night_fraction,
		sun_azimuth_offset_degrees,
		arc_azimuth_span_degrees,
		arc_floor_elevation_degrees,
		day_peak_elevation_degrees,
		night_peak_elevation_degrees,
		arc_fade,
		moon_color,
		moon_shadow_opacity,
		presets.size(),
	]
	for preset in presets:
		if preset == null:
			sig.append(null)
		else:
			sig.append_array([
				preset.label,
				preset.time_of_day,
				preset.light_color,
				preset.light_energy,
				preset.shadow_opacity,
				preset.moon_energy,
				preset.ambient_color,
				preset.ambient_energy,
				preset.sky_top_color,
				preset.sky_horizon_color,
				preset.ground_bottom_color,
				preset.fog_color,
				preset.fog_density,
				preset.glow_bloom,
				preset.night_factor,
			])
	return sig


## Creates a ready-to-use 6-keyframe profile covering Night, Dawn, Morning, Noon, Afternoon, and Dusk.
static func create_default() -> DayNightProfile:
	var profile := DayNightProfile.new()
	profile.enabled = true
	profile.night_fraction = 0.38
	profile.sun_azimuth_offset_degrees = -35.0
	profile.arc_azimuth_span_degrees = 150.0
	profile.arc_floor_elevation_degrees = 16.0
	profile.day_peak_elevation_degrees = 64.0
	profile.night_peak_elevation_degrees = 52.0
	profile.arc_fade = 0.05
	profile.moon_color = Color(0.56, 0.72, 1.0, 1.0)
	profile.moon_shadow_opacity = 0.70

	var list: Array[DayNightPreset] = [
		DayNightPreset.create(
			"Night", 0.0,
			Color(0.24, 0.34, 0.64, 1.0), 0.0, 0.72, 0.48,
			Color(0.22, 0.32, 0.56, 1.0), 0.26,
			Color(0.02, 0.04, 0.14, 1.0), Color(0.09, 0.14, 0.28, 1.0), Color(0.04, 0.06, 0.10, 1.0),
			Color(0.08, 0.13, 0.24, 1.0), 0.0038, 0.12, 1.0
		),
		DayNightPreset.create(
			"Dawn", 0.24,
			Color(1.0, 0.70, 0.46, 1.0), 0.88, 0.78, 0.06,
			Color(0.68, 0.62, 0.82, 1.0), 0.36,
			Color(0.20, 0.34, 0.66, 1.0), Color(0.98, 0.68, 0.50, 1.0), Color(0.20, 0.17, 0.19, 1.0),
			Color(0.90, 0.72, 0.62, 1.0), 0.0028, 0.06, 0.28
		),
		DayNightPreset.create(
			"Morning", 0.35,
			Color(1.0, 0.90, 0.74, 1.0), 0.96, 0.84, 0.0,
			Color(0.66, 0.78, 0.94, 1.0), 0.38,
			Color(0.22, 0.48, 0.86, 1.0), Color(0.80, 0.86, 0.90, 1.0), Color(0.20, 0.24, 0.20, 1.0),
			Color(0.80, 0.86, 0.92, 1.0), 0.0018, 0.035, 0.05
		),
		DayNightPreset.create(
			"Noon", 0.50,
			Color(1.0, 0.96, 0.89, 1.0), 1.02, 0.86, 0.0,
			Color(0.62, 0.78, 0.98, 1.0), 0.40,
			Color(0.14, 0.40, 0.84, 1.0), Color(0.64, 0.80, 0.96, 1.0), Color(0.18, 0.22, 0.20, 1.0),
			Color(0.68, 0.82, 0.95, 1.0), 0.0014, 0.025, 0.0
		),
		DayNightPreset.create(
			"Afternoon", 0.66,
			Color(1.0, 0.86, 0.64, 1.0), 0.98, 0.85, 0.0,
			Color(0.72, 0.74, 0.88, 1.0), 0.38,
			Color(0.20, 0.42, 0.80, 1.0), Color(0.90, 0.78, 0.64, 1.0), Color(0.22, 0.20, 0.18, 1.0),
			Color(0.86, 0.78, 0.70, 1.0), 0.0020, 0.04, 0.12
		),
		DayNightPreset.create(
			"Dusk", 0.77,
			Color(1.0, 0.52, 0.24, 1.0), 1.04, 0.84, 0.08,
			Color(0.66, 0.50, 0.68, 1.0), 0.36,
			Color(0.14, 0.18, 0.48, 1.0), Color(0.98, 0.50, 0.28, 1.0), Color(0.18, 0.12, 0.16, 1.0),
			Color(0.92, 0.56, 0.38, 1.0), 0.0028, 0.08, 0.52
		),
	]
	profile.presets = list
	return profile
