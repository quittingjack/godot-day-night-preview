# Godot Day Night Editor Preview

A self-contained, zero-dependency **Godot 4.7** plugin and lighting rig that lets you scrub and preview 24-hour day/night lighting profiles right inside the **3D Editor viewport** — without mutating your game clock or dirtying saved `.tscn` lighting values.

| Dawn (`05:46`) | Noon (`12:00`) |
| :---: | :---: |
| ![Dawn lighting preview](docs/screenshots/dawn.png) | ![Noon lighting preview](docs/screenshots/noon.png) |
| **Dusk (`18:29`)** | **Night (`00:00`)** |
| ![Dusk lighting preview](docs/screenshots/dusk.png) | ![Night lighting preview](docs/screenshots/night.png) |

---

## What Problem Does This Solve?

Tuning outdoor 3D lighting across Dawn, Noon, Dusk, and Night is usually painful in Godot:

- You either press **F5**, wait for the game to boot, fast-forward your in-game clock, inspect shadows, stop the game, tweak a color, and repeat — or
- You temporarily rotate `DirectionalLight3D` and edit `WorldEnvironment` in the 3D Editor and accidentally commit temporary sunset values into your saved `.tscn` scene.

**Godot Day Night Editor Preview** solves both problems:

1. **Data-driven 24-hour profiles (`DayNightProfile` + `DayNightPreset`)** — author keyframes for sun/moon rotation, light color & energy, shadow opacity, ambient light, procedural sky gradient, fog, glow bloom, and `night_factor` in a reusable `.tres` resource.
2. **Non-destructive 3D Editor preview** — scrub any hour of the day or jump between presets right in the 3D viewport. The plugin snapshots your authored light properties and swaps in an isolated deep copy of `Environment` (including `Sky` and `ProceduralSkyMaterial`).
3. **Zero `.tscn` diff pollution** — whenever you press **Ctrl+S** (save), click **Reset Authored**, toggle **Live Preview** off, switch scenes, or disable the plugin, your exact authored light properties and original `Environment` resource reference are restored automatically.

---

## 60-Second Quick Start

### Option A: Preview directly in the Godot 4.7 3D Editor

1. Open this folder (`project.godot`) in **Godot 4.7** (the plugin is already enabled in Project Settings).
2. Open `demo/demo_scene.tscn` in the **3D** workspace.
3. Open the preview controls using any of these three shortcuts:
   - Click **`Day/Night`** in the top 3D viewport toolbar, **or**
   - Click the **`Day Night Preview`** tab in the bottom editor dock, **or**
   - Choose **`Project -> Tools -> Day Night Editor Preview`**.
4. Click any preset button (**`Dawn`**, **`Morning`**, **`Noon`**, **`Afternoon`**, **`Dusk`**, **`Night`**) or drag the **time-of-day slider**.
   - **Live Preview** turns on automatically and updates the 3D scene immediately.
   - Click **`Inspect Profile`** to edit colors, energies, or sun arc angles in the Inspector and watch the 3D viewport update live.
   - Click **`Reset Authored`** (or toggle **`Live Preview`** off) to snap back to your saved scene lighting.

### Option B: Run the Interactive Demo Scene (`F5`)

1. Press **F5** (main scene is `demo/demo_scene.tscn`).
2. Use the bottom HUD to test full runtime transitions:
   - Click **`1. Dawn`** – **`6. Night`** (or press keys **`1`** – **`6`**).
   - Drag the 24-hour slider to verify smooth interpolation and horizon transitions.
   - Toggle **`Auto-Cycle`** (or press **`Space`**) and adjust speed (`1x`, `3x`, `6x`, `12x`).
   - Toggle **`Orbit Camera`** or drag with the mouse to inspect shadows and glowing night lanterns.

---

## Editor UI Walkthrough

### 3D Viewport Toolbar Shortcut

At the top of the 3D editor viewport, the plugin adds a compact **`Day/Night`** button:
- Clicking it opens the **`Day Night Preview`** bottom dock.
- While previewing, the label updates to **`Day/Night: HH:MM`** (for example, `Day/Night: 18:29`) so you always know you are looking at a temporary preview rather than saved scene values.

### Bottom Dock (`Day Night Preview`)

