# World visuals

The shared look for the 3D world. One profile scene owns the sky, ambient light,
tonemap, environment adjustments, the shadow-casting sun and a continuous
day/night cycle, so every mounted world gets the same palette.

## Files

| File | What it does |
|---|---|
| `vibeliving_visual_profile.tscn` | WorldEnvironment (custom sky, ACES, adjustments, fog) + the `DayNightCycle` with the sun and moon. Instance it once per active scene tree. |
| `visual_profile.gd` | Keeps the profile a singleton: a duplicate instance frees itself so the tree never has two WorldEnvironments, two suns or two moons. |
| `day_night_cycle.gd` | Reads the continuous `GameClock` hour and drives sun/moon direction and energy, ambient light, fog, exposure and the sky uniforms. The visible sun/moon disk and sky colours update every rendered frame; the shadow-casting light aim updates at 0.5 Hz (20 Hz during the sleep sunrise), because a directional shadow re-render is the expensive part of the cycle. It also exposes `shadow_max_distance` (default 100 m, clamped to 40-160 m) for both directional lights. |
| `sky.gdshader` | `shader_type sky` gradient, sun disk, moon crescent and two procedural star layers. The visible uniforms follow every rendered frame; the radiance cubemap is 32 px. |
| `blob_shadow.gdshader` | Soft unshaded contact blob for props whose real shadow costs more than it reads. |
| `emissive_halo.gdshader` | Additive camera-facing halo for the lamp heads. Emissive accent without a glow pass. |
| `grass_blade.gdshader` | Lit, wind-animated grass blade: tapered geometry bends with `TIME`, fades by shrinking into its root, and reads an upward normal so both ribbon faces stay green. |
| `grass_field.gd` | Deterministic `MultiMeshInstance3D` grass field built from procedural 3-blade tufts, rectangular/disc patches and rectangle/disc/ring exclusions. One draw call for the whole lawn. |
| `positioned_multimesh.gd` | Fills a MultiMesh from world-space positions. Used by the street lamp blobs and halos (one draw call each). |
| `tests/test_visual_profile.gd` | Headless structure, budget-guard and singleton checks. |
| `tests/test_day_night_cycle.gd` | Headless phase, continuity, clock-binding and resource-isolation checks. |
| `tests/test_grass_field.gd` | Headless blade count, volume, placement/exclusion, shader, determinism and map-integration checks. |

## Renderer contract

Target renderer: **GL Compatibility** (OpenGL 3.3). The profile only uses
features the official renderer table lists for Compatibility:

- Tonemapping, adjustments (brightness/contrast/saturation) and depth fog: supported.
- Glow: supported, but a separate full-screen pass. Measured here at **+517 draw
  calls** and roughly **136 FPS vs ~200 FPS** on the benchmark, so it stays off.
- SSAO: supported (simplified since 4.6), but a second full-screen pass; off.
- Contact shadows / PCSS: **not supported**. The street uses real directional
  shadows for geometry and a batch of flat blob quads under the lamps.
- Custom post-processing with a fullscreen quad: supported; the HUD aura uses it
  one transparent quad and reads no screen texture.

Docs: <https://docs.godotengine.org/en/latest/tutorials/rendering/renderers.html>
and <https://docs.godotengine.org/en/latest/tutorials/3d/environment_and_post_processing.html>.

## Look

- Custom `sky.gdshader`: a zenith-to-horizon gradient, a warm band low on the
  sun side at dawn/dusk, a sun disk with a tight halo, a moon crescent and two
  layers of stars. ACES tonemap, adjustments `+8%` contrast, `+30%` saturation.
- Dawn (06:00) and dusk (18:00) keep the sun near the horizon with warm light;
  noon raises a white-warm sun to `1.25`; night hides the sun, raises the moon
  and the stars, and drops ambient energy to `0.12` and exposure to `0.68`.
- Neutral-cool ambient so shadowed sides keep a blue cast, warm sun with
  `shadow_opacity 0.9`. The sun keeps `directional_shadow_mode = 1` (two splits),
  `max_distance = 100 m` (the profile default; callers may choose 40-160 m),
  `split_1 = 0.2`. The moon uses the same two-split setting and distance, and is
  only visible while the sun is down. At the same 2048 shadow atlas the 100 m
  range is ~2.5x coarser per texel than the old 40 m: the 08:30 close-up A/B
  shows slightly coarser edges but no acne or detached shadows. Graphics presets
  own any shadow-map-size increase.
