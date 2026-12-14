# World visuals

The shared look for the 3D world. One profile scene owns the sky, ambient light,
tonemap, environment adjustments, the shadow-casting sun and a continuous
day/night cycle, so every mounted world gets the same palette.

## Files

| File | What it does |
|---|---|
| `vibeliving_visual_profile.tscn` | WorldEnvironment (custom sky, ACES, adjustments, fog) + the `DayNightCycle` with the sun and moon. Instance it once per active scene tree. |
| `visual_profile.gd` | Keeps the profile a singleton: a duplicate instance frees itself so the tree never has two WorldEnvironments, two suns or two moons. |
| `day_night_cycle.gd` | Reads the continuous `GameClock` day/hour and drives sun/moon direction and energy, weather-modulated ambient light, fog, exposure and sky uniforms. It maps the graphics preset to the sky's bounded layer/tap cost. The shadow-casting light aim updates at 0.5 Hz (20 Hz during the sleep sunrise), because a directional shadow re-render is the expensive part of the cycle. It also exposes `shadow_max_distance` (default 100 m, clamped to 40-160 m) for both directional lights. |
| `sky_weather.gd` | Pure `RefCounted` daily weather model. Day-seeded RNG selects one authored clear, cirrus, cumulus, overcast or storm arc; repeat samples for the same day/hour produce the same state. It exposes coverage, type, wind, tints, ambient/fog multipliers and context-gated signature events without creating per-frame arrays or dictionaries. |
| `sky.gdshader` | `shader_type sky` gradient, sun disk, full moon, two procedural star layers, layered cloud planes, and weather signature events. The visible sky samples a seamless FastNoiseLite texture; the radiance cubemap skips cloud/event work and stays 32 px. No shader `TIME`; the cycle supplies wind and event progress. |
| `blob_shadow.gdshader` | Soft unshaded contact blob for props whose real shadow costs more than it reads. |
| `emissive_halo.gdshader` | Additive camera-facing halo for the lamp heads. Emissive accent without a glow pass. |
| `grass_blade.gdshader` | Lit, wind-animated grass blade: tapered geometry bends with `TIME`, fades by shrinking into its root, and reads an upward normal so both ribbon faces stay green. |
| `grass_field.gd` | Deterministic `MultiMeshInstance3D` grass field built from procedural 3-blade tufts, rectangular/disc patches and rectangle/disc/ring exclusions. One draw call for the whole lawn. |
| `positioned_multimesh.gd` | Fills a MultiMesh from world-space positions. Used by the street lamp blobs and halos (one draw call each). |
| `street_lamp_lights.gd` | Spawns warm `OmniLight3D` bulbs under the six blockout lamp heads (no shadows). They switch on at 18:00 with a one-minute fade. The playtest map removes those props. |
| `street_lamp_bank.gd` | Lights the roundabout's imported luminaires: a downward `SpotLight3D`, a glowing diffuser and an additive ground pool per `Difusor de luminaria`. Energy follows the day/night cycle: on at 18:00, off at noon. |
| `street_lamp_pool.gdshader` | Additive soft disc used by the street-lamp pools. |
| `tests/test_visual_profile.gd` | Headless structure, budget-guard and singleton checks. |
| `tests/test_day_night_cycle.gd` | Headless phase, continuity, clock-binding and resource-isolation checks. |
| `tests/test_sky_weather.gd` | Headless day-seed reproducibility, adjacent-day change, pinned-hour wind and weather-gated signature-event checks. |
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
  sun side at dawn/dusk, a sun disk with a tight halo, a full moon and two
  layers of stars. ACES tonemap, adjustments `+8%` contrast, `+30%` saturation.
- Dawn (06:00) and dusk (18:00) keep the sun near the horizon with warm light;
  noon raises a white-warm sun to `1.25`; night hides the sun, raises the moon
  and the stars, and drops ambient energy to `0.12` and exposure to `0.68`.
  Nightfall keeps its current start and now completes at 19:00, so the evening
  darkens over a longer stretch; dawn timing is unchanged.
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
- The same six head positions feed `StreetProps/LampLights`, which adds one
  shadowless warm OmniLight per lamp so the sidewalk and nearby props actually
  receive light (matching the cinematic `_street_lamp` look).
- The playtest roundabout does not use those blockout posts. `StreetLamps`
  finds each imported `Difusor de luminaria` and hangs a downward spotlight,
  a glowing bulb and an additive ground pool from it. It also copies that
  post onto the sidewalks so every post stands on the pavement, not on the
  carriageway, the grass lots or the hillside. A double-size straight post stands on the centre island, with the bulb on the
  tip instead of on a side arm, and a brighter beam that covers the island grass. The pools follow the day/night cycle: they switch on at 18:00 with a one-minute fade and stay off
  at noon. The compatibility renderer keeps 64 renderable lights so the extra
  posts do not push the interior lamps out of the budget.

## Day/night cycle

`GameClock.get_hour_float()` returns the continuous wall-clock hour in
`[0.0, 24.0)`. `session_flow.gd` finds the live profile (group
`vibeliving_visual_profile`) and calls `bind_clock(session.clock)` once the world
is mounted, so the cycle follows sleep, `time_scale` and the 04:00 lock without
a second clock.

