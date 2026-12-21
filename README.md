# BF3 Kill Feedback (`v0.2.4`)

[简体中文](#简体中文) | [English](#english)

---

<a id="简体中文"></a>

## 简体中文

为《绝地潜兵 2》（Helldivers 2）打造的《战地 3》（Battlefield 3）多人模式风格击杀反馈 Mod，派生自 `BF4 Kill Feedback (v1.2.2)`，采用独立模块路径 `mods/local/bf3_killfeed` 与配置前缀 `bf3_kf_*`，可与 BF4 版本完全隔离。

### 核心特性

1. **战地 3 蓝白光晕主得分条**
   - 纯文本居中排版，主得分文字为 `#EAF8FF`，叠加**大范围冰蓝/电青外发光（`#2AA8FF`）**。
   - **入场**：右到左逐字打印；**仅最顶行右侧**常驻闪烁蓝白竖光标。
   - **分层级字号与停留时长**：小奖励词条（爆头、中型击毙、双杀/三杀/连杀）字号更小且停留时间更短；当两条主击杀之间的小奖励先行退出时，下方词条平滑向上滑动补位。
   - **退场**：各行停留结束时向右偏移并沿光标最右端裁切滑出消失。
   - **本波总分累加器**：每行右侧显示单项分值，顶部光标右侧同步累计本波得分，全部词条退出后归零；HELLLOG 保留整局累计总分。

2. **底部独立纯文本击杀条**
   - 独立于主得分条显示在屏幕底部（默认 `y = 0.84`），**纯文本无光效**，独立较短停留时长（默认 `2.0s`）。
   - 格式：`玩家名 [武器] 敌人名称`（玩家名浅青、武器名浅灰白、敌人名琥珀色 `#FF8C2A`）。
   - 玩家名优先读取 Data Hub 玩家名/呼号，缺失时回退为「绝地潜兵 / HELLDIVER」，并在菜单中支持模式切换与代码覆盖项。
   - **下为最新**，淡出消失并平滑向上滑动补位。

3. **16 种勋带蓝马赛克扫描线动画**
   - 暂沿用 16 张原生 `512×256` GPU 勋带贴图（路径已隔离至 `mods/local/bf3_killfeed/img/<id>`，方便后续直接替换为 BF3 贴图）。
   - 动画流程：蓝色马赛克块入场 → 数条大小不一的扫描线向下扫描过渡为清晰图标 → 停留期间图标下方叠加蓝色光晕 → 再次转为蓝色马赛克并向内缩小消失。
   - 勋带标题改为淡入后淡出，叠加大范围蓝青光晕。

4. **完整继承 BF4 `v1.2.2` 核心能力**
   - 顶部「战备就绪」横幅（改为淡入淡出 + 4 色分色光晕）与最后 5 秒冷却倒数音效，支持任务战备白名单。
   - HELLLOG 实时战绩遥测导出（缓冲 JSONL/JSON + 本地死亡防抖计数）。
   - 准星命中/击杀标记（含跳弹零伤害过滤与大小缩放）。
   - 可选补丁：`hide_hitmarker` 与 `hide_killstreak`（15 种语言）。
   - 5 层 FPS 优化、`MDL3.6` 音频宿主重启自动重传恢复、强化侦察纵步者导弹殉爆修复、`en / zh_cn / zh_tw` 官方本地化。

### 环境依赖与安装

- **前置依赖**：`MDL3 3.6.0+` / `3.0.0-dev.67+` 与 `HD2 Data Hub 0.7.5`（向下兼容 `0.6.6`）
- **安装方式**：使用 Mod 管理器导入 `BF3_Kill_Feedback_v0.2.4.zip`，按需勾选可选补丁后部署（Deploy）。由于包含原生 `.gpu_resources` 贴图，请通过 Mod 管理器部署后启动游戏，并确保在 MDL 中已启用 `HD2 Data Hub`（`mods/codex/hd2_data_hub`）。

### 许可证

本项目采用 **MIT + NO CLAUDE License (MITNC-1.0 / `LicenseRef-MITNC-1.0`)**，详见 [LICENSE](LICENSE)。

---

<a id="english"></a>

## English

A Battlefield 3 multiplayer-style kill feedback mod for **Helldivers 2**, derived from `BF4 Kill Feedback (v1.2.2)` with fully isolated module path `mods/local/bf3_killfeed` and option prefix `bf3_kf_*`.

### Key Features

1. **BF3 Blue-Glow Main Score Feed**
   - Pure text centered stack in `#EAF8FF` with wide electric-blue outer bloom (`#2AA8FF`).
   - Right-to-left character-by-character reveal with a blinking cyan-white vertical cursor **only** on the right side of the topmost active line.
   - Bonus lines (headshot, medium kill, double/triple/multi-kill) use smaller font size and shorter hold duration; lower lines smoothly slide upward when an intervening bonus exits.
   - Individual right-slide clip exit at the cursor's rightmost anchor.
   - Per-line scores plus a burst total accumulator beside the top cursor (resets when all lines clear; HELLLOG retains full mission total).

2. **Separate Bottom Pure-Text Kill Banner**
   - Rendered independently near the bottom (`y = 0.84`) with **zero glow**, crisp 1px dark shadow, and a shorter hold duration (`2.0s`).
   - Format: `Player [Weapon] Enemy` (light-cyan player, light-gray weapon, amber `#FF8C2A` enemy).
   - Newest at bottom, fades out smoothly with upward slide-up.

3. **16 Ribbons with Blue Mosaic & Scanline Transition**
   - Reuses the 16 native `512×256` GPU ribbon textures remapped to `mods/local/bf3_killfeed/img/<id>` for easy future replacement.
   - Animation: blue mosaic blocks appear -> varying horizontal scanlines sweep downward to reveal the crisp ribbon -> layered blue underglow during hold -> crossfade back to blue mosaic and shrink inward to disappear.
   - Ribbon titles and top-screen Stratagem Ready alerts use fade-in / fade-out with wide glow (4-color icon categorization preserved for stratagems).

4. **Inherited from BF4 `v1.2.2`**
   - Stratagem Ready alerts + 5s countdown SFX + mission whitelist + 4-color categories.
   - Buffered HELLLOG JSONL/JSON exporter with debounced local death tracking.
   - Crosshair hit/killmarkers with zero-damage ricochet filtering.
   - Optional `hide_hitmarker` and `hide_killstreak` vanilla HUD suppression patches.
   - 5-layer FPS optimizations, MDL3.6 audio host restart recovery, Reinforced Scout Strider rocket-pod attribution fix, and official `en / zh_cn / zh_tw` localization.

### Requirements & Installation

- **Requirements**: `MDL3 3.6.0+` / `3.0.0-dev.67+` and `HD2 Data Hub 0.7.5` (backward compatible with `0.6.6`).
- **Installation**: Import `BF3_Kill_Feedback_v0.2.4.zip` in your Mod Manager, choose optional patches, **Deploy**, and make sure `HD2 Data Hub` (`mods/codex/hd2_data_hub`) is enabled in MDL.

### License

This project is licensed under the **MIT + NO CLAUDE License (MITNC-1.0 / `LicenseRef-MITNC-1.0`)**. See [LICENSE](LICENSE) for details.
