@tool
class_name DayNightRig
extends Node
## Reusable 3D lighting rig that drives a DirectionalLight3D and WorldEnvironment from a DayNightProfile.
##
## In the Godot Editor, this node does NOT overwrite scene lighting on its own; instead, the
## Day Night Editor Preview plugin discovers this node and previews lighting non-destructively.
## At runtime, this node duplicates the authored Environment to keep saved .tres assets untouched
## and updates lighting via set_time_of_day(), jump_to_preset(), or auto_advance.

## Emitted whenever the runtime time of day is applied to the scene.
signal time_changed(time_of_day: float, sample: Dictionary)
## Emitted when the nearest active preset name changes (e.g., "Noon" -> "Afternoon").
signal period_changed(period_name: String)

## Lighting profile resource defining keyframes and sun/moon orbital parameters.
@export var profile: DayNightProfile
## Primary DirectionalLight3D (handles both day & night arcs if moon_light is unassigned).
@export var sun_light: DirectionalLight3D
## Optional secondary DirectionalLight3D dedicated to the night arc. Leave empty for single-light shadows.
@export var moon_light: DirectionalLight3D
## WorldEnvironment whose ambient light, fog, glow, and ProceduralSkyMaterial are driven by the profile.
@export var world_environment: WorldEnvironment

@export_group("Runtime Cycle")
## Starting time of day when the scene runs (0.0 = 00:00, 0.5 = 12:00 Noon). Never modified by editor preview.
@export_range(0.0, 0.999, 0.001) var initial_time_of_day: float = 0.5
## Automatically advance time of day during gameplay.
@export var auto_advance: bool = false
## Real-time seconds required for a full 24-hour cycle when auto_advance is enabled.
@export_range(1.0, 86400.0, 1.0) var day_length_seconds: float = 90.0
## Temporarily disables shadow casting on lights whose energy reaches 0.0 to save a shadow pass.
@export var gate_zero_energy_shadows: bool = true

var _current_time_of_day: float = 0.5
var _runtime_environment: Environment
var _last_sample: Dictionary = {}
var _last_period_name: String = ""
var _suppressed_shadows: Dictionary = {}


func _ready() -> void:
	_current_time_of_day = wrapf(initial_time_of_day, 0.0, 1.0)
	if Engine.is_editor_hint():
		return
	_prepare_runtime_environment()
	set_time_of_day(_current_time_of_day)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not auto_advance or day_length_seconds <= 0.0:
		return
	var next_time := wrapf(_current_time_of_day + delta / day_length_seconds, 0.0, 1.0)
	set_time_of_day(next_time)


## Returns the currently applied runtime time of day in [0.0, 1.0).
func get_time_of_day() -> float:
	return _current_time_of_day


## Returns the most recent sampled lighting Dictionary.
func get_current_sample() -> Dictionary:
	return _last_sample


## Toggles automatic time progression at runtime.
func set_auto_advance(enabled: bool) -> void:
	auto_advance = enabled


## Immediately applies the given normalized time of day [0.0, 1.0) to the resolved lights and environment.
func set_time_of_day(time_of_day: float) -> bool:
	var sun := resolve_sun_light()
	var env := _get_active_environment()
	var moon := resolve_moon_light()
	var active_profile := profile
	if sun == null or active_profile == null:
		return false
	var wrapped := wrapf(time_of_day, 0.0, 1.0)
	var sample_data := DayNightSampler.sample(active_profile, wrapped)
	if not sample_data.get("valid", false):
		return false
	DayNightSampler.apply_sample(sample_data, sun, env, moon)
	_current_time_of_day = wrapped
	_last_sample = sample_data
	if not Engine.is_editor_hint() and gate_zero_energy_shadows:
		_update_shadow_gating(sun, moon)
	time_changed.emit(_current_time_of_day, _last_sample)
	var next_period: String = sample_data.get("active_period_name", "")
	if next_period != _last_period_name:
		_last_period_name = next_period
		period_changed.emit(next_period)
	return true


