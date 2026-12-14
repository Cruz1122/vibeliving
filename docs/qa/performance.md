# Gameplay performance acceptance

Use Godot 4.7.2 on an idle machine plugged into AC. Close other Godot instances and stop video playback. On a tiling compositor, float the benchmark window at the requested size. The tool exits with code 1 if the compositor changes the window size or the adapter check fails.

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

| Scenario | Metric | Before | After | Delta (after − before) |
| --- | --- | ---: | ---: | ---: |
| B1 | p50 frame time (ms) | | | |
| B1 | p95 frame time (ms) | | | |
| B1 | p99 frame time (ms) | | | |
| B1 | Draw calls/frame | | | |
| B5 GTX 1650 | Startup (ms) | | | |

## Release baseline

The coordinator will record three runs per scenario on an idle machine. The initial tooling checks run on a shared host, where concurrent work makes absolute frame and startup timings noisy.
