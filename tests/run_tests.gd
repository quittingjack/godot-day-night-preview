extends Node
## Automated test suite for Godot Day Night Editor Preview.
## Run headless:
##   godot --headless --path . res://tests/run_tests.tscn --quit-after 600

var _passed := 0
var _failed := 0


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== Day Night Editor Preview Test Suite ===")
	_test_default_and_saved_profiles()
	_test_preset_exact_hits()
	_test_interpolation_and_wraparound()
	_test_arc_geometry_and_horizon_seam()
	_test_single_vs_dual_light_modes()
	_test_validation_and_disabled_profile()
	_test_editor_preview_session_state_safety()
	await _test_demo_scene_runtime_integration()

	print("=== Summary: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		push_error("Day Night Editor Preview test suite failed (%d failures)." % _failed)
		get_tree().quit(1)
	else:
		print("ALL TESTS PASSED")
		get_tree().quit(0)


func _check(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", message)


func _check_approx(actual: float, expected: float, message: String, eps: float = 0.001) -> void:
	_check(absf(actual - expected) <= eps, "%s (expected %.4f, got %.4f)" % [message, expected, actual])


func _check_color_approx(actual: Color, expected: Color, message: String, eps: float = 0.01) -> void:
	var ok := absf(actual.r - expected.r) <= eps \
		and absf(actual.g - expected.g) <= eps \
		and absf(actual.b - expected.b) <= eps
	_check(ok, "%s (expected %s, got %s)" % [message, str(expected), str(actual)])


func _test_default_and_saved_profiles() -> void:
	var code_profile := DayNightProfile.create_default()
	_check(code_profile.get_validation_error().is_empty(), "create_default() profile should be valid")
	var ordered := code_profile.get_ordered_presets()
	_check(ordered.size() == 6, "create_default() should define 6 presets")
	for name in ["Night", "Dawn", "Morning", "Noon", "Afternoon", "Dusk"]:
		_check(code_profile.find_preset(name) != null, "create_default() should include preset '%s'" % name)

	var saved_profile := load("res://demo/default_day_night_profile.tres") as DayNightProfile
	_check(saved_profile != null, "demo/default_day_night_profile.tres should load as DayNightProfile")
	if saved_profile != null:
		_check(saved_profile.get_validation_error().is_empty(), "Saved demo profile should be valid")
		_check(saved_profile.get_ordered_presets().size() == 6, "Saved demo profile should have 6 ordered presets")
		_check(saved_profile.find_preset("noon") != null, "find_preset() should be case-insensitive")


func _test_preset_exact_hits() -> void:
	var profile := DayNightProfile.create_default()
	for preset in profile.get_ordered_presets():
		var s := DayNightSampler.sample(profile, preset.time_of_day)
		_check(s.get("valid", false), "Sample at preset '%s' should be valid" % preset.label)
		_check(s["period_label"] == preset.label, "Exact hit period_label should match '%s'" % preset.label)
		_check_color_approx(s["ambient_color"], preset.ambient_color, "%s ambient_color exact match" % preset.label)
		_check_approx(s["ambient_energy"], preset.ambient_energy, "%s ambient_energy exact match" % preset.label)
		_check_color_approx(s["sky_top_color"], preset.sky_top_color, "%s sky_top_color exact match" % preset.label)
		_check_color_approx(s["sky_horizon_color"], preset.sky_horizon_color, "%s sky_horizon_color exact match" % preset.label)
		_check_color_approx(s["fog_color"], preset.fog_color, "%s fog_color exact match" % preset.label)
		_check_approx(s["fog_density"], preset.fog_density, "%s fog_density exact match" % preset.label, 0.0002)
		_check_approx(s["night_factor"], preset.night_factor, "%s night_factor exact match" % preset.label)


func _test_interpolation_and_wraparound() -> void:
	var profile := DayNightProfile.create_default()
	var morning := profile.find_preset("Morning")
	var noon := profile.find_preset("Noon")
	var mid_phase := (morning.time_of_day + noon.time_of_day) * 0.5
	var mid := DayNightSampler.sample(profile, mid_phase)
	_check(mid["valid"], "Midpoint sample between Morning and Noon should be valid")
	_check_approx(mid["blend"], 0.5, "Midpoint blend should be 0.5")
	_check_color_approx(
		mid["sky_top_color"],
		morning.sky_top_color.lerp(noon.sky_top_color, 0.5),
		"Midpoint sky_top_color should equal linear midpoint"
	)
	_check(mid["period_label"] == "Morning -> Noon", "Midpoint period_label should describe transition")

	# Wrap-around equivalence: -0.25 == 0.75 and 1.5 == 0.5.
	var neg := DayNightSampler.sample(profile, -0.25)
	var pos := DayNightSampler.sample(profile, 0.75)
	_check_color_approx(neg["fog_color"], pos["fog_color"], "Negative phase -0.25 should wrap to 0.75")
	var over := DayNightSampler.sample(profile, 1.5)
	var noon_s := DayNightSampler.sample(profile, 0.5)
	_check_approx(over["light_energy"], noon_s["light_energy"], "Overflow phase 1.5 should wrap to 0.5")

	# Profile without any preset at 0.0 should still interpolate smoothly across midnight.
	var offset_profile := DayNightProfile.new()
	offset_profile.presets = [
		DayNightPreset.create(
			"Sunrise", 0.25,
			Color.WHITE, 1.0, 0.8, 0.0,
			Color.WHITE, 0.5,
			Color(0.4, 0.6, 0.9), Color(0.9, 0.8, 0.7), Color.BLACK,
			Color.WHITE, 0.002, 0.02, 0.0
		),
		DayNightPreset.create(
			"LateNight", 0.75,
			Color.BLUE, 0.0, 0.7, 0.5,
			Color(0.2, 0.2, 0.4), 0.2,
			Color(0.0, 0.0, 0.1), Color(0.1, 0.1, 0.2), Color.BLACK,
			Color.BLACK, 0.008, 0.1, 1.0
		),
	]
	var midnight := DayNightSampler.sample(offset_profile, 0.0)
	_check(midnight["valid"], "Wrap-around sample without 0.0 preset should be valid")
	_check_approx(midnight["blend"], 0.5, "0.0 should be halfway between 0.75 and 0.25")
	_check_approx(midnight["night_factor"], 0.5, "Midnight night_factor should interpolate to 0.5 across wrap")

	# Clock formatting sanity checks.
	_check(DayNightSampler.format_clock(0.0) == "00:00", "0.0 should format as 00:00")
	_check(DayNightSampler.format_clock(0.25) == "06:00", "0.25 should format as 06:00")
	_check(DayNightSampler.format_clock(0.5) == "12:00", "0.5 should format as 12:00")
	_check(DayNightSampler.format_clock(0.75) == "18:00", "0.75 should format as 18:00")


func _test_arc_geometry_and_horizon_seam() -> void:
	var profile := DayNightProfile.create_default()
	var dawn_seam := profile.night_fraction * 0.5
	var dusk_seam := 1.0 - dawn_seam

	var at_dawn := DayNightSampler.sample(profile, dawn_seam)
	_check_approx(at_dawn["envelope"], 0.0, "Dawn horizon seam envelope must be 0.0")
	_check_approx(at_dawn["light_energy"], 0.0, "Dawn horizon seam light_energy must be 0.0")

	var at_dusk := DayNightSampler.sample(profile, dusk_seam)
	_check_approx(at_dusk["envelope"], 0.0, "Dusk horizon seam envelope must be 0.0")
	_check_approx(at_dusk["light_energy"], 0.0, "Dusk horizon seam light_energy must be 0.0")

	var at_noon := DayNightSampler.sample(profile, 0.5)
	_check(at_noon["is_day"], "Noon must be on the day arc")
	_check_approx(at_noon["envelope"], 1.0, "Noon envelope must be 1.0")
	_check_approx(at_noon["elevation_degrees"], profile.day_peak_elevation_degrees, "Noon must hit day peak elevation")

	var at_midnight := DayNightSampler.sample(profile, 0.0)
	_check(not at_midnight["is_day"], "Midnight must be on the night arc")
	_check_approx(at_midnight["envelope"], 1.0, "Midnight envelope must be 1.0")
	_check_approx(at_midnight["elevation_degrees"], profile.night_peak_elevation_degrees, "Midnight must hit night peak elevation")
	_check_color_approx(at_midnight["light_color"], profile.moon_color, "Midnight active light color must be moon_color")


func _test_single_vs_dual_light_modes() -> void:
	var profile := DayNightProfile.create_default()
	var sun := DirectionalLight3D.new()
	var moon := DirectionalLight3D.new()
	var env := _make_test_environment()

	# Single-light mode (moon = null): sun carries moonlight at midnight.
	_check(DayNightSampler.apply(profile, 0.0, sun, env, null), "Single-light night apply should succeed")
	_check(sun.light_energy > 0.3, "Single-light sun should carry moonlight energy at midnight")
	_check_color_approx(sun.light_color, profile.moon_color, "Single-light sun should take moon_color at midnight")

	# Dual-light mode (moon provided): sun goes to 0 at midnight while moon illuminates.
	_check(DayNightSampler.apply(profile, 0.0, sun, env, moon), "Dual-light night apply should succeed")
	_check_approx(sun.light_energy, 0.0, "Dual-light sun should turn off at midnight")
	_check(moon.light_energy > 0.3, "Dual-light moon should illuminate at midnight")

	# Dual-light mode at Noon: sun illuminates while moon goes to 0.
	_check(DayNightSampler.apply(profile, 0.5, sun, env, moon), "Dual-light noon apply should succeed")
	_check(sun.light_energy > 1.0, "Dual-light sun should illuminate at noon")
	_check_approx(moon.light_energy, 0.0, "Dual-light moon should turn off at noon")

	sun.free()
	moon.free()


func _test_validation_and_disabled_profile() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_energy = 2.5
	var env := _make_test_environment()

	# Disabled profile must leave target untouched.
	var disabled := DayNightProfile.create_default()
	disabled.enabled = false
	_check(not DayNightSampler.apply(disabled, 0.0, sun, env), "Disabled profile should return false")
	_check_approx(sun.light_energy, 2.5, "Disabled profile must not mutate sun light_energy")

	# Duplicate preset timestamps must fail validation cleanly.
	var dup := DayNightProfile.create_default()
	dup.presets[1].time_of_day = dup.presets[0].time_of_day
	_check(not dup.get_validation_error().is_empty(), "Duplicate preset time_of_day must report validation error")
	_check(not DayNightSampler.apply(dup, 0.5, sun, env), "Invalid duplicate profile must return false")

	# Fewer than 2 presets must fail validation cleanly.
	var tiny := DayNightProfile.new()
	tiny.presets = [DayNightPreset.new()]
	_check(not tiny.get_validation_error().is_empty(), "Single-preset profile must report validation error")

	sun.free()


func _test_editor_preview_session_state_safety() -> void:
	var root := Node3D.new()
	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-42.0, 123.0, 5.0)
	sun.light_color = Color(0.91, 0.87, 0.79, 1.0)
	sun.light_energy = 1.75
	sun.shadow_opacity = 0.63
	sun.shadow_enabled = true

	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-28.0, -45.0, 0.0)
	moon.light_color = Color(0.4, 0.5, 0.9, 1.0)
	moon.light_energy = 0.15
	moon.shadow_opacity = 0.44
	moon.shadow_enabled = false

	var authored_env := _make_test_environment()
	var authored_sky_mat := authored_env.sky.sky_material as ProceduralSkyMaterial
	var orig_ambient := authored_env.ambient_light_color
	var orig_fog := authored_env.fog_light_color
	var orig_sky_top := authored_sky_mat.sky_top_color

	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = authored_env

	var rig := DayNightRig.new()
	rig.name = "DayNightRig"
	rig.profile = DayNightProfile.create_default()
	rig.sun_light = sun
	rig.moon_light = moon
	rig.world_environment = world

	root.add_child(sun)
	root.add_child(moon)
	root.add_child(world)
	root.add_child(rig)

	var session := DayNightEditorPreviewSession.new()
	_check(not session.is_active(), "Session should start inactive")

	# Apply Dusk and Night previews.
	_check(session.apply_preview(rig, 0.77), "Session should apply Dusk preview")
	_check(session.is_active(), "Session should be active after apply_preview()")
	_check(world.environment != authored_env, "Preview must swap in an isolated duplicate Environment")
	_check(world.environment.sky.sky_material != authored_sky_mat, "Preview must isolate nested ProceduralSkyMaterial")
	_check_color_approx(authored_env.ambient_light_color, orig_ambient, "Authored Environment ambient_light_color must stay untouched")
	_check_color_approx(authored_env.fog_light_color, orig_fog, "Authored Environment fog_light_color must stay untouched")
	_check_color_approx(authored_sky_mat.sky_top_color, orig_sky_top, "Authored ProceduralSkyMaterial sky_top_color must stay untouched")

	# Detect live profile edits via needs_refresh().
	_check(not session.needs_refresh(rig, 0.77), "needs_refresh() should be false when nothing changed")
	rig.profile.moon_color = Color(0.65, 0.80, 1.0, 1.0)
	_check(session.needs_refresh(rig, 0.77), "needs_refresh() should detect live profile edits")
	_check(session.apply_preview(rig, 0.0), "Session should apply Night preview")

	# Restore (simulating Reset Authored / Ctrl+S _apply_changes() / scene switch / plugin exit).
	session.restore()
	_check(not session.is_active(), "Session should be inactive after restore()")
	_check(world.environment == authored_env, "restore() must re-attach exact original Environment reference")
	_check(sun.rotation_degrees.is_equal_approx(Vector3(-42.0, 123.0, 5.0)), "restore() must restore exact sun rotation_degrees")
	_check_color_approx(sun.light_color, Color(0.91, 0.87, 0.79, 1.0), "restore() must restore exact sun light_color")
	_check_approx(sun.light_energy, 1.75, "restore() must restore exact sun light_energy")
	_check_approx(sun.shadow_opacity, 0.63, "restore() must restore exact sun shadow_opacity")
	_check(sun.shadow_enabled == true, "restore() must restore exact sun shadow_enabled")
	_check_approx(moon.light_energy, 0.15, "restore() must restore exact moon light_energy")
	_check(moon.shadow_enabled == false, "restore() must restore exact moon shadow_enabled")

	# Second roundtrip simulating post-save re-apply and final exit restore.
	_check(session.apply_preview(rig, 0.24), "Second preview roundtrip should apply Dawn cleanly")
	session.restore()
	_check(world.environment == authored_env, "Second restore() must keep exact authored Environment")
	_check_approx(sun.light_energy, 1.75, "Second restore() must keep zero drift on sun energy")

	root.free()


