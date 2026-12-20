# Changelog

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
