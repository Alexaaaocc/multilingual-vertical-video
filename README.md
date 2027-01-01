# Multilingual Vertical Video

**One timeline, four languages.** Render 9:16 product videos on a Mac with native Swift. Give your AI agent copy and assets to fill a template, or let it write a new layout and reuse the same renderer.

**同一条视频，四种语言。** 把素材和文案交给 AI，直接套用现成模板，或让它按你的想法用 Swift 编排画面和动效。渲染、排版和导出在 Mac 本地完成。

![The same six works, style selector and prompts in English, Traditional Chinese, Japanese and Korean](demos/gallery.gif)

English · 繁體中文 · 日本語 · 한국어

[Agent skill](SKILL.md) · [Templates](references/templates.md) · [Custom layout](references/custom-layout.md) · [Earlier motion studies](references/legacy.md)

## Try it on macOS

Install Xcode Command Line Tools if needed. Run these commands from the repository root. The first run compiles the renderer. The included Room 06 project is fictional and works offline.

```sh
bash render.sh --template gallery --lang all --preview --out output/review
bash render.sh --template gallery --lang all --render --out output/films
```

Find four 1080 × 1920 H.264 MP4s and their timing reports in `output/films`. The default is 60 fps. Use `--fps 30` for 30 fps, or `--lang ja,ko` to export a subset. Use a fresh output directory for each revision.

## Pick a starting point

![Gallery, showcase, walkthrough, comparison and an original fabric selector](demos/layouts.jpg)

| Template | What moves | Project |
| --- | --- | --- |
| `gallery` · 联动轮播 | The artwork, selected style, checkmark and prompt change together. | [JSON](examples/room/gallery.json) |
| `showcase` · 作品展示 | A clip or a pair of images plays above two references and scrolling copy. | [JSON](examples/room/showcase.json) |
| `walkthrough` · 操作演示 | A cursor selects options, submits a request and reveals the result. | [JSON](examples/room/walkthrough.json) |
| `compare` · 同图多风格 | The source stays fixed while the active tab and output change. | [JSON](examples/room/compare.json) |
| `custom` · 自由排版 | A chair changes fabric as a selection ring moves between swatches. | [Swift](Templates/Custom.swift) |

## Use your own material

Copy [the example project](examples/room) into a working directory. Change the logo, artwork, localized strings and closing action. Pass `--project /path/to/project`. The agent prepares translations. The renderer reads each locale from the project and measures text with Core Text.

```sh
bash render.sh --template gallery --project examples/room --lang all --check
bash render.sh --template gallery --lang ja --fps 30 --render \
  --captions captions/gallery.json --out output/ja
```

Use `--guides` with `--preview` for example overlay margins. Captions are optional SRT sidecars linked to scene events. The sample is silent. Supply your own compatible audio with `--audio /path/to/file.m4a`. See the [template guide](references/templates.md) for local video input, timing and export options.

## Ask your agent

> 用我的六组产品图做一条竖屏轮播。换图时同步更新选中项和说明，结尾放购买按钮。英文、繁中、日文和韩文用同一条时间线，各导出一条视频。

> Design a new 9:16 layout for my collection. Let the product fill the frame, slide each colour label into place, and render English and Japanese editions.

For a new composition, start with [Custom.swift](Templates/Custom.swift) in a working copy. The native renderer handles timing, drawing, encoding and read-back. No browser, Python or FFmpeg is required for this path.

[MIT license](LICENSE) · [Original renderer and optional audit scripts](references/legacy.md)
