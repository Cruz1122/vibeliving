# Gameplay performance acceptance

Use Godot 4.7.2 on an idle machine plugged into AC. Close other Godot instances and stop video playback. On a tiling compositor, float the benchmark window at the requested size. Keep the window focused so gameplay stays active. The tool exits with code 1 if the compositor changes the window size or the adapter check fails.

Run from the repository root. Use the fixed benchmark data directory for every run so the shader cache can stay warm. A preset run resets the settings and saves in this directory. Run one benchmark process at a time.

## B1–B5 commands

Run the block three times, with `RUN=1`, `RUN=2`, and `RUN=3`. Keep the JSON from every run. The benchmark forces VSync off. The GTX 1650 uses `prime-run` and the integrated UHD 630 uses the default Mesa adapter. The adapter name check is case-insensitive.

```bash
export XDG_DATA_HOME="$HOME/.cache/vl-bench"
OUT=/tmp/vl-acceptance
RUN=1
mkdir -p "$OUT"
common=(--windowed --width 1920 --height 1080 --seconds 20 --warmup 5 --hour 12)

# B1 · Startup office, GTX 1650, high
prime-run godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
  --scene res://game/app/office_playtest.tscn --view office --preset high \
  --expect-adapter 'GTX 1650' "${common[@]}" --max-p95-ms 16.7 --out "$OUT/B1-$RUN.json"

# B2 · Street, GTX 1650, high
prime-run godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
  --scene res://game/app/model_playtest.tscn --view street --preset high \
  --expect-adapter 'GTX 1650' "${common[@]}" --out "$OUT/B2-$RUN.json"

# B3 · Startup office, UHD 630, auto
godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
  --scene res://game/app/office_playtest.tscn --view office --preset auto \
  --expect-adapter 'UHD Graphics' "${common[@]}" --max-p95-ms 33.3 --out "$OUT/B3-$RUN.json"

# B4 · Street, UHD 630, auto
godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
  --scene res://game/app/model_playtest.tscn --view street --preset auto \
  --expect-adapter 'UHD Graphics' "${common[@]}" --out "$OUT/B4-$RUN.json"

# B5 · Startup time from the same B1 and B3 launches
jq -r '[.adapter, .preset, .startup_ms] | @tsv' "$OUT/B1-$RUN.json" "$OUT/B3-$RUN.json"
```

Until T-204 provides adapter-based presets, `auto` uses the existing `low` preset. The report records the effective preset and scale. Use `--hour 22` in B2 and B4 for the night variants. The clock accepts hours during the in-game day, from 08:00 through 04:00.

The office p95 budgets are **16.7 ms** on the GTX 1650 and **33.3 ms** on the UHD 630. A budget miss preserves the JSON and exits with code 2. B5 records milliseconds from scene load through instantiation and the first frame. It uses the office runs for both adapters.

## Pull request evidence

Alternate the release head and the PR build in one session. Record the commit, Godot version, effective preset, and window and 3D render sizes on both sides. Keep the three JSON reports per scenario and report the median of each metric. Use `avg_draw_calls` for draw calls and record B5 separately for each adapter.

T-204 measurements are pending, blocked by host thermal limits. The required B1, B3 and B4 before/after runs have not been captured. Do not use the earlier 1-second exploratory runs as acceptance evidence. Run the matrix after the coordinator re-enables benchmarks.

| Scenario | Metric | Before | After | Delta (after − before) |
| --- | --- | ---: | ---: | ---: |
| B1 | p50 frame time (ms) | | | |
| B1 | p95 frame time (ms) | | | |
| B1 | p99 frame time (ms) | | | |
| B1 | Draw calls/frame | | | |
| B5 GTX 1650 | Startup (ms) | | | |

### T-206 measurement status

Performance measurements are pending, blocked by host thermal limits. No benchmark was run for this PR. Capture three interleaved runs per scenario after the host is cleared for benchmarking.

| Scenario | Before p95 | After p95 | Before draw calls | After draw calls | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| B1 | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| B2 | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |

### T-207 measurement status

Performance measurements are pending, blocked by host thermal limits. No benchmark or visual comparison was run for this PR.

| Scenario | Before p95 | After p95 | Before draw calls | After draw calls | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| B2 at 22:00 | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| B3 | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| B4 | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| B4 at 22:00 | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |

## Startup trace (T-210)

Boot the game with `--startup-trace` to print the elapsed time of the eight boot
subsystems, one per line, in milliseconds:

```bash
godot --headless --path . -s res://tests/integration/test_startup_trace.gd
# or a live run:
godot --path . -- --startup-trace
```

