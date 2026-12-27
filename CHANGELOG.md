# Changelog

## v0.3.0
- **8-Module Architecture & P0/P1/P2 Performance Refactoring (synced from BF4 Kill Feedback `v1.3.0`, commit `a39dd1b`)**:
  - Split monolith `src/main.lua` into 8 focused modules under `src/`:
    - `src/core/state.lua` (`29/200` locals): `CFG`, `ST` (incl. `kf_*` and `glow_*`), `UI`, `PAT` (incl. `ribbon_mosaic`), 2-gen flip caches (`make_flip_cache`/`fc_get`/`fc_set`/`fc_clear`), ring buffers, `eid_key`, and shared host/language helpers.
    - `src/data/catalog.lua` (`9/200` locals): static localization, weapon, ammo fingerprint, enemy, and source hash tables (incl. `helldiver`).
    - `src/audio/sfx_bank.lua` (`0/200` locals): ~1.05 MB MS-ADPCM payload bank, lazy-required in `UTIL.drive_audio()` and immediately released (`package.loaded[...] = nil`) after Stage 2 upload (and after audio host restart recovery).
    - `src/sim/telemetry.lua` (`21/200` locals): single-pass `JSON_ESC`, shared `HL_SER_BUF`, and in-place `hl.buf` clearing.
    - `src/sim/attribution.lua` (`82/200` locals): flip-cached lookups, double-buffered `live_buf_a`/`live_buf_b`, adaptive `poll_stratagems()`, `on_strike` immediate wakeup, BF3 `push_killfeed` / `kf_lines` sync, and exported `UTIL.RIBBON_DEFS`.
    - `src/ui/renderer.lua` (`29/200` locals): `utf8_offsets` + O(1) `s_sub`, 2-level `CACHE.measure[sz][str]` flip cache, smooth persistent elliptical blue glow, zero-glow bottom kill banner, 4-stage mosaic ribbons, fade-in/out 4-color stratagem ready, DLSS/high-res aim scaling, and zero-allocation dirty-flag rendering (`begin=0` / `text=0` during static hold).
    - `src/ui/options.lua` (`17/200` locals): `_last_opt_vals` no-op guard so unchanged polls never bump `ST.cfg_ver` or redraw, plus dynamic language closures.
    - `src/main.lua` (`31/200` locals): thin lifecycle entry point, lazy SFX bank loader, adaptive IPC polling (`D.mission` `0.50s`, `poll_stratagems` `0.10s`/`1.0s`/`2.0s`, `poll_live_enemies` `0.20s`/`0.50s`), and relaxed GC step (`>= 2.0s`).
  - Added `scripts/build_v030.py` single-entry `package.preload` bundler and `srkit` `patch_0` packer (linting and counting locals per module, preserving all 16 ribbon materials/textures + native `512×256` RGBA8 `blue_glow` GPU texture = `35` entries).
  - Exposed `version`, `sfx_bank_loaded`, and `audio_stage` in `M.diagnostics()`.

## v0.2.6
- **Upstream Sync from BF4 Kill Feedback (`v1.2.7`, commit `4460696`)**:
  - **DLSS / Render Scale / High-Resolution Hitmarker Offset Fix**: Added `ST.aim_render_scale` auto-calibration (`UTIL.update_aim_scale(aim, pw, ph)`) using optical-axis alignment (`aim.camera`, `aim.forward`, `aim.impact`) or `aim.aiming`, isotropic validation, EMA smoothing (`0.75 / 0.25`), and instant jump on resolution or DLSS preset changes.
  - Polled `D.aim()` / `UI.cv_hit:screen()` every `0.25s` until `6` calibration samples (then `1.0s`) inside `UTIL.step_update()`, and converted `aim.screen` camera pixel coordinates to `units = 'reference'` coordinates in `UTIL.draw_hitmarker()` (`rx = ax * (sw / (pw * k))`, `ry = ay * (sh / (ph * k))`).

