@tool
class_name DayNightEditorPreviewSession
extends RefCounted
## Non-destructive lighting preview session for the 3D Editor.
##
## Captures the authored DirectionalLight3D properties and original Environment resource reference
## before applying any preview lighting, isolates preview Environment edits into a deep duplicate,
## and restores every authored value bit-for-bit on reset, scene switch, save, or plugin exit.

var _active_rig: DayNightRig
var _sun: DirectionalLight3D
var _moon: DirectionalLight3D
var _world: WorldEnvironment
var _authored_sun: Dictionary = {}
var _authored_moon: Dictionary = {}
var _authored_environment: Environment
var _preview_environment: Environment
var _last_signature: Array = []
var _last_time_of_day: float = -1.0
var _last_sample: Dictionary = {}
var _last_error: String = ""


## Returns true if this session currently has preview overrides applied to a scene.
func is_active() -> bool:
	return _active_rig != null


## Returns the DayNightRig currently being previewed, or null.
func get_active_rig() -> DayNightRig:
	return _active_rig if is_instance_valid(_active_rig) else null


## Returns the most recent status/error message from apply_preview().
func get_last_error() -> String:
	return _last_error


## Returns the most recently sampled lighting Dictionary.
func get_last_sample() -> Dictionary:
	return _last_sample


## Returns true if the rig's profile or targets changed since the last applied preview.
func needs_refresh(rig: DayNightRig, time_of_day: float) -> bool:
	if rig == null or not is_instance_valid(rig):
		return _active_rig != null
	if rig != _active_rig:
		return true
	if rig.resolve_sun_light() != _sun or rig.resolve_moon_light() != _moon or rig.resolve_world_environment() != _world:
		return true
	if not is_equal_approx(time_of_day, _last_time_of_day):
		return true
	if rig.profile == null:
		return true
	return rig.profile.compute_signature() != _last_signature


## Captures authored lighting if needed and applies a non-destructive preview for time_of_day.
func apply_preview(rig: DayNightRig, time_of_day: float) -> bool:
	_last_error = ""
	if rig == null or not is_instance_valid(rig):
		restore()
		_last_error = "Add a DayNightRig node to this 3D scene to preview lighting."
		return false
	if rig.profile == null:
		restore()
		_last_error = "Assign a DayNightProfile resource on DayNightRig."
		return false
	if not rig.profile.enabled:
		restore()
		_last_error = "DayNightProfile.enabled is turned off."
		return false
	var validation_error := rig.profile.get_validation_error()
	if not validation_error.is_empty():
		restore()
		_last_error = validation_error
		return false

	var sun := rig.resolve_sun_light()
	var moon := rig.resolve_moon_light()
	var world := rig.resolve_world_environment()
	if sun == null:
		restore()
		_last_error = "DayNightRig needs a DirectionalLight3D (sun_light)."
		return false
	if world == null or world.environment == null:
		restore()
		_last_error = "DayNightRig needs a WorldEnvironment with an Environment resource."
		return false

	var targets_changed := rig != _active_rig or sun != _sun or moon != _moon or world != _world
	if targets_changed:
		restore()
		_capture_authored_state(rig, sun, moon, world)
	elif world.environment != _preview_environment and world.environment != null:
		# User reassigned the WorldEnvironment's Environment resource in the Inspector while previewing.
		_authored_environment = world.environment
		_preview_environment = DayNightRig.duplicate_environment_isolated(_authored_environment)
		world.environment = _preview_environment

	var sample_data := DayNightSampler.sample(rig.profile, time_of_day)
	if not sample_data.get("valid", false):
		_last_error = "Could not sample DayNightProfile."
		return false

	DayNightSampler.apply_sample(sample_data, _sun, _preview_environment, _moon)
	_last_signature = rig.profile.compute_signature()
	_last_time_of_day = wrapf(time_of_day, 0.0, 1.0)
	_last_sample = sample_data
	return true


## Restores all authored light properties and the exact original Environment resource reference.
func restore() -> void:
	if is_instance_valid(_sun) and not _authored_sun.is_empty():
		_restore_light(_sun, _authored_sun)
	if is_instance_valid(_moon) and not _authored_moon.is_empty():
		_restore_light(_moon, _authored_moon)
	if is_instance_valid(_world) and _authored_environment != null:
		_world.environment = _authored_environment
	_active_rig = null
	_sun = null
	_moon = null
	_world = null
	_authored_sun.clear()
	_authored_moon.clear()
	_authored_environment = null
	_preview_environment = null
	_last_signature.clear()
	_last_time_of_day = -1.0
	_last_sample.clear()


func _capture_authored_state(
	rig: DayNightRig,
	sun: DirectionalLight3D,
	moon: DirectionalLight3D,
	world: WorldEnvironment
) -> void:
	_active_rig = rig
	_sun = sun
	_moon = moon
	_world = world
	_authored_sun = _capture_light(sun)
	_authored_moon = _capture_light(moon) if moon != null else {}
	_authored_environment = world.environment
	_preview_environment = DayNightRig.duplicate_environment_isolated(_authored_environment)
	world.environment = _preview_environment


static func _capture_light(light: DirectionalLight3D) -> Dictionary:
	return {
		"rotation_degrees": light.rotation_degrees,
		"light_color": light.light_color,
		"light_energy": light.light_energy,
		"shadow_opacity": light.shadow_opacity,
		"shadow_enabled": light.shadow_enabled,
	}


static func _restore_light(light: DirectionalLight3D, snapshot: Dictionary) -> void:
	for property_name in snapshot:
		light.set(property_name, snapshot[property_name])