| Section | What it times |
| --- | --- |
| `scene_load` | `world_scene.instantiate()` (PackedScene load + instantiation) |
| `map_build` | `world_mount.add_child()` (the map's `_ready`: ground, canyon, shops, offices, meadow, grass) |
| `static_batching` | `StaticMeshBatcher.batch(...)` and the interior sub-batches |
| `waste_station` | mounting the WasteStation screen (its five cartridges build on first session start since T-233) |
| `title_menu` | mounting the title (incl. its embedded OptionsMenu) |
| `options_menu` | mounting the pause menu (incl. its embedded OptionsMenu) |
| `avatar_dressing` | mannequin build/dress of the shop clerks and pedestrians |
| `first_frame` | boot start to the first frame |

While the loading screen is up, the world is built over several frames
(`game/core/build_pacer.gd`), so `map_build` and `static_batching` then include
the frames drawn in between. Without it the same code builds in a single call.

Headless, warm-cache reference from this worktree (informative only; the
acceptance numbers are the B5 runs below): `map_build` 2.94 s, `static_batching`
0.46 s, `avatar_dressing` 0.38 s, `waste_station` 0.19 s, `title_menu` 0.17 s,
`options_menu` 0.14 s, `first_frame` 4.98 s. On the target laptop the audit
(P01-003) measured scene load ~4.2-4.4 s and instantiate+_ready ~5.6-6.4 s.

### T-210 measurement status

B5 runs on the GTX 1650 and UHD 630 are pending, blocked by host thermal limits.
Record the top five sections per adapter with `--startup-trace` after the
coordinator re-enables benchmarks, then fill this table.

| Scenario | Top 5 sections (ms) | Status |
| --- | --- | --- |
| B5 GTX 1650 | Pending | pending, blocked by host thermal limits |
| B5 UHD 630 | Pending | pending, blocked by host thermal limits |

### T-233 lazy startup (informative, headless, one host session)

Targets come from the T-210 trace top 5 (`map_build`, `static_batching`,
`avatar_dressing`, `waste_station`, `title_menu`). `options_menu` ranked sixth in
every run, so the pause OptionsMenu stays eager. The WasteStation cartridges build
on the first session start, and their five scripts load on first open instead of at
boot. Furniture and mission models load on the loader thread while the world builds
(`ModelWarmup`; the headless dummy renderer loads them synchronously at the end of
`_begin_play`, because its mesh storage is not safe against loader-thread mesh creation).

Method: `godot --headless --path . -s res://tests/integration/test_startup_trace.gd -- --startup-trace`
for the trace, a one-off script that times `load()` of `waste_station_screen.tscn` in a cold
process, and the `[lazy-startup] first_open` line of `tests/integration/test_lazy_startup.gd`.
The numbers move about 10 % between runs while other workers share the host.
The requirement (T-233) is a first open within 250 ms; `test_lazy_startup.gd` asserts it
(`FIRST_OPEN_BUDGET_MS = 250`) on the headless host. Re-measuring on the target laptop
is pending, blocked by host thermal limits.

| Metric | Before (T-210 head) | After | Delta |
| --- | ---: | ---: | ---: |
| `waste_station` section (ms) | 171.7 | 146.4 | -25 |
| Scene load of the WasteStation screen (ms) | 315.7 | 119.2 | -196 |
| First open of a cartridge (ms) | built at boot | 58.5 | within the 250 ms requirement (headless) |

Measured and left alone: `_mask_body` runs seven times at boot for seven different
looks (8 ms in total, so a per-look cache saves nothing at boot), the meadow forest
build takes about 140 ms and the drink coolers 11 ms (both under the 150 ms bar for a
top-5 entry on their own). B5 `startup_ms` on the target laptop is pending, blocked by
host thermal limits.

### T-214 creator preview (informative, headless)

The character creator renders the live house through the world's `World3D`, so the
preview camera also drew the whole city. The map now puts everything outside the
player's house (`House` and the furniture the player placed in it excepted) on
`RenderLayers.CITY` (bit 18) before the static batch, which keeps each mesh's layers
on its batches. `use_live_room()` drops that bit from the preview camera's cull mask;
every other camera keeps the full mask.

Evidence: `tests/integration/test_creator_home_room.gd` prints, for a fresh playtest
world, 877 meshes hidden from the preview and 59 house meshes (69 with the wardrobe
open) still drawn. Draw calls and p95 of the creator screen
(`model_playtest --view spawn`) before/after are pending, blocked by host thermal limits.

| Scenario | Before p95 | After p95 | Before draw calls | After draw calls | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| Creator preview (`--view spawn`) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |

### T-209 measurement status

Performance measurements are pending, blocked by host thermal limits. No benchmark was run for this PR.

| Scenario | Before color batches | After color batches | Before draw calls | After draw calls | Before p95 | After p95 | Status |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| B1 | Pending | Pending | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| B2 | Pending | Pending | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |

### T-202 measurement status

Performance measurements are pending, blocked by host thermal limits. No benchmark was run for this PR. The expected gain is about 2 to 2.7 ms p50 on the GTX 1650; capture three interleaved runs per scenario after the host is cleared for benchmarking. Redraw counts are covered by `test_hud_quick_shapes.gd` and `test_hud_bars.gd` (no draws over 30 idle frames).

| Scenario | Before p50 | After p50 | Before p95 | After p95 | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| B1 | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| B2 | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |

### T-211 measurement status

Performance measurements are pending, blocked by host thermal limits. No benchmark was run for this PR. Capture the B1 frame time during the intro story and the ending (main 3D view off versus on) after the host is cleared for benchmarking. The disabled main 3D view and the stage update modes are covered by `tests/integration/test_cinematic_world_render.gd`.

### T-208 measurement status

UHD 630 per-pixel floor A/B toggles (`sky quality`, `reflected_light_source`, `adjustment_enabled`, `tonemap`, `fog`) and B3/B4 before/after runs are pending, blocked by host thermal limits. Deterministic tests in `game/world/visuals/tests/test_visual_profile.gd` verify that `reflected_light_source` stays `REFLECTION_SOURCE_DISABLED`, the default sky matches medium cost, and the integrated-GPU `low` preset applies `SKY_QUALITY_LOW` (1 cloud layer, 0 god-ray taps) with the `0.67` render-scale floor. Run these exact commands during the coordinator benchmark window:

```bash
export XDG_DATA_HOME="$HOME/.cache/vl-bench"
OUT=/tmp/vl-t208
mkdir -p "$OUT"
# B3 & B4 on UHD 630 (3 interleaved runs each, RUN=1..3, before and after)
for RUN in 1 2 3; do
  godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
    --scene res://game/app/office_playtest.tscn --view office --preset auto \
    --expect-adapter 'UHD Graphics' --windowed --width 1920 --height 1080 \
    --seconds 20 --warmup 5 --hour 12 --max-p95-ms 33.3 --out "$OUT/B3-$RUN.json"
  godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
    --scene res://game/app/model_playtest.tscn --view street --preset auto \
    --expect-adapter 'UHD Graphics' --windowed --width 1920 --height 1080 \
    --seconds 20 --warmup 5 --hour 12 --out "$OUT/B4-$RUN.json"
done
# Empty-frame floor isolation on UHD 630 (hide world/canvas/subviewports and compare preset:low / rscale:0.5)
godot --windowed --path . -s res://tools/perf_ab.gd -- --windowed --view street \
  --preset auto --expect-adapter 'UHD Graphics' --width 1920 --height 1080 --hour 12 \
  --condition hide:WorldMount --condition hide:PresentationMount/Hud --condition vp \
  --condition preset:low --condition rscale:0.5 --out "$OUT/t208-uhd630-ab.json"
```

| Scenario | Before p95 | After p95 | Before draw calls | After draw calls | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| B3 (UHD 630, office, auto) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| B4 (UHD 630, street, auto) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| UHD 630 empty-frame floor (environment/sky A/B) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |

### T-205 measurement status

Shadow-pass draw-call counts and B1/B2/B3 before/after benchmarks (plus noon/18:00 office and street visual comparison) are pending, blocked by host thermal limits. Deterministic tests in `game/world/tests/test_shadow_casters.gd` and `game/world/tests/test_meadow_forest.gd` prove 0 shadow casters in D2/Ntronix/House interiors and placed furniture, far forest cells disabled beyond `60 m`, and explicit 2048 default + per-preset directional/positional shadow atlas sizes. Run these exact commands during the coordinator benchmark window:

```bash
export XDG_DATA_HOME="$HOME/.cache/vl-bench"
OUT=/tmp/vl-t205
mkdir -p "$OUT"
# B1, B2 (GTX 1650, high) and B3 (UHD 630, auto) — 3 interleaved runs each, before and after
for RUN in 1 2 3; do
  prime-run godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
    --scene res://game/app/office_playtest.tscn --view office --preset high \
    --expect-adapter 'GTX 1650' --windowed --width 1920 --height 1080 \
    --seconds 20 --warmup 5 --hour 12 --max-p95-ms 16.7 --out "$OUT/B1-$RUN.json"
  prime-run godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
    --scene res://game/app/model_playtest.tscn --view street --preset high \
    --expect-adapter 'GTX 1650' --windowed --width 1920 --height 1080 \
    --seconds 20 --warmup 5 --hour 12 --out "$OUT/B2-$RUN.json"
  godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
    --scene res://game/app/office_playtest.tscn --view office --preset auto \
    --expect-adapter 'UHD Graphics' --windowed --width 1920 --height 1080 \
    --seconds 20 --warmup 5 --hour 12 --max-p95-ms 33.3 --out "$OUT/B3-$RUN.json"
done
# Shadow-pass delta on GTX 1650 (office and street)
prime-run godot --windowed --path . -s res://tools/perf_ab.gd -- --windowed --view office \
  --preset high --expect-adapter 'GTX 1650' --width 1920 --height 1080 --hour 12 \
  --condition shadows --out "$OUT/t205-office-shadows-ab.json"
prime-run godot --windowed --path . -s res://tools/perf_ab.gd -- --windowed --view street \
  --preset high --expect-adapter 'GTX 1650' --width 1920 --height 1080 --hour 12 \
  --condition shadows --out "$OUT/t205-street-shadows-ab.json"
```

| Scenario | Before p95 | After p95 | Before draw calls | After draw calls | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| B1 (GTX 1650, office, high) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| B2 (GTX 1650, street, high) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| B3 (UHD 630, office, auto) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| Shadow A/B delta (office & street) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |

### T-221 measurement status

B2 day (`--hour 12`) and B2 night (`--hour 22`) before/after runs plus the 60 s 5 Hz aim shadow-shimmer capture are pending, blocked by host thermal limits. Deterministic tests in `game/world/visuals/tests/test_street_lamps.gd` and `game/world/visuals/tests/test_day_night_cycle.gd` verify 0 lamp render-state writes while night weight is unchanged, 0 colour/environment rewrites while game hour moves less than `1/240` h, and `>= 5 Hz` sun/moon aim cadence. Run these exact commands during the coordinator benchmark window:

```bash
export XDG_DATA_HOME="$HOME/.cache/vl-bench"
OUT=/tmp/vl-t221
mkdir -p "$OUT"
# B2 day (--hour 12) and B2 night (--hour 22), 3 interleaved runs each, before and after
for RUN in 1 2 3; do
  prime-run godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
    --scene res://game/app/model_playtest.tscn --view street --preset high \
    --expect-adapter 'GTX 1650' --windowed --width 1920 --height 1080 \
    --seconds 20 --warmup 5 --hour 12 --out "$OUT/B2-day-$RUN.json"
  prime-run godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
    --scene res://game/app/model_playtest.tscn --view street --preset high \
    --expect-adapter 'GTX 1650' --windowed --width 1920 --height 1080 \
    --seconds 20 --warmup 5 --hour 22 --out "$OUT/B2-night-$RUN.json"
done
```

| Scenario | Before p95 | After p95 | Before draw calls | After draw calls | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| B2 day (GTX 1650, street, `--hour 12`) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| B2 night (GTX 1650, street, `--hour 22`) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| 60 s 5 Hz shadow-shimmer visual capture | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |

### T-223 measurement status

B2 (GTX 1650) and B4 (UHD 630) before/after runs and grass-hide A/B isolation (`hide:WorldMount/ModelPlaytestMap/GrassField`, `hide:WorldMount/ModelPlaytestMap/CanyonRim/CanyonGrass`) are pending, blocked by host thermal limits. Deterministic tests in `game/world/visuals/tests/test_grass_field.gd` verify that `GrassField.build()` splits tufts into 28 m chunked `MultiMeshInstance3D` cells (`chunk_count > 1`) with `visibility_range_end > 0`, `cast_shadow == OFF`, shared mesh/material, and identical blade density. Run these exact commands during the coordinator benchmark window:

```bash
export XDG_DATA_HOME="$HOME/.cache/vl-bench"
OUT=/tmp/vl-t223
mkdir -p "$OUT"
# B2 (GTX 1650) and B4 (UHD 630), 3 interleaved runs each, before and after
for RUN in 1 2 3; do
  prime-run godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
    --scene res://game/app/model_playtest.tscn --view street --preset high \
    --expect-adapter 'GTX 1650' --windowed --width 1920 --height 1080 \
    --seconds 20 --warmup 5 --hour 12 --out "$OUT/B2-$RUN.json"
  godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
    --scene res://game/app/model_playtest.tscn --view street --preset auto \
    --expect-adapter 'UHD Graphics' --windowed --width 1920 --height 1080 \
    --seconds 20 --warmup 5 --hour 12 --out "$OUT/B4-$RUN.json"
done
# Grass A/B delta on GTX 1650 and UHD 630
prime-run godot --windowed --path . -s res://tools/perf_ab.gd -- --windowed --view street \
  --preset high --expect-adapter 'GTX 1650' --width 1920 --height 1080 --hour 12 \
  --condition hide:WorldMount/ModelPlaytestMap/GrassField \
  --condition hide:WorldMount/ModelPlaytestMap/CanyonRim/CanyonGrass \
  --out "$OUT/t223-gtx1650-grass-ab.json"
godot --windowed --path . -s res://tools/perf_ab.gd -- --windowed --view street \
  --preset auto --expect-adapter 'UHD Graphics' --width 1920 --height 1080 --hour 12 \
  --condition hide:WorldMount/ModelPlaytestMap/GrassField \
  --condition hide:WorldMount/ModelPlaytestMap/CanyonRim/CanyonGrass \
  --out "$OUT/t223-uhd630-grass-ab.json"
```

| Scenario | Before p95 | After p95 | Before draw calls | After draw calls | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| B2 (GTX 1650, street, high) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| B4 (UHD 630, street, auto) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| Grass hide A/B delta (B2 & B4) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |

### T-203 measurement status

HUD static canvas A/B deltas (`hide:PresentationMount/Hud`, `hide:PresentationMount/Hud/Margin`, `hide:PresentationMount/Hud/QuickAccess`) and B1/B2 before/after runs (plus visual screenshot comparison of the quick-access frames, balance pill, and bars) are pending, blocked by host thermal limits. Deterministic tests in `game/presentation/hud/tests/test_hud_bars.gd` and `game/presentation/hud/tests/test_hud_quick_shapes.gd` prove all 4 HUD bar rows share one `ShaderMaterial` resource (carrying the dopamine `fill_gradient` sampler) with packed per-row `instance uniform`s, idle bar icons emit 0 redraws across 10 frames, settled quick-access and balance figures emit 0 `draw_polyline` calls and 0 geometry rebuilds across 20 frames, and spinning quick shapes turn without redraws (0 redraws on the spinning hexagon and selected circle over 20 frames, and on the spinning shape in `reduce_motion` over 12 frames). Run these exact commands during the coordinator benchmark window:

```bash
export XDG_DATA_HOME="$HOME/.cache/vl-bench"
OUT=/tmp/vl-t203
mkdir -p "$OUT"
# B1 & B2 on GTX 1650 (3 interleaved runs each, before and after)
for RUN in 1 2 3; do
  prime-run godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
    --scene res://game/app/office_playtest.tscn --view office --preset high \
    --expect-adapter 'GTX 1650' --windowed --width 1920 --height 1080 \
    --seconds 20 --warmup 5 --hour 12 --max-p95-ms 16.7 --out "$OUT/B1-$RUN.json"
  prime-run godot --windowed --path . -s res://tools/benchmark_fps.gd -- \
    --scene res://game/app/model_playtest.tscn --view street --preset high \
    --expect-adapter 'GTX 1650' --windowed --width 1920 --height 1080 \
    --seconds 20 --warmup 5 --hour 12 --out "$OUT/B2-$RUN.json"
done
# HUD hide A/B deltas on GTX 1650 (target <= 2.0 ms/frame p50 hide:Hud delta on B1)
prime-run godot --windowed --path . -s res://tools/perf_ab.gd -- --windowed --view office \
  --preset high --expect-adapter 'GTX 1650' --width 1920 --height 1080 --hour 12 \
  --condition hide:PresentationMount/Hud \
  --condition hide:PresentationMount/Hud/Margin \
  --condition hide:PresentationMount/Hud/QuickAccess \
  --out "$OUT/t203-gtx1650-hud-ab.json"
```

| Scenario | Before p95 / p50 delta | After p95 / p50 delta | Before draw calls | After draw calls | Status |
| --- | ---: | ---: | ---: | ---: | --- |
| B1 (GTX 1650, office, high) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| B2 (GTX 1650, street, high) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| `perf_ab.gd` `hide:PresentationMount/Hud` (B1, budget <= 2.0 ms p50) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |
| `perf_ab.gd` `hide:PresentationMount/Hud/Margin` & `QuickAccess` (B1) | Pending | Pending | Pending | Pending | pending, blocked by host thermal limits |

### T-215, T-216, T-220 and T-224 measurement status

Performance measurements are pending, blocked by host thermal limits. No benchmark was run for these changes. Each change is covered by a call-count test instead: `test_mission_evaluate_rate.gd` (T-215), `test_session_polling.gd` (T-216), `test_team_changed_rate.gd` and `test_chat_apps.gd` (T-220), and `test_pause_open_cost.gd` (T-224).

| Task | Scenario | Before p95 | After p95 | Other metric | Status |
| --- | --- | ---: | ---: | --- | --- |
| T-215 | B2 | Pending | Pending | | pending, blocked by host thermal limits |
| T-216 | B1, office view with 1 seated employee | Pending | Pending | | pending, blocked by host thermal limits |
| T-220 | B1, 1 and 6 employees | Pending | Pending | p99 and spikes per game minute: pending | pending, blocked by host thermal limits |
| T-224 | B1 paused | Pending | Pending | | pending, blocked by host thermal limits |

These optional items depend on a measurement and were not changed:

- T-216: the sun glare ray at 10 Hz (A12-005). The ray runs only outdoors, so it does not affect the office view that C-1 targets. Its test also requires a wall to hide the glare in one update.
- T-216: `own_world_3d = false` for device viewports and portraits (A23-004).
- T-216: coalescing shop relabels on `balance_changed` (A01-024). `test_stage_shop_labels.gd` and `test_main_title_startup.gd` read the labels in the same frame as the balance change, so the relabel stays synchronous.
- T-224: a world snapshot or fewer blur taps while paused (A31-018).

## Release baseline

Recorded on 2026-12-15 on `release/1.1-hardening` at `1833198f`, Godot 4.7.2 (Compatibility), 1920x1080 windowed, `--hour 12`, 20 s per run after 5 s warm-up. Three runs per scenario on an idle machine, with no other Godot instance running. The maximum per-core CPU frequency was logged every second and stayed between 3.4 and 4.4 GHz for the whole matrix. Values are medians of three runs.

| Scenario | Adapter | Preset (3D size) | p50 (ms) | p95 (ms) | p99 (ms) | Draw calls/frame | Budget | Result |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| B1 office | GTX 1650 | high (1920x1080) | 4.82 | 6.04 | 6.62 | 904 | p95 ≤ 16.7 | Pass |
| B2 street | GTX 1650 | high (1920x1080) | 4.59 | 5.72 | 6.44 | 730 | — | — |
| B3 office | UHD 630 | auto = low (1286x723) | 20.36 | 22.23 | 24.61 | 731 | p95 ≤ 33.3 | Pass |
| B4 street | UHD 630 | auto = low (1286x723) | 20.99 | 22.33 | 24.96 | 621 | — | — |
| B5 startup | GTX 1650 / UHD 630 | — | 8942 / 10700 ms | | | | — | — |

T-231 (performance acceptance gate) passes on both adapters.

### Host CPU clamp

The same matrix on `ad6d199c` earlier the same day missed both budgets: B1 p95 26.3 ms, B3 p95 51.2 ms, with UHD frames up to 247 ms. During those runs the laptop firmware clamped every CPU core to about 800 MHz while rendering. The CPU was at about 59 °C, the original 150 W charger was connected, and `thermal_throttle/package_throttle_total_time_ms` had accumulated about 4.3 h since boot. The renderer is CPU and driver bound, as `rscale:0.5` changed nothing, so the clamp roughly quadruples frame time. O3b (#484) could not reproduce any frame over 50 ms without the clamp. Before trusting a run, log the maximum per-core frequency (`sort -n /sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq | tail -1`). Discard runs where every core sits near 800 MHz.

The optimization round between the two matrices merged #482 (HUD glass and icon medallions in single canvas meshes, 954 → 919 draw calls) and #483 (shorter, shadowless, distance-faded local lights, other office floors' lights hidden, lamp pools in two MultiMeshes, office 919 → 904 and street 783 → 730 draw calls). Remaining measured consumers on the GTX 1650 office view are the HUD (−3.0 ms p50, 120 draw calls when hidden) and the directional sun and its shadows (−1.7 ms, 173 draw calls).

## Run or compare the matrix

```bash
python3 tools/perf_matrix.py --set acceptance --runs 3 --out /tmp/vl-after
python3 tools/perf_matrix.py --diff /tmp/vl-before /tmp/vl-after
```

Use a fresh output directory for each build. The runner executes B1–B4 in rounds and reads B5 startup times from B1 and B3. It keeps one JSON report and log per run. Exit code 2 means at least one office run missed its p95 budget. The summary still includes every completed run. For interleaved before/after evidence, alternate the individual commands above and keep their `B1-1.json` through `B4-3.json` names so `--diff` can read them.

Use a compositor rule that floats each benchmark window when running the matrix on a tiling desktop. The default resolution and timing are the acceptance settings. For a tooling check, use `--runs 1 --width 1280 --height 720 --seconds 1 --warmup 1` with a separate output directory.

## Attribute frame cost with interleaved conditions

```bash
XDG_DATA_HOME="$HOME/.cache/vl-bench" prime-run godot --windowed --path . \
  -s res://tools/perf_ab.gd -- --windowed --view office --preset high \
  --expect-adapter 'GTX 1650' --width 1920 --height 1080 --hour 12 \
  --condition hide:PresentationMount/Hud --condition shadows --out /tmp/vl-ab.json
```

Repeat `--condition` to test more conditions. The available conditions are `hide:NODE_PATH` relative to the scene, `script:PATH_SUBSTRING` to stop process and physics callbacks, `shadows`, `lights` or `lights:LIGHT_CLASS`, `vp` or `vp:PATH_SUBSTRING` to stop SubViewport updates, `rscale:0.5`, and `preset:low` (or another named preset). The preset condition applies the graphics settings in memory.

Each condition gets an adjacent baseline block. The runner alternates block order across cycles and restores the changed properties after each condition. `--cycles` defaults to 6, `--block` to 0.4 seconds, and `--settle-frames` to 4. A `noop` pair runs in every cycle as a noise control. The JSON includes every pair, the median of the paired p50 deltas, and node processing time measured between two ordered `_process` callbacks. A negative delta means the condition took less time. Treat effects comparable to the `noop` delta as inconclusive.

## P-31 optimization round

### O1: HUD canvas layers

Attribution and post-change capture use `perf_ab.gd` with interleaved `noop` blocks, Godot 4.7.2, GL Compatibility, GTX 1650, office noon view, high preset, and 1920×1080. The first four-cycle capture attributed 77 draw calls to `PresentationMount/Hud/Margin/Rows`, 56 to `QuickAccess`, and 8 to `Reticle`; the status notice and employee panel scenes start hidden. The measured target was to reduce repeated canvas submissions while keeping the HUD visible and visually equivalent.

The settled quick-access glass layers and the bar-icon glass badges now combine into one vertex-colored `ArrayMesh` surface per item. Morphing quick-access figures keep their existing transient draw path. The sheen remains fixed while the glass spins. Existing preview viewports continue to render on change and update only for the selected model's bounded spin steps.

| Capture | HUD visible draw calls | Hide HUD draw calls | Hide HUD p50 delta | Noop p50 delta |
| --- | ---: | ---: | ---: | ---: |
| Before, supplied release measurement | 954 | 799 | -3.7 ms | +0.3 ms |
| O1, six interleaved pairs | 919 | 799 | -5.76 ms (range -10.35 to -3.99) | +1.24 ms |

O1 removes 35 draw calls per frame from the visible HUD in this view. In the O1 child attribution capture, hiding `Margin/Rows` reduced 919 to 862 draw calls with a median p50 delta of -4.20 ms; hiding `QuickAccess` reduced 919 to 875 calls with a median delta of -1.36 ms. Paired frame-time deltas are noisy on this host; all six hide-HUD pairs were negative, while the noop median was +1.24 ms. Treat draw-call reduction as the primary result and the frame-time delta as indicative. The original and post-change JSON are `/tmp/o1-hud-attribution-core.json` and `/tmp/o1-hud-post-total-ab.json` on the measurement host.

Regression checks assert one settled mesh surface per quick-access glass and per bar icon badge. `test_hud_quick_shapes.gd` and `test_hud_bars.gd` also retain their idle redraw checks, and `test_quick_slot_previews.gd` covers viewport update cadence.

### O2: World lights and street lamp pools

The office map contains 4 Startup and 9 Enterprise room `OmniLight3D` nodes, one house ceiling light, 3 D2 lights, and 6 Ntronix lights. The roundabout adds 34 `SpotLight3D` nodes, with at most 6 enabled by the street lamp budget. The visual profile owns the Sun and Moon directionals. Monitor and window glows use emissive materials. The blockout street lamps live under `StreetProps`, which `model_playtest_map.gd` removes before the playtest scene runs.

The office room lights now use a 5.5 m range, no shadows, and distance fade. While the player occupies an office floor, lights on other floors stay hidden. Shop and checkout lights use shorter ranges and distance fade. Street spot ranges are 10 m, with a 12 m center spot. Their bulbs and ground pools remain lit at night. The pools now use two `MultiMeshInstance3D` draw instances, one for 33 street lamps and one for the center lamp.

Before and after attribution used five interleaved `perf_ab.gd` pairs per condition, 0.4 s blocks, Godot 4.7.2, GL Compatibility, GTX 1650, 1920×1080, high preset. Office ran at noon. Street ran at 22:00. Draw calls are the primary result because paired frame times varied widely and the host is thermally constrained.

| View and condition | Before default / condition calls | After default / condition calls | Median p50 delta before / after |
| --- | ---: | ---: | ---: |
| Office, `lights:OmniLight3D` | 954 / 954 | 904 / 904 | -1.722 / +1.300 ms |
| Office, `lights:DirectionalLight3D` | 954 / 781 | 904 / 731 | -1.420 / -1.714 ms |
| Office, hide Startup room lights | 954 / 954 | 904 / 904 | -0.441 / -1.038 ms |
| Office, hide Enterprise room lights | 954 / 954 | 904 / 904 | +0.758 / -0.538 ms |
| Street, `lights:SpotLight3D` | 808 / 808 | 790 / 790 | -4.225 / +0.027 ms |
| Street, `hide:WorldMount/ModelPlaytestMap/StreetLamps` | 808 / 788 | 790 / 788 | -1.245 / -0.580 ms |

The office conditions show no draw-call change from positional lights or hiding either room-light group in this camera view. Directional lights and their shadows account for the 173-call drop within both interleaved captures; this change leaves preset-controlled directional shadows intact. The default office capture varied from 954 calls before to 904 after, so the 50-call cross-capture change is not attributed to O2. On the street, visible draw calls fell by 18, from 808 to 790. Hiding the lamp bank now removes 2 calls instead of 20. The street lamp pools account for the measured call reduction.

Frame-time deltas are inconclusive. The office `noop` paired deltas ranged from -13.85 to +27.95 ms before and -0.68 to +1.69 ms after. Street `noop` deltas ranged from -11.15 to +7.21 ms before and -0.89 to +0.62 ms after. Treat the p50 deltas above as attribution only, not as a measured speedup.

The captures are `/tmp/o2-office-before.json`, `/tmp/o2-office-final.json`, `/tmp/o2-street-before.json`, and `/tmp/o2-street-after.json` on the measurement host. `test_light_budget.gd` checks office room counts, shadow flags, distance fade, and floor culling. `test_street_lamps.gd` checks local spot ranges, night brightness, fade settings, and the two pooled draw instances.

### O3b: long-frame hitch follow-up

The reported UHD 630 and GTX 1650 hitches did not reproduce in this single-user measurement session. I captured three alternating 20-second office traces per adapter at 1920×1080 and noon. The GTX 1650 used the `high` preset. The UHD 630 used `auto`, which resolved to `low`. Each trace kept draw calls constant. None had a frame over 50 ms. The UHD 630 had one frame over 33.3 ms across all three traces.

| Adapter | p50 ms, median and range | p95 ms, median and range | p99 ms, median and range | Max ms, median and range | Frames over 50 ms | Draw calls per frame |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| GTX 1650 | 4.87 (4.84 to 4.96) | 6.17 (6.07 to 6.23) | 7.14 (6.70 to 7.39) | 19.33 (11.21 to 31.79) | 0 of 11,825 | 904 |
| UHD 630 | 20.40 (20.12 to 20.64) | 23.18 (22.79 to 23.33) | 24.68 (24.21 to 26.77) | 29.41 (26.47 to 48.13) | 0 of 2,993 | 731 |

The logger sampled the highest `scaling_cur_freq` across CPU cores once per second while each benchmark ran. The observed sample range was 2.88 to 4.30 GHz with the GTX 1650 and 3.40 to 4.40 GHz with the UHD 630. The samples did not show the reported ~800 MHz clamp. These runs rule out a sustained clamp during this session. They do not prove what caused the earlier hitches, which were recorded while other Godot jobs were active.

Twelve-cycle `perf_ab.gd` runs compared the listed conditions with adjacent baseline blocks. Each run used 0.4-second blocks. Values below are median paired p50 deltas. A negative delta means the condition took less time. The `noop` delta is the noise control for that run.

| UHD 630 condition | Targets | Median p50 delta | Noop p50 delta | Draw calls, baseline to condition |
| --- | ---: | ---: | ---: | ---: |
| `script:day_night_cycle.gd` | 1 | +0.10 ms | +0.07 ms | 731 to 731 |
| `script:audio_director.gd` | 1 | +0.34 ms | +0.07 ms | 731 to 731 |
| `vp` | 16 | +0.08 ms | +0.07 ms | 731 to 731 |
| `script:session_flow.gd` | 1 | -0.28 ms | +0.07 ms | 731 to 731 |
| `script:mannequin_pedestrian.gd` | 4 | +0.27 ms | -0.10 ms | 731 to 731 |
| `script:office_worker.gd` | 1 | -0.02 ms | -0.01 ms | 731 to 731 |
| `script:phone.gd` | 1 | -0.02 ms | -0.15 ms | 731 to 731 |
| `script:hud_event_notice.gd` | 1 | +0.27 ms | -0.15 ms | 731 to 731 |
| `script:waste_station_screen.gd` | 1 | -0.04 ms | -0.15 ms | 731 to 731 |
| `hide:PresentationMount/Hud` | 1 | -3.04 ms | +0.07 ms | 731 to 611 |

The script and viewport deltas were within the run's noop variation. Hiding the HUD reduced its draw submissions by 120 and lowered p50, which matches its steady rendering cost. It did not isolate a long-frame hitch. The harness records p50 per block, so these A/B runs cannot attribute p95 or p99 spikes that were absent from the baseline traces.

The `client_visits.gd` and `model_warmup.gd` helpers extend `RefCounted`, so `perf_ab.gd` cannot disable them with `script:`. The test pins the clock at noon and disables clock processing. It does not trigger day changes or autosaves. These event paths remain unmeasured.

No game change is supported by this evidence. The earlier reports are consistent with host contention because the current single-user session did not reproduce them, but the cause remains inconclusive. The six benchmark JSON files, six frame CSV files, CPU-frequency log, and `perf_ab` JSON reports are in `/tmp/o3b-hitches` on the measurement host.
