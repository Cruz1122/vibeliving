# World visuals

The shared look for the 3D world. One profile scene owns the sky, ambient light,
tonemap, environment adjustments, the shadow-casting sun and a continuous
day/night cycle, so every mounted world gets the same palette.

## Files

| File | What it does |
|---|---|
| `vibeliving_visual_profile.tscn` | WorldEnvironment (custom sky, ACES, adjustments, fog) + the `DayNightCycle` with the sun and moon. Instance it once per active scene tree. |
| `visual_profile.gd` | Keeps the profile a singleton: a duplicate instance frees itself so the tree never has two WorldEnvironments, two suns or two moons. |
| `day_night_cycle.gd` | Reads the continuous `GameClock` hour and drives sun/moon direction and energy, ambient light, fog, exposure and the sky uniforms. Sky colours update at 2 Hz; sun/moon shadow transforms update at 0.5 Hz, because a directional shadow re-render is the expensive part of the cycle. |
| `sky.gdshader` | `shader_type sky` gradient, sun disk, moon crescent and two procedural star layers. No `TIME`, so it does not force a per-frame radiance rebuild. |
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
  `max_distance = 40 m`, `split_1 = 0.2`. The moon uses the same two-split
  setting and is only visible while the sun is down.
- The sky's radiance cubemap is 32 px and the cycle updates at 2 Hz, so the
  sky's uniform changes never become a per-frame cost.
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

## Using it

Instance `vibeliving_visual_profile.tscn` in the scene that owns the world (the
street does it). Wrapper scenes may instance it too: the first instance stays and
any later one frees itself in `_ready()`. Do not add a second WorldEnvironment,
sun or moon by hand. `Environment`, `Sky` and the sky `ShaderMaterial` are
`resource_local_to_scene`, so a duplicate profile cannot mutate the winner's
palette before it frees itself.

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
range defaults to 28–48 m. The whole field uses three blades per tuft, a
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

The cycle runs at 2 Hz and the sky radiance cubemap stays at 32 px, so a uniform
change costs a small six-face pass instead of a full-resolution one. Two 20 s
runs at 1920x1080 on the final head gave **354.20 avg / 174.92 1% low** and
**323.93 / 137.99**, with **309 draw calls** each. The base commit on the same
host gave **301.14 / 117.52**, **227.61 / 110.82** and **177.70 / 38.59**, so
the cycle does not regress the benchmark; the tail remains host-load sensitive,
as noted above.
