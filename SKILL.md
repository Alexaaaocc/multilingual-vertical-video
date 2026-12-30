---
name: multilingual-vertical-video
description: >-
  Build and localize 9:16 (1080x1920 @ 60fps) multilingual vertical showcase and
  social ad videos (EN, Traditional Chinese, Japanese, Korean), audit multi-locale
  SRT subtitle timing/CPS/safe-width budgets, and extract frame-accurate beat
  breakdowns from reference videos using native macOS Swift and Python 3.
---

# Multilingual Vertical Video（9:16 多语言竖屏视频与字幕/分镜自动化 Skill）

> **干什么的**：把同一条产品/3D 视觉母版按统一时间轴确定性输出为 **英 / 繁中 / 日 / 韩** 等多语种 `1080×1920 60fps` 竖屏视频与 SRT 字幕，并通过确定性脚本自动拦截 **跨语种切点漂移、单行像素超宽、语速过快读不完、以及短视频平台底部/右侧 UI 遮挡** 等出海素材高频翻车点。
>
> **适用落地场景与交付物**：
> - **多语种竖屏作品集 / 社媒投放换版**：同一主画面 + 关键帧对照 + 本地化标题与提示词卡片（`core/VerticalEngine.swift`）。
> - **多语种 SRT 字幕与画面文案质检**：输出毫秒对齐的 UTF-8 SRT 与 `scripts/lint_subtitles.py` 质检通过报告。
> - **参考片逐帧拆解与改版分镜**：用 `scripts/breakdown_video.swift` 自动抽出带帧号/毫秒水印的分镜网格，并用 `scripts/verify_beats.py` 核算零空隙帧表。

---

## Agent Execution Spec

### 1. Shared Master Timeline & Safe-Zone Architecture (`1080×1920`)
- **Freeze the visual timeline first**: All language editions share identical total frame count, FPS (`60fps`), hero viewport coordinates, and keyframe transition timestamps. Differences between locales are strictly isolated to localized typography, font families, and line wrapping.
- **Respect 9:16 platform UI safe zones**:
  - Top status/search exclusion: `y < 96px`
  - Right engagement column exclusion (Reels / TikTok / Shorts icons): `x > 940px` for `y ∈ [1180, 1720]`
  - Bottom caption & audio marquee exclusion: `y > 1720px`
  - Pass `--safe-zone` to `VerticalEngine` during layout QA to visually assert zero text overlap against red exclusion zones.

### 2. Locale-Native Typography & Line-Breaking Rules
- **Font pairing**:
  - English (`EN`): `SF Pro Display / Text` (word-boundary wrapping)
  - Traditional Chinese (`zh-TW`): `PingFang TC` (semantic phrase wrapping + punctuation kinsoku guard so `，。、：」` never start a new line)
  - Japanese (`JA`): `Hiragino Sans` (`W6` headline / `W3` body + kinsoku guard)
  - Korean (`KO`): `Apple SD Gothic Neo` (space-delimited eojeol wrapping — never split mid-syllable block)
- **Overflow resolution order** (when a translation expands beyond card height):
  1. Remove redundant filler modifiers while preserving factual conditions;
  2. Break lines by semantic phrase within the `<= 900px` horizontal text budget;
  3. Step font size down by `1–2pt` (`min 22pt` on `1080px` canvas) or enable smooth vertical prompt scrolling. Never horizontally squash glyph aspect ratios.

### 3. Deterministic Verification Gates (Mandatory Before Delivery)

#### Gate A — Reference Beat & Frame Budget Check
When adapting a reference video or authoring a multi-beat script:
```bash
# Extract 8 timestamped reference frames (F### · ####ms) without guessing timecodes
swift scripts/breakdown_video.swift <reference.mp4> output/breakdown_sheet.png

# Verify contiguous half-open [start_frame, end_frame) intervals sum to exact total frames
python3 scripts/verify_beats.py examples/beats.csv --fps 60 --frames 288
```
- Never fabricate source timestamps when no reference video is provided; deliver a proposed beat table explicitly labeled as draft.

#### Gate B — Multi-Locale SRT Drift, Reading Speed & Pixel-Width Lint
Always validate localized `.srt` files against the master track:
```bash
python3 scripts/lint_subtitles.py --master examples/subtitles/EN.srt \
  examples/subtitles/zh-TW.srt examples/subtitles/JA.srt examples/subtitles/KO.srt
```
- Hard limits enforced by `lint_subtitles.py`:
  - Contiguous 1-based numbering, `end_ms > start_ms`, zero cue overlap;
  - Cut-point drift vs master `<= 80 ms` (unless an intentional sentence split is documented and linted individually);
  - Reading speed `<= 20.0 chars/s` (Latin) and `<= 9.5 chars/s` (CJK);
  - Estimated single-line width `<= 900px` at `40px` subtitle scale.
- Separate UI button labels from spoken/caption SRT cues in an accompanying UI string table so interface terms remain exact.
