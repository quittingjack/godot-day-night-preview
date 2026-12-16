@tool
extends EditorPlugin
## 3D Editor plugin that lets you scrub and preview any DayNightProfile across the full 24-hour
## cycle directly in the viewport without mutating saved scene values.

const PANEL_SCENE := preload("res://addons/day_night_preview/preview_panel.tscn")
const BOTTOM_PANEL_TITLE := "Day Night Preview"
const TOOL_MENU_TITLE := "Day Night Editor Preview"

var _panel: Control
var _toolbar_button: Button
var _presets_container: HBoxContainer
var _timeline: HSlider
var _clock_label: Label
var _phase_label: Label
var _details: Label
var _status: Label
var _live: CheckButton
var _reset_button: Button
var _inspect_button: Button
var _select_rig_button: Button

var _session := DayNightEditorPreviewSession.new()
var _current_rig: DayNightRig
var _poll_elapsed := 0.0
var _last_preset_key: Array = []
var _suppress_ui_callbacks := false


func _enter_tree() -> void:
	_panel = PANEL_SCENE.instantiate()
	_presets_container = _panel.get_node("HeaderRow/Presets") as HBoxContainer
	_timeline = _panel.get_node("TimelineRow/Timeline") as HSlider
	_clock_label = _panel.get_node("TimelineRow/ClockLabel") as Label
	_phase_label = _panel.get_node("TimelineRow/PhaseLabel") as Label
	_details = _panel.get_node("Details") as Label
	_status = _panel.get_node("Actions/Status") as Label
	_live = _panel.get_node("Actions/LivePreview") as CheckButton
	_reset_button = _panel.get_node("Actions/ResetAuthored") as Button
	_inspect_button = _panel.get_node("Actions/InspectProfile") as Button
	_select_rig_button = _panel.get_node("Actions/SelectRig") as Button

	_timeline.value_changed.connect(_on_timeline_changed)
	_live.toggled.connect(_on_live_toggled)
	_reset_button.pressed.connect(_on_reset_pressed)
	_inspect_button.pressed.connect(_on_inspect_profile_pressed)
	_select_rig_button.pressed.connect(_on_select_rig_pressed)

	add_control_to_bottom_panel(_panel, BOTTOM_PANEL_TITLE)
	add_tool_menu_item(TOOL_MENU_TITLE, _open_preview)

	_toolbar_button = Button.new()
	_toolbar_button.flat = true
	_toolbar_button.text = "Day/Night"
	_toolbar_button.tooltip_text = "Open Day Night Editor Preview panel"
	_toolbar_button.pressed.connect(_on_toolbar_button_pressed)
	add_control_to_container(EditorPlugin.CONTAINER_SPATIAL_EDITOR_MENU, _toolbar_button)

	scene_changed.connect(_on_scene_changed)
	set_process(DisplayServer.get_name() != "headless")

	_refresh_rig()
	_rebuild_preset_buttons()
	_update_readouts()


func _process(delta: float) -> void:
	_poll_elapsed += delta
	if _poll_elapsed < 0.12:
		return
	_poll_elapsed = 0.0
	_refresh_rig()
	_rebuild_preset_buttons_if_needed()
	if not _live.button_pressed:
		return
	if _current_rig == null:
		if _session.is_active():
			_session.restore()
		_status.text = "Add a DayNightRig node to this 3D scene to preview lighting."
		_update_readouts()
		return
	if _session.needs_refresh(_current_rig, _timeline.value):
		_apply_preview()


func _on_toolbar_button_pressed() -> void:
	make_bottom_panel_item_visible(_panel)
	_refresh_rig()
	_rebuild_preset_buttons_if_needed()
	_update_readouts()


func _open_preview() -> void:
	make_bottom_panel_item_visible(_panel)
	_refresh_rig()
	_rebuild_preset_buttons_if_needed()
	if not _live.button_pressed:
		_live.button_pressed = true
	else:
		_apply_preview()


