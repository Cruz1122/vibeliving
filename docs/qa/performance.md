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

### T-203 status

Not implemented in this lane: its acceptance (at most 2.0 ms p50 for `tools/perf_ab.gd hide:Hud` on B1) needs the T-200 benchmark and a screenshot comparison, both blocked by the host thermal limit, and the shared bar material needs a per-row sampler for the dopamine gradient that instance uniforms cannot carry.

### T-211 measurement status

Performance measurements are pending, blocked by host thermal limits. No benchmark was run for this PR. Capture the B1 frame time during the intro story and the ending (main 3D view off versus on) after the host is cleared for benchmarking. The disabled main 3D view and the stage update modes are covered by `tests/integration/test_cinematic_world_render.gd`.

## Release baseline

The coordinator will record three runs per scenario on an idle machine. The initial tooling checks run on a shared host, where concurrent work makes absolute frame and startup timings noisy.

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