| Control | What It Does |
| :--- | :--- |
| **`Presets:` row** | Dynamically generated from the active `DayNightProfile.presets` (defaults: `Dawn`, `Morning`, `Noon`, `Afternoon`, `Dusk`, `Night`). Hover any button to see its `HH:MM` clock time and normalized phase. |
| **Time Slider (`0.000` – `0.999`)** | Scrubs continuously through the 24-hour cycle (`0.000 = 00:00`, `0.250 = 06:00`, `0.500 = 12:00`, `0.750 = 18:00`). Displays both 24-hour clock time (`HH:MM`) and normalized phase. |
| **Telemetry line** | Shows the interpolated period (`Dawn -> Morning`), active orbital arc (`Day Arc` or `Night Arc`), light elevation in degrees, active light energy, and `Night Factor`. |
| **`Live Preview`** | Master switch for editor viewport preview. Turning it off immediately restores authored lighting. |
| **`Reset Authored`** | Turns off `Live Preview` and restores every authored `DirectionalLight3D` property and the exact original `Environment` resource. |
| **`Inspect Profile`** | Opens the active `DayNightProfile` resource directly in the Godot Inspector for live tweaking. |
| **`Select Rig`** | Selects the active `DayNightRig` node in the Scene tree (helpful if a scene has multiple rigs—selecting a `DayNightRig` makes it the active preview target). |
| **Status label** | Confirms whether preview is active without touching saved scene values, or explains what node/resource is missing. |

### Save Safety (`Ctrl+S`)

When you save a scene while **`Live Preview`** is active, Godot invokes `EditorPlugin._apply_changes()` right before writing the `.tscn` file:
1. The plugin restores your authored `SunLight` / `MoonLight` properties and re-attaches your exact original `Environment` resource.
2. Godot saves the clean authored scene to disk.
3. On the next frame, the plugin re-applies the preview in the viewport so your workflow is uninterrupted.

---

## `DayNightProfile` & `DayNightPreset` Property Reference

### `DayNightProfile` (`addons/day_night_preview/day_night_profile.gd`)

| Group | Property | Default | Description |
| :--- | :--- | :--- | :--- |
| *(root)* | `enabled` | `true` | Master toggle. When `false`, both editor preview and runtime `DayNightRig` leave lighting untouched. |
| **Time Of Day Presets** | `presets` | `Array[DayNightPreset]` | Two or more keyframes with unique `time_of_day` values in `[0.0, 1.0)`. Order in the array does not matter; the sampler sorts chronologically and wraps smoothly across midnight (`1.0 -> 0.0`). |
| **Sun & Moon Arc** | `night_fraction` | `0.38` | Fraction of the 24h cycle spent on the night arc (centered at `0.0`). Dawn horizon transition occurs at `night_fraction * 0.5`; dusk occurs at `1.0 - night_fraction * 0.5`. |
| **Sun & Moon Arc** | `sun_azimuth_offset_degrees` | `-35.0` | Rotates the entire east-to-west sky arc around the Y axis (`-180` to `180`). |
| **Sun & Moon Arc** | `arc_azimuth_span_degrees` | `150.0` | Total horizontal angle swept from rise to set across one arc. |
| **Sun & Moon Arc** | `arc_floor_elevation_degrees` | `16.0` | Minimum elevation angle at rise/set so shadows never stretch infinitely at `0` degrees. |
| **Sun & Moon Arc** | `day_peak_elevation_degrees` | `64.0` | Peak sun elevation reached at noon (`0.50`). |
| **Sun & Moon Arc** | `night_peak_elevation_degrees` | `52.0` | Peak moon elevation reached at midnight (`0.00`). |
| **Sun & Moon Arc** | `arc_fade` | `0.05` | Fraction of each arc spent fading light energy smoothly from `0` at rise and back to `0` at set, preventing any visible jump when the light resets east. |
| **Moon Light** | `moon_color` | `Color(0.56, 0.72, 1.0)` | Direct light color applied during the night arc. |
| **Moon Light** | `moon_shadow_opacity` | `0.70` | Shadow opacity applied during the night arc. |

### `DayNightPreset` (`addons/day_night_preview/day_night_preset.gd`)