## Jumps directly to a named preset in the assigned profile (case-insensitive, e.g. "Dawn", "Noon", "Dusk").
func jump_to_preset(preset_label: String) -> bool:
	if profile == null:
		return false
	var preset := profile.find_preset(preset_label)
	if preset == null:
		return false
	return set_time_of_day(preset.time_of_day)


## Resolves the target sun DirectionalLight3D, falling back to a sibling or child named SunLight or first DirectionalLight3D.
func resolve_sun_light() -> DirectionalLight3D:
	if is_instance_valid(sun_light):
		return sun_light
	return _find_fallback_node("SunLight", func(n: Node) -> bool: return n is DirectionalLight3D) as DirectionalLight3D


## Resolves the optional moon DirectionalLight3D. Returns null if not explicitly assigned.
func resolve_moon_light() -> DirectionalLight3D:
	if is_instance_valid(moon_light):
		return moon_light
	return null


## Resolves the target WorldEnvironment, falling back to a sibling or child WorldEnvironment.
func resolve_world_environment() -> WorldEnvironment:
	if is_instance_valid(world_environment):
		return world_environment
	return _find_fallback_node("WorldEnvironment", func(n: Node) -> bool: return n is WorldEnvironment) as WorldEnvironment


## Creates an isolated deep copy of an Environment (including Sky and SkyMaterial) so shared .tres assets are never mutated.
static func duplicate_environment_isolated(source: Environment) -> Environment:
	if source == null:
		return null
	var env_copy := source.duplicate() as Environment
	if source.sky != null:
		var sky_copy := source.sky.duplicate() as Sky
		if source.sky.sky_material != null:
			sky_copy.sky_material = source.sky.sky_material.duplicate() as Material
		env_copy.sky = sky_copy
	return env_copy


func _prepare_runtime_environment() -> void:
	var world := resolve_world_environment()
	if world == null or world.environment == null:
		_runtime_environment = null
		return
	_runtime_environment = duplicate_environment_isolated(world.environment)
	world.environment = _runtime_environment


func _get_active_environment() -> Environment:
	if not Engine.is_editor_hint() and _runtime_environment != null:
		return _runtime_environment
	var world := resolve_world_environment()
	return world.environment if world != null else null


func _update_shadow_gating(sun: DirectionalLight3D, moon: DirectionalLight3D) -> void:
	var lights: Array[DirectionalLight3D] = [sun, moon]
	for light in lights:
		if light == null:
			continue
		var id: int = light.get_instance_id()
		if light.light_energy <= 0.0:
			if light.shadow_enabled:
				light.shadow_enabled = false
				_suppressed_shadows[id] = true
		elif _suppressed_shadows.has(id):
			light.shadow_enabled = true
			_suppressed_shadows.erase(id)


func _find_fallback_node(preferred_name: String, predicate: Callable) -> Node:
	var search_roots: Array[Node] = []
	if get_parent() != null:
		search_roots.append(get_parent())
	search_roots.append(self)
	for root in search_roots:
		var named := root.get_node_or_null(preferred_name)
		if named != null and predicate.call(named):
			return named
		for child in root.get_children():
			if predicate.call(child):
				return child
	return null


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if profile == null:
		warnings.append("Assign a DayNightProfile resource to 'profile'.")
	else:
		var err := profile.get_validation_error()
		if not err.is_empty():
			warnings.append(err)
	if resolve_sun_light() == null:
		warnings.append("Assign a DirectionalLight3D to 'sun_light' (or add one alongside this rig).")
	var world := resolve_world_environment()
	if world == null:
		warnings.append("Assign a WorldEnvironment to 'world_environment' (or add one alongside this rig).")
	elif world.environment == null:
		warnings.append("The target WorldEnvironment needs an Environment resource.")
	return warnings