- The sky's radiance cubemap is 32 px. The visible disk/colour uniforms now
  follow every rendered frame; this is deliberate after the user asked for the
  sun and moon to move at the assigned FPS.
- Six lamp heads share one additive halo batch and one contact-blob batch; each
  batch is a single draw call. Both live under `StreetProps`, so the model
  playtest map that removes the street props removes them with the props.

## Day/night cycle

`GameClock.get_hour_float()` returns the continuous wall-clock hour in
`[0.0, 24.0)`. `session_flow.gd` finds the live profile (group
`vibeliving_visual_profile`) and calls `bind_clock(session.clock)` once the world
is mounted, so the cycle follows sleep, `time_scale` and the 04:00 lock without
a second clock.

`DayNightCycle.set_time_of_day(hour)` pins a reading for tests, screenshots and
the model viewer; `release_time_override()` returns to the bound clock. The
`GameClock` contract only visits 08:00 through 04:00 (the 04:00-08:00 span is
skipped). Sleeping calls `play_sunrise_transition()`, a three-second sunrise
from the sleep hour to 08:00, so the player sees 06:00 in gameplay. The static
06:00 contact-sheet shot is still a pinned preview of the same cycle.

The visible sky follows the renderer: every rendered frame refreshes the
sun/moon disk direction and all colour uniforms. The directional-light aim stays
at 0.5 Hz because moving it re-renders the shadow map; the disk moves smoothly,
the shadow edges step about 1 deg every two real seconds at dawn/dusk. At 240 Hz
the visible sky updates 240 times per second. `play_sunrise_transition()` is a
deliberate three-second time-lapse over 3-4 game hours; during it the light aim
rises to 20 Hz (about 1.5 deg per step) and the final hour is forced. A headless
probe of the 4-8 h transition measured 60 aim updates, a max 0.99 deg aim step
and a 0.00 deg end error; a 0.5 Hz aim during the same transition stepped 39.65
deg and ended 19.2 deg stale.

## Using it

Instance `vibeliving_visual_profile.tscn` in the scene that owns the world (the
street does it). Wrapper scenes may instance it too: the first instance stays and
any later one frees itself in `_ready()`. Do not add a second WorldEnvironment,
sun or moon by hand. `Environment`, `Sky` and the sky `ShaderMaterial` are
`resource_local_to_scene`, so a duplicate profile cannot mutate the winner's
palette before it frees itself.

`VisualProfile.set_shadow_distance(m)` forwards to
`DayNightCycle.shadow_max_distance`; the cycle clamps the value to 40-160 m and
writes it to both the sun and the moon. The profile default is 100 m, which
reaches the far side of the street map. Graphics presets should call it on the
live profile (group `vibeliving_visual_profile`).

## Volumetric grass

The playtest map adds one `GrassField` over the lawn planes: the roundabout
island (disc `r = 6.9 m`, 14 tufts/m²), the four corner lots (2.2/m²) and a
2.5 m band along every inner sidewalk (9/m²). That is **14,578 tufts /
43,734 blades in one MultiMesh and one draw call**; grass does not enter the
shadow pass (`cast_shadow = OFF`). The roundabout roadway is an annulus
exclusion (`7.4 m < r < 16.6 m`), so the island keeps its grass, the lots start
outside the ring, and no blade grows on the road. Rectangular exclusions cover
the shops, offices, house, displays and parking lot.

`grass_blade.gdshader` is a lit spatial shader: the scene sun/moon lights it,
two overlapping sine waves bend the tips with `TIME`, and camera distance fades
a tuft by shrinking it into its root instead of alpha-blending it. The fade
range defaults to 60–180 m; the textured ground carries the lawn beyond it. The whole field uses three blades per tuft, a
deterministic `tuft_seed`, and `cull_disabled` so blades read from both sides.

`MultiMesh.get_instance_transform()` reads through the RenderingServer and
returns identity under the headless dummy renderer, so `GrassField` keeps a
CPU-side copy (`get_tuft_transform()` / `get_tuft_color()`) for tests and
capture tools.

## Verification

```sh
godot --headless --path . -s res://game/world/visuals/tests/test_visual_profile.gd
godot --headless --path . -s res://game/world/visuals/tests/test_day_night_cycle.gd
godot --headless --path . -s res://game/world/visuals/tests/test_grass_field.gd
python3 tools/validate_structure.py
python3 tools/validate_godot.py
```