| Group | Property | Description |
| :--- | :--- | :--- |
| *(root)* | `label` | Display name shown on preset buttons and emitted via `DayNightRig.period_changed`. |
| *(root)* | `time_of_day` | Normalized timestamp in `[0.0, 1.0)` (`0.0 = 00:00`, `0.5 = 12:00`). |
| **Direct Light** | `light_color`, `light_energy`, `shadow_opacity` | Daytime directional light appearance (energy is multiplied by the horizon fade envelope). |
| **Direct Light** | `moon_energy` | Nighttime directional light energy (applied to `sun_light` in single-light mode, or `moon_light` in dual-light mode). |
| **Sky & Ambient** | `ambient_color`, `ambient_energy` | Written to `Environment.ambient_light_color` and `ambient_light_energy`. |
| **Sky & Ambient** | `sky_top_color`, `sky_horizon_color`, `ground_bottom_color` | Written to `ProceduralSkyMaterial` when `Environment.sky.sky_material` is a `ProceduralSkyMaterial`. |
| **Fog & Atmosphere** | `fog_color`, `fog_density` | Written to `Environment.fog_light_color` and `fog_density`. |
| **Fog & Atmosphere** | `glow_bloom` | Written to `Environment.glow_bloom`. |
| **Fog & Atmosphere** | `night_factor` | Normalized darkness weight (`0.0` day to `1.0` deep night) exposed in sample dictionaries and signals for driving streetlamps, windows, or custom shaders. |

---

## How to Drop Into Your Own 3D Project

1. **Copy the plugin**: Copy the `addons/day_night_preview/` folder into your project's `addons/` directory.
2. **Enable the plugin**: Open **`Project -> Project Settings -> Plugins`** and enable **`Day Night Editor Preview`**.
3. **Add `DayNightRig` to your 3D scene**:
   - Add a **`DayNightRig`** node anywhere in your 3D scene.
   - Assign **`Sun Light`** (`DirectionalLight3D`) and **`World Environment`** (`WorldEnvironment`). *(If left unassigned, `DayNightRig` automatically looks for sibling/child `DirectionalLight3D` and `WorldEnvironment` nodes.)*
   - *(Optional)* Assign **`Moon Light`** (`DirectionalLight3D`) if you want a separate night directional light. Leave **`Moon Light`** empty for single-shadow-caster mode (recommended for performance: `Sun Light` seamlessly handles both arcs and fades to `0` energy at horizon turnarounds).
4. **Create or copy a `DayNightProfile`**:
   - Either copy `demo/default_day_night_profile.tres` as a starting template, **or**
   - Create a new `DayNightProfile` resource in the Inspector and add at least 2 `DayNightPreset` entries (or build one in code with `DayNightProfile.create_default()`).
5. **Configure your `Environment`** (recommended settings so every profile property shows up):
   - **Background Mode**: `Sky` with a `Sky` -> `ProceduralSkyMaterial`.
   - **Ambient Light Source**: `Color` (or `Sky` with `Sky Contribution < 1.0`) so `ambient_color` and `ambient_energy` take direct effect.
   - **Fog**: Enable `Fog` if you want `fog_color` and `fog_density` to drive atmospheric haze.
6. **Drive lighting from gameplay code** (optional):

```gdscript
@onready var day_night: DayNightRig = $DayNightRig

func _ready() -> void:
    # Connect to react to lighting transitions (lamps, windows, ambient audio, etc.)
    day_night.time_changed.connect(_on_time_changed)
    day_night.period_changed.connect(_on_period_changed)

    # Jump to a preset or set any normalized hour [0.0, 1.0)
    day_night.jump_to_preset("Dusk")
    # Or drive from your own clock:
    # day_night.set_time_of_day(0.75)

func _on_time_changed(time_of_day: float, sample: Dictionary) -> void:
    var night_weight: float = sample["night_factor"]
    # Fade streetlamps in when night_weight > 0.3

func _on_period_changed(period_name: String) -> void:
    print("Entered lighting period: ", period_name)
```

---

## Project Layout