func _on_timeline_changed(_value: float) -> void:
	if _suppress_ui_callbacks:
		return
	_refresh_rig()
	if _current_rig != null and not _live.button_pressed:
		_suppress_ui_callbacks = true
		_live.button_pressed = true
		_suppress_ui_callbacks = false
	if _live.button_pressed:
		_apply_preview()
	else:
		_update_readouts()


func _on_preset_pressed(time_of_day: float) -> void:
	_refresh_rig()
	_suppress_ui_callbacks = true
	_timeline.value = clampf(time_of_day, _timeline.min_value, _timeline.max_value)
	if _current_rig != null and not _live.button_pressed:
		_live.button_pressed = true
	_suppress_ui_callbacks = false
	if _live.button_pressed:
		_apply_preview()
	else:
		_update_readouts()


func _on_live_toggled(enabled: bool) -> void:
	if _suppress_ui_callbacks:
		return
	if enabled:
		_refresh_rig()
		_apply_preview()
	else:
		_session.restore()
		_status.text = "Preview off — authored scene lighting restored."
		_update_readouts()


func _on_reset_pressed() -> void:
	_suppress_ui_callbacks = true
	_live.button_pressed = false
	_suppress_ui_callbacks = false
	_session.restore()
	_status.text = "Restored authored scene lighting."
	_update_readouts()


func _on_inspect_profile_pressed() -> void:
	_refresh_rig()
	if _current_rig != null and _current_rig.profile != null:
		EditorInterface.edit_resource(_current_rig.profile)
	else:
		_status.text = "No DayNightProfile assigned on the active DayNightRig."


func _on_select_rig_pressed() -> void:
	_refresh_rig()
	if _current_rig != null:
		EditorInterface.edit_node(_current_rig)
	else:
		_status.text = "No DayNightRig node found in the current scene."


func _on_scene_changed(_scene_root: Node) -> void:
	_session.restore()
	_current_rig = null
	_last_preset_key.clear()
	_refresh_rig()
	_rebuild_preset_buttons()
	if _live.button_pressed:
		_apply_preview.call_deferred()
	else:
		_update_readouts()


func _apply_changes() -> void:
	# Always restore authored lighting right before the editor saves the scene to disk
	# so preview lighting overrides never dirty .tscn files.
	if not _session.is_active():
		return
	_session.restore()
	if _live.button_pressed:
		_reapply_after_save.call_deferred()


func _reapply_after_save() -> void:
	if not is_instance_valid(_live) or not _live.button_pressed:
		return
	_refresh_rig()
	_apply_preview()


func _apply_preview() -> void:
	if not _live.button_pressed:
		return
	_refresh_rig()
	if _session.apply_preview(_current_rig, _timeline.value):
		_status.text = "Preview active (saved scene lighting untouched)."
	else:
		_status.text = _session.get_last_error()
	_update_readouts()


func _refresh_rig() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		_current_rig = null
		_update_action_buttons()
		return
	var selected_rig := _find_selected_rig(root)
	var discovered := selected_rig if selected_rig != null else _find_first_rig(root)
	if discovered != _current_rig:
		_current_rig = discovered
		_last_preset_key.clear()
	_update_action_buttons()


func _update_action_buttons() -> void:
	var has_rig := _current_rig != null and is_instance_valid(_current_rig)
	var has_profile := has_rig and _current_rig.profile != null
	if is_instance_valid(_inspect_button):
		_inspect_button.disabled = not has_profile
	if is_instance_valid(_select_rig_button):
		_select_rig_button.disabled = not has_rig


func _rebuild_preset_buttons_if_needed() -> void:
	var key := _preset_button_key()
	if key != _last_preset_key:
		_rebuild_preset_buttons()


func _preset_button_key() -> Array:
	if _current_rig == null or not is_instance_valid(_current_rig) or _current_rig.profile == null:
		return []
	var ordered := _current_rig.profile.get_ordered_presets()
	var key: Array = []
	for preset in ordered:
		key.append("%s:%.4f" % [preset.label, preset.time_of_day])
	return key


