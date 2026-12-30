---
name: multilingual-vertical-video
description: >-
  Build and localize 9:16 (1080x1920 @ 60fps) multilingual vertical showcase and
  social ad videos (EN, Traditional Chinese, Japanese, Korean), audit multi-locale
  SRT subtitle timing/CPS/safe-width budgets, and extract frame-accurate beat
  breakdowns from reference videos using native macOS Swift and Python 3.
---

# Multilingual vertical video

为不同语言和内容选择竖屏版式，按统一节奏输出视频，检查字幕时间和平台遮挡。仓库包含四个独立的模拟案例。

## Plan

1. Confirm the subject, locales, copy, source rights and target platform. Use public or fictional examples. Exclude customer names, identifying marks, private footage and internal performance data.
2. Pick a scene in [the renderer](core/VerticalEngine.swift). Use `sound` for large display type with a waveform, `room` for a registered comparison, `optics` for a moving detail lens or `scent` for a full-bleed image and timed copy.
3. Decide whether the task calls for distinct studies or translations of the same piece. For translations, hold the subject and message constant and adapt line breaks and emphasis for each locale. The bundled studies share timing and use different subjects.
4. Use 1080 × 1920 at 60 fps. A six-second example covers frames 0 through 359. Keep [the beat sheet](examples/beats.csv), duration and sidecar captions in sync. In reel mode each transition uses the last 0.55 seconds of its scene.

## Typeset and review

- Use word breaks for English and Korean. Check prohibited line starts in Japanese and Traditional Chinese. Shorten the line or recompose the block before reducing font size.
- Keep key copy below y=96 and above y=1720. Leave x=940–1080 clear of essential labels from y=1180 to y=1720. These are example margins. Confirm them on the target platform.
- Run the [build and verification commands](README.md). Inspect the overlay render and the decoded sheet. Check contrast, motion continuity and whether any controls overlap the subject.
- The subtitle checker compares cue boundaries within 80 ms and estimates line width against 900 px. Default reading limits are 18 characters per second for Latin text and 9 for CJK. Review any rejected cues before exporting.
- Deliver clean MP4s, optional SRT sidecars and a list of unresolved issues. Keep overlays in the QA directory.