```text
godot-day-night-preview/
├── addons/day_night_preview/
│   ├── plugin.cfg                  # Godot plugin manifest
│   ├── plugin.gd                   # EditorPlugin (3D toolbar button, bottom dock, save-safe hooks)
│   ├── preview_panel.tscn          # Bottom dock UI
│   ├── preview_session.gd          # Non-destructive snapshot/isolate/restore state machine
│   ├── day_night_rig.gd            # Reusable DayNightRig scene node
│   ├── day_night_profile.gd        # Reusable DayNightProfile Resource + default factory
│   ├── day_night_preset.gd         # Keyframe DayNightPreset Resource
│   └── day_night_sampler.gd        # Pure stateless interpolation & application engine
├── demo/
│   ├── demo_scene.tscn             # Self-contained 3D village plaza demo scene
│   ├── default_day_night_profile.tres  # 6-keyframe default lighting profile
│   ├── demo_hud.gd                 # Interactive runtime time slider & telemetry HUD
│   ├── demo_camera_orbit.gd        # Turntable / mouse-drag camera script
│   └── night_lantern_controller.gd # Example DayNightRig.time_changed listener for lamps & windows
├── tests/
│   ├── run_tests.tscn              # Headless automated test runner scene
│   └── run_tests.gd                # 145 assertions covering presets, wrap-around, arcs & editor state safety
├── docs/screenshots/               # Captured Dawn, Noon, Dusk, and Night demo renders
├── project.godot                   # Out-of-the-box Godot 4.7 project (GL Compatibility)
├── icon.svg
└── LICENSE                         # MIT License
```

---

## Running Automated Tests

Run the headless Godot test suite from the repository root (replace the Godot executable path with your local Godot 4.7 binary):

```powershell
godot --headless --path . res://tests/run_tests.tscn --quit-after 600
```

On Windows, use the `*_console.exe` build of Godot 4.7 to see standard output directly in PowerShell:

```powershell
& 'path\to\Godot_v4.7.2-stable_win64_console.exe' --headless --path . res://tests/run_tests.tscn --quit-after 600
```

Expected output:

```text
=== Day Night Editor Preview Test Suite ===
=== Summary: 145 passed, 0 failed ===
ALL TESTS PASSED
```

You can also verify the editor plugin loads cleanly in headless editor mode:

```powershell
godot --headless --path . --editor --quit --quit-after 600
```

---

## Troubleshooting FAQ

**Why don't my ambient light colors change when I scrub the slider?**
Check your `WorldEnvironment` -> `Environment` -> `Ambient Light` -> `Source`. Godot defaults to `Sky`, which ignores `ambient_light_color` when `Sky Contribution` is `1.0`. Set `Source` to **`Color`** (or lower `Sky Contribution` below `1.0`).

**Why doesn't the sky gradient change?**
`DayNightSampler` updates `sky_top_color`, `sky_horizon_color`, `ground_horizon_color`, and `ground_bottom_color` on a **`ProceduralSkyMaterial`**. Make sure `Environment.background_mode` is **`Sky`**, `Environment.sky` is assigned a `Sky` resource, and `sky_material` is a **`ProceduralSkyMaterial`**.

**My scene turned solid fog color after enabling Fog!**
Check `Environment.fog_mode`:
- In Godot's default **`Exponential`** fog mode, outdoor `fog_density` values are small (`0.001` – `0.01`).
- In **`Depth`** fog mode, `fog_density` is a `0.0` – `1.0` blend factor governed by `fog_depth_begin` and `fog_depth_end`.
Adjust each preset's `fog_density` to match whichever fog mode your `Environment` uses.

**Why does the status bar say `"All presets must have unique time_of_day values"` or `"Profile needs at least 2 presets"`?**
Every `DayNightProfile` needs at least two non-null `DayNightPreset` entries with distinct `time_of_day` values in `[0.0, 1.0)`. Click **`Inspect Profile`** to fix duplicate timestamps or empty slots.

**I saved my scene while previewing Dusk — did it overwrite my authored lighting?**
No. Before Godot writes the `.tscn` file, `plugin.gd` (`_apply_changes()`) restores your original `DirectionalLight3D` transform/color/energy/shadows and re-attaches your original `Environment` resource reference, then resumes preview on the following frame.

**Should I assign `moon_light` or leave it empty?**
- **Leave `moon_light` empty (recommended default)**: A single `DirectionalLight3D` (`sun_light`) handles both the day arc and the night arc, fading smoothly to `0.0` energy at horizon seams so there is only ever **one** directional shadow pass.
- **Assign `moon_light`**: `sun_light` handles the day arc (and turns off at night) while `moon_light` handles the night arc (and turns off during the day). With `DayNightRig.gate_zero_energy_shadows = true`, the inactive light's `shadow_enabled` is automatically gated off at runtime.

---

## License

MIT License — see [LICENSE](LICENSE).
