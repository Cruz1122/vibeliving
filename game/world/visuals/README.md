# World visuals

The shared look for the 3D world. One profile scene owns the sky, ambient light,
tonemap, environment adjustments and the shadow-casting sun, so every mounted
world gets the same palette.

## Files

| File | What it does |
|---|---|
| `vibeliving_visual_profile.tscn` | WorldEnvironment (sky, ACES, adjustments, fog) + shadow-casting sun. Instance it once per active scene tree. |
| `visual_profile.gd` | Keeps the profile a singleton: a duplicate instance frees itself so the tree never has two WorldEnvironments or two suns. |
| `blob_shadow.gdshader` | Soft unshaded contact blob for props whose real shadow costs more than it reads. |
| `emissive_halo.gdshader` | Additive camera-facing halo for the lamp heads. Emissive accent without a glow pass. |
| `positioned_multimesh.gd` | Fills a MultiMesh from world-space positions. Used by the street lamp blobs and halos (one draw call each). |
| `tests/test_visual_profile.gd` | Headless structure, budget-guard and singleton checks. |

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

- Golden-hour `ProceduralSkyMaterial`, ACES tonemap at exposure `0.86`, and
  adjustments `+8%` contrast, `+30%` saturation.
- Neutral-cool ambient so shadowed sides keep a blue cast, warm sun `1.25` with
  `shadow_opacity 0.9`.
- Sun: `directional_shadow_mode = 1` (two splits), `max_distance = 40 m`,
  `split_1 = 0.2`. Shadow casters fall roughly from 1141 to 1086 draw calls on
  the benchmark versus the old four-split, 100 m setup.
- Six lamp heads share one additive halo batch and one contact-blob batch; each
  batch is a single draw call. Both live under `StreetProps`, so the model
  playtest map that removes the street props removes them with the props.

## Using it

Instance `vibeliving_visual_profile.tscn` in the scene that owns the world (the
street does it). Wrapper scenes may instance it too: the first instance stays and
any later one frees itself in `_ready()`. Do not add a second WorldEnvironment or
sun by hand.

## Verification

```sh
godot --headless --path . -s res://game/world/visuals/tests/test_visual_profile.gd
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