`NightEmissive` (ART-012) lights shop signs and facade windows after dusk. `bind(facade)`
replaces the window panes (`Vidrios de fachada`, `Vidrios laterales`, the entrance glass)
and the sign materials (exact names: `Logo D2 · *`, `Logotipo blanco`; the frame material `Marcos y logotipo · Blanco` stays dark) under a facade with one shared
duplicate, and `emission` follows `StreetLampBank.night_weight(hour)`, so windows and
street lamps switch together. It writes the materials only when the weight changes, never
per frame. `model_playtest_map.gd` attaches one to D2, Ntronix, the house and both offices.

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

## Daily weather and sky quality

`SkyWeather` selects one of five daily weather arcs from the `GameClock` day and a
fixed seed salt. The same day reproduces its weather type, coverage targets,
transition windows, cloud tint and event timing. Two or three deterministic
coverage transitions take 8-15 real seconds each. Cloud wind uses a separate
10 Hz accumulator, so it continues to move when a preview pins the game hour.

| Weather | Signature event | Weather lighting |
|---|---|---|
| Clear | Sunrise sun pillar; shooting stars at night; aurora on some nights | Neutral daylight and low fog |
| Cirrus | 22 degree halo near noon; aurora on some nights | Slightly warm ambient and thin high cloud |
| Cumulus | Crepuscular rays at sunset | Warm cloud edges and soft bases |
| Overcast | Light break at sunset | Cool, dim ambient and denser fog |
| Storm | Lightning flashes from dusk to dawn | Blue ambient, darker cloud bases and higher fog |

### Night effects

`SkyWeather.EventType` ends with `AURORA` (7); new events are only ever appended
so stored or seeded values keep their meaning. Flashes, meteors and the aurora
run on `fx_time`, real seconds that advance only while one of them is active
(the shader never reads `TIME`), and are hashed from the day number without
touching the weather RNG.

- **Lightning** (storm, 18:00-06:00, strongest 20:00-04:00): every 5 s slot
  has an 80% chance of a burst of 2-4 pulses that decays in about 0.15 s each,
  so a flash reads as a 0.2-0.5 s flicker. The cloud deck lights from inside and
  60% of bursts carry a forked bolt at a seeded azimuth. `DayNightCycle` also
  adds `LIGHTNING_AMBIENT_ENERGY` to the ambient light and
  `LIGHTNING_MOON_ENERGY` to the moon so the ground flashes with the sky. A
  storm night is dark between flashes: the warm city glow is off for storms.
- **Shooting stars**: two independent channels (12 s and 18 s slots), one streak
  per slot, 0.5-1.2 s, with a bright head and a fading tail. About seven per
  minute during the `SHOOTING_STARS` event; other clear or cirrus nights keep
  35% of that rate.
- **Aurora**: 70% of clear and cirrus days have one, visible 19:00-06:00 (full
  20:30-04:30). Slowly folding curtains over a seeded arc of sky, green at the
  base through teal and violet to magenta, with vertical streaks and stars
  visible through it. It is additive and fades toward the horizon and zenith.

None of these draw in the radiance cubemap. Sky quality maps to `fx_quality`:
Low drops the bolt and the aurora's streak noise; Medium adds both; High adds
slow brightness patches; Epic adds a second streak layer.

The shared `DayNightCycle.set_sky_quality(level)` accepts levels 0-3 from the
session's `low`, `medium`, `high` and `epic` graphics presets. Low uses one cloud
layer and the analytic rays signature; Medium uses two layers and three ray
taps; High uses three layers and five taps; Epic adds detail noise and a sixth
tap. Weather type, palette and signature-event identity stay the same across
levels. The sky node does not read preferences directly.

The profile continues to own exactly one `WorldEnvironment`, `Sky`, sun and
moon. Clouds and events are skipped in the radiance cubemap pass; they do not
add a second environment, light, volumetric fog, glow, SSAO, SSR or SDFGI.
Weather also scales the existing ambient color/energy, fog color/density and
tonemap exposure so the same storm or golden-hour state reads indoors.

## Weather sky budget

The Godot 4.7.2 Compatibility benchmark ran on a GTX 1650 at 1920x1080 with
VSync off and the local Epic preset. Each side ran three interleaved 20-second
samples after a 6-second warmup. B is this weather branch; A is clean
`origin/dev` at `4c667b0`.

| Scene | p95 A, ms | p95 B, ms | Delta | B avg FPS | B 1% low FPS | B draw calls |
|---|---:|---:|---:|---:|---:|---:|
| Playground | 4.24 [4.22, 4.25] | 4.25 [4.22, 4.29] | +0.01 ms | 265.81 | 225.94 | 326.89 |
| Street | 3.46 [3.45, 3.47] | 3.47 [3.45, 3.58] | +0.01 ms | 343.95 | 268.02 | 592.24 |
| Sky-heavy playground | 4.79 [4.69, 4.79] | 5.06 [5.03, 5.25] | +0.27 ms | 236.30 | 189.90 | - |

The default locked views of the playground and the street show almost no sky
(0% and 0.4% of the frame), so their rows only prove the weather logic is free.
The sky-heavy row measures the cloud pass: the playground camera pitched 25
degrees up (58% sky), overcast at 91% coverage, Epic quality, day 8 at 18:00
(`--sky-day 8 --sky-hour 18 --sky-quality 3 --sky-position 0,1.6,11 --sky-pitch 25`).
Every view stays within the +0.8 ms p95 budget, and every B run exceeds 144
average FPS and 120 1% low FPS. A separate GPU monitor reached 99% utilization
during sampling, so these views are GPU-bound.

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
godot --headless --path . -s res://game/world/visuals/tests/test_sky_weather.gd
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