## v0.2.5
- **Upstream Sync from BF4 Kill Feedback (`v1.2.6`, commit `2aa7fc1`)**:
  - **Laser Sentry (`56070F36CFFFA8A8`)**: Remapped `laser_cannon_turret` from `LAS-98 Laser Cannon` to `A/LAS-98 Laser Sentry` and added `WEAPONS['laser cannon turret']` alias.
  - **Exosuit & FRV Hash Realignment (HD2 Data Hub `0.7.5`)**: Updated hashes for `EXO-45 Patriot`, `EXO-49 Emancipator` (plus `obsidian` detection), `EXO-51 Lumberer`, `EXO-55 Breakthrough`, `M-103 Supply FRV`, and `M-104 Incinerator FRV`.
  - **`MS-11 Solo Silo` & `BOM-30 Stone Burner` Heavy Explosion Attribution**: Added `DDDB2910FF2B24E9` (`MS-11 Solo Silo`), extended `strip_source_prefixes()`, added `classify_explosion_zone()` (`36m` heavy explosive priority before `confidence == 'held'`), tracked `CarryableBombSting` (`BOM-30`), added unknown-explosion fallback in `UTIL.on_explosion()`, and raised `UTIL.on_kill_credited()` burst cap from `7` to `16`.
  - **`DI-2 Shield Piercer` vs `G-60 Anti-Tank Seeker` Collision**: Added `ammo_root.grenades` delta tracking, `DI-2` fire timestamps, and `fix_piercer_misattrib(w, D)` across hit/damage/explosion/kill handlers.

## v0.2.4
- **Upstream Sync from BF4 Kill Feedback (`v1.2.3`–`v1.2.5`, commit `128e7db`)**:
  - **Dragonroach Localization (`zh_cn`)**: Unified `ENEMIES` and `INTERNAL_ENEMIES` to official Simplified Chinese `蟑龙`.
  - **Ammo Fingerprint Collision & Held-Weapon Entity Learning**: Tightened `WEAPON_FP['primary:16']` to `'primary:16:7'`, removed ambiguous mag-size-only entries, added `ST.weapon_entity_names` learning, and ported `UTIL.patch_line_by_eid()` (syncing both the Score Feed and Bottom Kill Banner).
  - **Tank & Vehicle Kill Attribution**: Added HD2 Data Hub `0.7.5` tank/vehicle/exosuit/emplacement type hashes and aliases, expanded `CACHE.entity_filter.kinds`, added `ST.mounted_vehicle_key` latching, and guarded `on_kill_attributed()` while mounted.
  - **`on_explosion` `fired_*` DoT Fix**: Stripped `fired[%w_]*` and matched `' fire '` on word boundaries to prevent vehicle ordnance from triggering false global fire DoT attribution.
  - **Local-Only Bug Hole & Fabricator Attribution**: Filtered out non-local `on_bughole` events, deduplicated by entity/unit ID, and required local causality for both `on_bughole` and `on_entity_died` spawner fallbacks.
  - **Gun-Butt (`F`-Key) Melee Kill Detection**: Moved `UTIL.has_melee_evidence()` before held-gun guesses and added `is_gunbutt_melee()` with fresh `poll_handheld_ammo_delta(D)`.
  - **MDL3 / MDL3.6 Settings Localization**: Expanded `detect_host_lang()`, pre-read `bf3_kf_lang` in `UTIL.register_options()`, and switched to dynamic language closures (`fn_tr`) with plain-string fallback preserving saved values.

## v0.2.3
- **Smooth Score Feed Elliptical Glow Transition & Taller Vertical Extent**:
  - Replaced instantaneous backdrop snapping with persistent smoothed glow state (`ST.glow_cx/cy/rx/ry/alpha`) driven strictly by non-exiting score lines, so exiting lines cause the backdrop to smoothly contract and fade out (including trailing fade-out after the final line finishes exiting).
  - Increased vertical glow radius (`t_ry = math.max(64 * sc, (max_y - min_y) * 0.90 + 48 * sc)`) so the elliptical blue halo comfortably envelops the text height above and below even for a single line.
- **License**: Added `MIT + NO CLAUDE License (MITNC-1.0 / LicenseRef-MITNC-1.0)` in `LICENSE` and included it in the release package.

## v0.2.2
- **Native GPU Feathered Elliptical Blue Glow (`mods/local/bf3_killfeed/img/blue_glow`)**:
  - Replaced `cv:rect` elliptical horizontal slices with a native `512×256` RGBA8 Gaussian-feathered GPU texture (10-level mipchain, hardware bilinear filtering) for zero aliasing on both the Score Feed backdrop and the Ribbon underglow.
  - Reduced per-frame backdrop draw calls from 54 `cv:rect` calls down to a single `cv:image()` call.