func _rebuild_preset_buttons() -> void:
	if not is_instance_valid(_presets_container):
		return
	for child in _presets_container.get_children():
		child.queue_free()

	_last_preset_key = _preset_button_key()
	var presets: Array[DayNightPreset] = []
	if _current_rig != null and is_instance_valid(_current_rig) and _current_rig.profile != null:
		presets = _current_rig.profile.get_ordered_presets()

	if presets.is_empty():
		var fallback := [
			["Night", 0.0],
			["Dawn", 0.24],
			["Morning", 0.35],
			["Noon", 0.50],
			["Afternoon", 0.66],
			["Dusk", 0.77],
		]
		for entry in fallback:
			_add_preset_button(str(entry[0]), float(entry[1]))
		return

	# Show daytime-first order starting from Dawn if present, or chronological order.
	var ordered_for_ui := _order_presets_for_ui(presets)
	for preset in ordered_for_ui:
		_add_preset_button(preset.label, preset.time_of_day)


func _order_presets_for_ui(ordered: Array[DayNightPreset]) -> Array[DayNightPreset]:
	var split_index := 0
	for index in range(ordered.size()):
		if ordered[index].time_of_day >= 0.15:
			split_index = index
			break
	if split_index == 0:
		return ordered
	var result: Array[DayNightPreset] = []
	for index in range(split_index, ordered.size()):
		result.append(ordered[index])
	for index in range(0, split_index):
		result.append(ordered[index])
	return result


func _add_preset_button(label_text: String, phase: float) -> void:
	var button := Button.new()
	button.text = label_text
	button.tooltip_text = "Jump to %s (%s / %.3f)" % [
		label_text,
		DayNightSampler.format_clock(phase),
		phase,
	]
	button.pressed.connect(_on_preset_pressed.bind(phase))
	_presets_container.add_child(button)


func _update_readouts() -> void:
	if not is_instance_valid(_timeline):
		return
	var phase := _timeline.value
	var clock := DayNightSampler.format_clock(phase)
	_clock_label.text = clock
	_phase_label.text = "%.3f" % phase

	var sample_data: Dictionary = {}
	if _current_rig != null and is_instance_valid(_current_rig) and _current_rig.profile != null:
		sample_data = DayNightSampler.sample(_current_rig.profile, phase)

	if sample_data.get("valid", false):
		_details.text = "Period: %s  |  %s  |  Elevation: %.1f deg  |  Light: %.2f  |  Night Factor: %.2f" % [
			sample_data["period_label"],
			sample_data["arc_name"],
			sample_data["elevation_degrees"],
			sample_data["light_energy"],
			sample_data["night_factor"],
		]
	else:
		_details.text = "Period: --  |  Assign a DayNightRig with a valid DayNightProfile"

	if is_instance_valid(_toolbar_button):
		if _live.button_pressed and _session.is_active():
			_toolbar_button.text = "Day/Night: %s" % clock
		else:
			_toolbar_button.text = "Day/Night"


static func _find_selected_rig(scene_root: Node) -> DayNightRig:
	var selection := EditorInterface.get_selection()
	if selection == null:
		return null
	for node in selection.get_selected_nodes():
		if node is DayNightRig and (node == scene_root or scene_root.is_ancestor_of(node)):
			return node as DayNightRig
	return null


static func _find_first_rig(node: Node) -> DayNightRig:
	if node is DayNightRig:
		return node as DayNightRig
	for child in node.get_children():
		var found := _find_first_rig(child)
		if found != null:
			return found
	return null


func _exit_tree() -> void:
	_session.restore()
	if scene_changed.is_connected(_on_scene_changed):
		scene_changed.disconnect(_on_scene_changed)
	remove_tool_menu_item(TOOL_MENU_TITLE)
	if is_instance_valid(_toolbar_button):
		remove_control_from_container(EditorPlugin.CONTAINER_SPATIAL_EDITOR_MENU, _toolbar_button)
		_toolbar_button.queue_free()
	if is_instance_valid(_panel):
		remove_control_from_bottom_panel(_panel)
		_panel.queue_free()
