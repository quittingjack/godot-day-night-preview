extends Node3D
## Gentle turntable camera controller for inspecting lighting from different angles in the demo.

@export var auto_orbit: bool = false
@export var orbit_speed_degrees: float = 8.0
@export var drag_sensitivity: float = 0.25

var _dragging: bool = false


func _process(delta: float) -> void:
	if auto_orbit and not _dragging:
		rotation_degrees.y = wrapf(rotation_degrees.y + orbit_speed_degrees * delta, -180.0, 180.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_btn := event as InputEventMouseButton
		if mouse_btn.button_index == MOUSE_BUTTON_LEFT or mouse_btn.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mouse_btn.pressed
	elif event is InputEventMouseMotion and _dragging:
		var motion := event as InputEventMouseMotion
		rotation_degrees.y = wrapf(rotation_degrees.y - motion.relative.x * drag_sensitivity, -180.0, 180.0)