Frame-budget note: nested SubViewports (title room, waste-station display,
viewmodel display) make a single benchmark run fluctuate by hundreds of draw
calls and by 100+ FPS. Interleaved A/B runs (three pairs, base commit then this
branch, 20 s sample, 6 s warmup, the shared `tools/benchmark_fps.gd` command)
gave these medians:

| Metric | Base 4eb9307 | This branch |
|---|---|---|
| `avg_fps` | 217.6 | **263.8** |
| `1% low FPS` | 92.5 | **114.0** |
| `p50_frame_ms` | 3.77 | **3.38** |
| `p95_frame_ms` | 9.03 | **6.03** |
| `avg_draw_calls` | 1183.7 | **1088.0** |

The table above is the profile-only A/B. On the final integrated branch
(visual profile + static batcher + the HUD aura with a discarded transparent
center, grade overlay removed), two 20 s runs at 1920x1080 gave **345.12 avg /
132.26 1% low** and **321.46 / 137.76**, with **315 draw calls** each. The
target is `avg >= 144` and `1% low >= 120`; report the pair, not a single peak.
The p99 tail is still ~7.3-7.6 ms, so a 143.88 Hz VSync frame can occasionally
miss its 6.95 ms budget; that is a non-blocking tail, not the chosen metric.
A controlled A/B that disables the nested viewports (so only the world profile
changes) also favoured this branch: `avg 214.6 / p50 3.83 / p95 8.35` versus
`175.1 / 4.91 / 9.88`.

Glow probe on the same benchmark: enabled at intensity 0.5 it raised draw calls
`1462 -> 1979` and dropped `avg_fps` to `136.6` (`p50 7.01 ms`). That is the
reason glow is off; the additive lamp halos are the cheap substitute.

## Day/night budget

The earlier 60 Hz cap was a performance compromise. After the user asked the
sun and moon to move at the assigned FPS, the visible path is uncapped; the
radiance cubemap stays at 32 px, but the uniform changes refresh every frame. A
sky-only probe (profile + camera, 1920x1080, VSync off, GTX 1650, 4 s warmup,
12 s sample) compared the 2 Hz baseline with the previous cap and the uncapped
path:

| Run | Sky updates | avg FPS | p50 ms | p95 ms | p99 ms |
|---|---|---|---|---|---|
| base (2 Hz) | 2.0 Hz | 561.2 | 1.54 | 3.74 | 5.18 |
| previous cap (60 Hz) | 60.0 Hz | 568.1 | 1.59 | 3.58 | 4.48 |
| previous cap (60 Hz) | 59.8 Hz | 539.6 | 1.55 | 3.81 | 5.22 |
| base (2 Hz) | 2.0 Hz | 522.6 | 1.53 | 4.05 | 6.65 |

The uncapped path (sky updates at the 455-480 FPS render rate) averaged 455-480
FPS but pushed p99 to ~10.3 ms. That is the performance cost of per-frame
sun/moon motion; an integrated run on a loaded host measured 242.49 avg /
107.99 1% low, while quieter runs were above 120. If the 144/120 target must win
over smoothness, the next optimisation is a separate cheap sun/moon disk that
does not dirty the sky radiance every frame.

The integrated `model_playtest` benchmark is host-load sensitive: five parallel
agent suites on this host kept the load average at 7-9 while it ran. Interleaved
12 s pairs (`taskset -c 4-7`, 4 s warmup, 1920x1080) gave:

| Run | avg FPS | 1% low FPS |
|---|---|---|
| base 5 | 190.8 | 83.8 |
| this branch 5 | 195.2 | 79.2 |
| this branch 6 | 224.7 | 101.1 |
| base 6 | 153.6 | 52.0 |
| base 7 | 208.8 | 101.0 |
| this branch 7 | 151.4 | 57.2 |
| median base | 190.8 | 83.8 |
| median this branch | 195.2 | 79.2 |

The medians are inside host-load noise (avg +2%, 1% low -5%); the spread is the
busy host, not the cycle. A quieter-host 10 s pair (same scene, `prime-run`)
gave base **275.0 avg / 98.7 1% low** and this branch **303.8 / 121.1**. The
144/120 target needs a quiet desktop; report the pair, not a single peak.