## v0.2.1
- **Sharper BF3 Text Halo & Smooth 24-Slice Elliptical Blue Glow**:
  - Removed the far `±6.2, ±3.6` text ghost pass that blurred CJK strokes; tightened glow to crisp 2-layer halo (`±2.2, ±1.2` @ `28%`, `±1.1, ±0.6` @ `44%`) with dark drop shadow (`+1.2, +1.2` @ `78%`).
  - Upgraded `UTIL.draw_blue_ellipse_glow()` from blocky `9/7/5` slices to smooth `24/18/12` concentric slices (`54` rects) with brighter cyan-blue tones.
  - Replaced the ribbon's 4 blocky underglow rectangles with `UTIL.draw_blue_ellipse_glow()` for a unified smooth elliptical blue halo.

## v0.2.0
- **Elliptical Sheet Blue Background Glow**: Added a 3-layer concentric elliptical blue glow (`UTIL.draw_blue_ellipse_glow`, 21 `cv:rect` horizontal slices, zero extra GPU textures) rendered behind the active Score Feed stack and dynamically sized to the active lines and burst total. Bottom pure-text Kill Banner remains zero-glow.
- **Audio Pool Capacity Fix**: Expanded MDL3 audio pool voices from `{ kill = 3, hit = 2, ribbon = 1, strat = 2 }` to `{ kill = 6, hit = 3, ribbon = 2, strat = 2 }` to prevent `no_free_voice` refusals during rapid multi-kills and Test Preview loops.
- **Animation Refinements (folded from post-v0.1.0 tuning)**:
  - Score Feed newest-on-top ordering with active leftward-scanning cursor during right-to-left print.
  - Smoother upward gap-collapse sliding (`scroll_speed = 6.2`) when intervening bonus lines exit early.
  - Scattered random-position blue mosaic glitch blocks on ribbon entrance, scanline sweep, and shrink-out.
  - Faster exits across Score Feed (`0.18s`), Bottom Kill Banner (`6.5/s`), Ribbon (`2.98s` total), and Stratagem Ready (`2.68s` total).
  - Wider multi-layer BF3 blue bloom across score text, cursors, and ribbon underglow.

## v0.1.0
- **Initial BF3 Kill Feedback release** derived from `BF4 Kill Feedback (v1.2.2)`.
- **Full namespace isolation**: `mods/local/bf3_killfeed`, `bf3_kf_*` options, `'bf3_killfeed'` audio/rate namespace, `bf3_killfeed_*.log` log files, and fresh UUID `8deff4d7-44ba-40f0-9ba8-669b2718c8e4`.
- **BF3 Score Feed**:
  - Pure text `#EAF8FF` with wide electric-blue bloom (`#2AA8FF`).
  - Right-to-left character-by-character entrance print with blinking vertical cursor only on the right of the topmost active line.
  - Smaller font and shorter hold duration for bonus lines (`is_bonus = true`) vs primary kills/heavies/structures (`is_bonus = false`), with dynamic upward gap-collapse sliding.
  - Right-slide exit clipped at the rightmost cursor edge.
  - Burst total accumulator beside the top cursor (resets when all lines clear).
- **Separate Bottom Kill Banner (`UI.cv_killfeed`, layer 73)**:
  - Pure text with zero glow (`Player [Weapon] Enemy`), amber enemy highlight (`#FF8C2A`), newest at bottom, shorter hold time, fade-out with upward slide.
  - Player name resolved from Data Hub `D.player()` when available, falling back to localized `绝地潜兵 / 絕地潛兵 / HELLDIVER`.
- **BF3 Ribbon Animation**:
  - Reuses the 16 native `512×256` GPU ribbon textures remapped to `mods/local/bf3_killfeed/img/<id>`.
  - Precomputed `16×8` silhouette mosaic tables (`RIBBON_MOSAIC`).
  - Blue mosaic entrance -> varying-size downward scanlines -> crisp icon with blue underglow -> blue mosaic shrink-out.
  - Ribbon title and top-screen Stratagem Ready banner changed to fade-in / fade-out with wide glow.
- **Inherited BF4 `v1.2.2` core**:
  - All `WEAPONS` / `ENEMIES` / `STRATAGEM_INTERNAL_NAMES` / `SOURCE_TYPE_NAMES` / `TYPE_HASH_ENEMY_NAMES` lookup tables.
  - 5-layer FPS optimizations (`[idle-guard]`, buffered HELLLOG I/O, `CACHE` memoization, quantized `D.entities()` near filter).
  - Reinforced Scout Strider rocket-pod cook-off fix and debounced local player death counting.
  - MDL3.6 `'MDL*'` provider check, `MDL3.i18n` priority, and audio host restart re-upload recovery.
  - Optional `hide_hitmarker` and `hide_killstreak` suppression patches.
