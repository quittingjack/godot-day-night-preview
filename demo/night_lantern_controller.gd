extends Node
## Example runtime listener that fades warm streetlamps and glowing windows in as night falls.

@export var rig: DayNightRig
@export var lantern_lights: Array[OmniLight3D] = []
@export var emissive_meshes: Array[MeshInstance3D] = []
@export_range(0.0, 1.0, 0.01) var turn_on_threshold: float = 0.25
@export_range(0.0, 8.0, 0.1) var max_light_energy: float = 2.2
@export_range(0.0, 8.0, 0.1) var max_emission_energy: float = 2.8

var _emissive_materials: Array[StandardMaterial3D] = []


func _ready() -> void:
	for mesh_instance in emissive_meshes:
		if mesh_instance == null:
			continue
		var source_mat := mesh_instance.get_active_material(0) as StandardMaterial3D
		if source_mat == null:
			continue
		var mat_copy := source_mat.duplicate() as StandardMaterial3D
		mesh_instance.set_surface_override_material(0, mat_copy)
		_emissive_materials.append(mat_copy)

	if rig != null:
		rig.time_changed.connect(_on_time_changed)
		var initial_sample := rig.get_current_sample()
		if initial_sample.get("valid", false):
			_apply_night_factor(float(initial_sample.get("night_factor", 0.0)))
		else:
			_apply_night_factor(0.0)


func _on_time_changed(_time_of_day: float, sample: Dictionary) -> void:
	_apply_night_factor(float(sample.get("night_factor", 0.0)))


func _apply_night_factor(night_factor: float) -> void:
	var glow := smoothstep(turn_on_threshold, 0.85, clampf(night_factor, 0.0, 1.0))
	for light in lantern_lights:
		if is_instance_valid(light):
			light.light_energy = max_light_energy * glow
			light.visible = glow > 0.01
	for mat in _emissive_materials:
		mat.emission_enabled = glow > 0.01
		mat.emission_energy_multiplier = max_emission_energy * glow
