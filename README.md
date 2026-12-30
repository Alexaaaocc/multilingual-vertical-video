# Multilingual Vertical Video Engine (`multilingual-vertical-video`)

Deterministic **9:16 (`1080×1920 @ 60fps`)** multilingual product & 3D showcase video engine, subtitle safe-width linter, and frame-accurate beat breakdown toolkit + AI Agent Skill built in **native macOS Swift** (`CoreGraphics` · `CoreText` · `AVFoundation`) and dependency-free Python 3.

> **中文速览**：一套专为出海产品与社媒（Reels / Shorts / TikTok / 小红书）打造的 `9:16` 多语言竖屏视频自动化换版引擎 + Agent Skill。共享同一套 `60fps` 视觉时间轴与关键帧，自动完成 **English / 繁體中文 / 日本語 / 한국어** 四语种字体匹配、中日韩禁则断行（Kinsoku Line-Wrap）、平台底部/右侧 UI 遮挡安全区校验、多语种 SRT 语速/超宽静态检查（`lint_subtitles.py`）与参考片自动抽帧分镜拆解（`breakdown_video.swift`）。

---

## 4-Locale Simultaneous Output (`1080×1920 @ 60fps` Shared Master Timeline)

<table>
  <tr>
    <td width="25%" align="center">
      <img src="demos/vertical_en.gif" width="100%" alt="English 9:16 Showcase" /><br/>
      <sub><b>English (EN)</b><br/>Word-wrap · SF Pro</sub>
    </td>
    <td width="25%" align="center">
      <img src="demos/vertical_zhtw.gif" width="100%" alt="Traditional Chinese 9:16 Showcase" /><br/>
      <sub><b>繁體中文 (zh-TW)</b><br/>意群禁則換行 · PingFang TC</sub>
    </td>
    <td width="25%" align="center">
      <img src="demos/vertical_ja.gif" width="100%" alt="Japanese 9:16 Showcase" /><br/>
      <sub><b>日本語 (JA)</b><br/>禁則処理 · Hiragino Sans</sub>
    </td>
    <td width="25%" align="center">
      <img src="demos/vertical_ko.gif" width="100%" alt="Korean 9:16 Showcase" /><br/>
      <sub><b>한국어 (KO)</b><br/>어절 줄바꿈 · SD Gothic Neo</sub>
    </td>
  </tr>
</table>

---

## Quick Start & Verification Pipeline

```bash
# 1. Compile & render all 4 locales (1080x1920 60fps MP4 + 324x576 looping GIFs)
swiftc -O core/VerticalEngine.swift -o output/vertical_engine
./output/vertical_engine

# Optional: Render with TikTok / Reels / Shorts UI safe-zone exclusion overlay
./output/vertical_engine --locale ja --safe-zone

# 2. Lint multi-locale SRT subtitles (checks cut-point drift <= 80ms, CPS speed & 900px safe width)
python3 scripts/lint_subtitles.py --master examples/subtitles/EN.srt \
  examples/subtitles/zh-TW.srt examples/subtitles/JA.srt examples/subtitles/KO.srt

# 3. Verify frame-accurate storyboard beat intervals (zero gap, zero overflow)
python3 scripts/verify_beats.py examples/beats.csv --fps 60 --frames 288

# 4. Extract timestamped 4x2 breakdown contact sheet from any reference MP4
swift scripts/breakdown_video.swift output/showcase_en.mp4 output/breakdown_sheet.png
```

## Repository Structure

```text
multilingual-vertical-video/
├── README.md                              # Overview, 4-locale matrix & CLI quick start
├── SKILL.md                               # AI Agent execution spec for 9:16 localization & beat breakdown
├── core/
│   └── VerticalEngine.swift               # Native 1080x1920 60fps multi-locale renderer + safe-zone overlay
├── scripts/
│   ├── lint_subtitles.py                  # Multi-locale SRT drift, CPS reading speed & pixel-width linter
│   ├── verify_beats.py                    # Half-open [start, end) frame budget verifier
│   └── breakdown_video.swift              # Native AVFoundation frame + millisecond contact-sheet extractor
├── examples/
│   ├── beats.csv                          # 288-frame (4.80s @ 60fps) master beat specification
│   └── subtitles/
│       ├── EN.srt
│       ├── zh-TW.srt
│       ├── JA.srt
│       └── KO.srt
└── demos/
    ├── vertical_en.gif
    ├── vertical_zhtw.gif
    ├── vertical_ja.gif
    └── vertical_ko.gif
```
