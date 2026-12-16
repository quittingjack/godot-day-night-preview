extends CanvasLayer
## Interactive runtime HUD for scrubbing the 24-hour cycle, jumping to presets, and inspecting lighting telemetry.

@export var rig: DayNightRig
@export var camera_pivot: Node3D

@onready var _clock_label: Label = %ClockLabel
@onready var _period_label: Label = %PeriodLabel
@onready var _telemetry_label: Label = %TelemetryLabel
@onready var _timeline: HSlider = %TimelineSlider
@onready var _presets_row: HBoxContainer = %PresetsRow
@onready var _auto_cycle_button: CheckButton = %AutoCycleButton
@onready var _speed_option: OptionButton = %SpeedOption
@onready var _orbit_button: CheckButton = %OrbitButton

const SPEED_PRESETS := [
	{"label": "1x (90s/day)", "seconds": 90.0},
	{"label": "3x (30s/day)", "seconds": 30.0},
	{"label": "6x (15s/day)", "seconds": 15.0},
	{"label": "12x (7.5s/day)", "seconds": 7.5},
]

var _suppress_slider := false
var _ordered_presets: Array[DayNightPreset] = []


func _ready() -> void:
	_setup_speed_options()
	_timeline.value_changed.connect(_on_slider_changed)
	_auto_cycle_button.toggled.connect(_on_auto_cycle_toggled)
	_speed_option.item_selected.connect(_on_speed_selected)
	_orbit_button.toggled.connect(_on_orbit_toggled)

	if rig != null:
		rig.time_changed.connect(_on_rig_time_changed)
		_build_preset_buttons()
		_auto_cycle_button.button_pressed = rig.auto_advance
		var current_sample := rig.get_current_sample()
		if current_sample.get("valid", false):
			_on_rig_time_changed(rig.get_time_of_day(), current_sample)
		else:
			rig.set_time_of_day(rig.initial_time_of_day)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_SPACE:
		_auto_cycle_button.button_pressed = not _auto_cycle_button.button_pressed
		get_viewport().set_input_as_handled()
		return
	var index := key.keycode - KEY_1
	if index >= 0 and index < _ordered_presets.size() and rig != null:
		rig.set_time_of_day(_ordered_presets[index].time_of_day)
		get_viewport().set_input_as_handled()


func _setup_speed_options() -> void:
	_speed_option.clear()
	for entry in SPEED_PRESETS:
		_speed_option.add_item(str(entry["label"]))
	_speed_option.select(1)
	if rig != null:
		rig.day_length_seconds = float(SPEED_PRESETS[1]["seconds"])


func _build_preset_buttons() -> void:
	for child in _presets_row.get_children():
		child.queue_free()
	_ordered_presets.clear()
	if rig == null or rig.profile == null:
		return
	var ordered := rig.profile.get_ordered_presets()
	if ordered.is_empty():
		return

	# Place Dawn first so keyboard keys 1..6 follow Dawn -> Morning -> Noon -> Afternoon -> Dusk -> Night.
	var split_index := 0
	for index in range(ordered.size()):
		if ordered[index].time_of_day >= 0.15:
			split_index = index
			break
	for index in range(split_index, ordered.size()):
		_ordered_presets.append(ordered[index])
	for index in range(0, split_index):
		_ordered_presets.append(ordered[index])

	for index in range(_ordered_presets.size()):
		var preset := _ordered_presets[index]
		var button := Button.new()
		button.text = "%d. %s" % [index + 1, preset.label]
		button.tooltip_text = "Jump to %s (%s)" % [
			preset.label,
			DayNightSampler.format_clock(preset.time_of_day),
		]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_preset_clicked.bind(preset.time_of_day))
		_presets_row.add_child(button)


func _on_preset_clicked(time_of_day: float) -> void:
	if rig != null:
		rig.set_time_of_day(time_of_day)


func _on_slider_changed(value: float) -> void:
	if _suppress_slider or rig == null:
		return
	rig.set_time_of_day(value)


func _on_auto_cycle_toggled(enabled: bool) -> void:
	if rig != null:
		rig.set_auto_advance(enabled)


func _on_speed_selected(index: int) -> void:
	if rig != null and index >= 0 and index < SPEED_PRESETS.size():
		rig.day_length_seconds = float(SPEED_PRESETS[index]["seconds"])


func _on_orbit_toggled(enabled: bool) -> void:
	if camera_pivot != null and "auto_orbit" in camera_pivot:
		camera_pivot.set("auto_orbit", enabled)


func _on_rig_time_changed(time_of_day: float, sample: Dictionary) -> void:
	_suppress_slider = true
	_timeline.value = time_of_day
	_suppress_slider = false

	_clock_label.text = "%s  (%.3f)" % [sample.get("clock_text", "12:00"), time_of_day]
	_period_label.text = "%s  |  %s" % [
		sample.get("period_label", "--"),
		sample.get("arc_name", "--"),
	]
	_telemetry_label.text = "Elevation: %.1f deg   |   Light Energy: %.2f   |   Ambient: %.2f   |   Night Factor: %.2f   |   [1-6] Presets   [Space] Auto-Cycle   [Drag] Orbit" % [
		float(sample.get("elevation_degrees", 0.0)),
		float(sample.get("light_energy", 0.0)),
		float(sample.get("ambient_energy", 0.0)),
		float(sample.get("night_factor", 0.0)),
	]