func _test_demo_scene_runtime_integration() -> void:
	var packed := load("res://demo/demo_scene.tscn") as PackedScene
	_check(packed != null, "demo/demo_scene.tscn should load cleanly")
	if packed == null:
		return

	var demo := packed.instantiate()
	add_child(demo)
	await get_tree().process_frame

	var rig := demo.get_node_or_null("DayNightRig") as DayNightRig
	var sun := demo.get_node_or_null("SunLight") as DirectionalLight3D
	var world := demo.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var west_lantern := demo.get_node_or_null("World/Lanterns/LanternWest/Light") as OmniLight3D

	_check(rig != null, "Demo scene must contain DayNightRig")
	_check(sun != null, "Demo scene must contain SunLight")
	_check(world != null and world.environment != null, "Demo scene must contain WorldEnvironment with Environment")
	_check(west_lantern != null, "Demo scene must contain plaza lantern light")

	if rig != null and sun != null and west_lantern != null:
		var time_events: Array[float] = []
		var periods_seen: Array[String] = []
		rig.time_changed.connect(func(t: float, _s: Dictionary) -> void:
			time_events.append(t)
		)
		rig.period_changed.connect(func(period: String) -> void:
			periods_seen.append(period)
		)

		_check(rig.jump_to_preset("Noon"), "rig.jump_to_preset('Noon') should succeed")
		_check_approx(west_lantern.light_energy, 0.0, "Plaza lanterns should be off at Noon")
		_check(sun.shadow_enabled, "Sun shadow_enabled should be true at Noon")

		# Horizon seam must gate shadow_enabled off to save a shadow pass.
		var seam_time := rig.profile.night_fraction * 0.5
		_check(rig.set_time_of_day(seam_time), "rig.set_time_of_day(dawn_seam) should succeed")
		_check_approx(sun.light_energy, 0.0, "Sun light_energy should be 0.0 at horizon seam")
		_check(not sun.shadow_enabled, "Zero-energy shadow gating should disable shadow_enabled at horizon seam")

		# Jump to Night: shadow restores, moonlight active, lanterns glow warmly.
		_check(rig.jump_to_preset("Night"), "rig.jump_to_preset('Night') should succeed")
		_check(sun.shadow_enabled, "Shadow gating should re-enable shadow_enabled when moonlight > 0")
		_check(west_lantern.light_energy > 1.0, "Plaza lanterns should light up at Night")

		# Jump to Dusk: period signal fired and time_changed fired.
		_check(rig.jump_to_preset("Dusk"), "rig.jump_to_preset('Dusk') should succeed")
		_check(time_events.size() == 4, "time_changed signal should emit on each update (got %d)" % time_events.size())
		_check(periods_seen.has("Night") and periods_seen.has("Dusk"), "period_changed signal should emit on preset transitions")

		# Auto-advance should progress time cleanly when enabled.
		var before_auto := rig.get_time_of_day()
		rig.day_length_seconds = 10.0
		rig.set_auto_advance(true)
		await get_tree().process_frame
		await get_tree().process_frame
		rig.set_auto_advance(false)
		_check(rig.get_time_of_day() != before_auto, "auto_advance should advance time_of_day across frames")

	demo.queue_free()
	await get_tree().process_frame


static func _make_test_environment() -> Environment:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.11, 0.22, 0.33, 1.0)
	sky_mat.sky_horizon_color = Color(0.44, 0.55, 0.66, 1.0)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.31, 0.41, 0.51, 1.0)
	env.ambient_light_energy = 0.77
	env.fog_enabled = true
	env.fog_light_color = Color(0.61, 0.71, 0.81, 1.0)
	env.fog_density = 0.0045
	return env
