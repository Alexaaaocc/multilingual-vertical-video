# Multilingual Vertical Video

<p>
  <strong>English</strong> · <a href="README.zh-CN.md">中文</a>
</p>

**Practical 9:16 carousel and product ad templates, rendered in four languages.** Give your AI agent copy and assets to fill a ready-made template — or let it code a new layout on the same native macOS Swift renderer. Switch one timeline across **English, 繁體中文, 日本語, and 한국어**.

![Four 9:16 ad templates in motion across English, Traditional Chinese, Japanese, and Korean](demos/templates_showcase.gif)

<sub>Gallery (EN) · Walkthrough (繁體中文) · Compare (日本語) · Custom Swatch (한국어)</sub>

[Agent skill](SKILL.md) · [Templates](references/templates.md) · [Custom layout](references/custom-layout.md) · [Earlier motion studies](references/legacy.md)

## Five ready-to-use 9:16 templates

Every template renders locally at 1080 × 1920 (60 fps or 30 fps) with Core Text layout checks and automatic localization across `en`, `zh-TW`, `ja`, and `ko`.

![Gallery, showcase, walkthrough, comparison, and custom fabric selector](demos/layouts.jpg)

| Template | Best for | What moves | Example |
| --- | --- | --- | --- |
| `gallery` | Multi-item carousel ads | Artwork, selected style, checkmark, and prompt update in sync. | [JSON](examples/room/gallery.json) |
| `showcase` | Hero clip + reference strip | A clip or image pair plays above two references and scrolling copy. | [JSON](examples/room/showcase.json) |
| `walkthrough` | Product UI & prompt flow | A cursor selects options, submits a request, and reveals the result. | [JSON](examples/room/walkthrough.json) |
| `compare` | Before / after & style tabs | The source stays fixed while the active tab and styled output change. | [JSON](examples/room/compare.json) |
| `custom` | Bespoke brand layouts | A chair changes fabric as a selection ring moves across swatches. | [Swift](Templates/Custom.swift) |

## Try it on macOS

Requires Xcode Command Line Tools. Run from the repository root — the first run compiles the native Swift renderer, and the bundled Room 06 project works completely offline.

```sh
bash render.sh --template gallery --lang all --preview --out output/review
bash render.sh --template gallery --lang all --render --out output/films
```

This writes four 1080 × 1920 H.264 MP4s and timing reports into `output/films`. Pass `--fps 30` for 30 fps, `--template walkthrough` (or `showcase`, `compare`, `custom`) to switch templates, or `--lang ja,ko` for a subset of languages.

## Use your own material

Copy [examples/room](examples/room) into a working directory, swap the logo, artwork, localized strings, and CTA, and pass `--project /path/to/project`:

```sh
bash render.sh --template gallery --project /path/to/project --lang all --check
bash render.sh --template gallery --project /path/to/project --lang ja --fps 30 --render \
  --captions captions/gallery.json --out output/ja
```

Use `--guides` with `--preview` to check platform overlay safe zones. Captions are optional event-linked SRT sidecars. Supply your own audio track with `--audio /path/to/file.m4a`. See [references/templates.md](references/templates.md) for local video input, timing, and export options.

## Ask your agent

> Build a 9:16 carousel ad from my six product images. Sync the active style label and description as each image changes, add a CTA at the end, and export English, Traditional Chinese, Japanese, and Korean versions on the same timeline.

> Design a new 9:16 layout for my collection: full-bleed product visual, animated colour labels, and English + Japanese exports.

For a bespoke layout, start from [Templates/Custom.swift](Templates/Custom.swift) in a working copy — the native renderer handles timing, Core Text measurement, MP4 encoding, and decoded read-back with no browser, Python, or FFmpeg required.

## Use as an agent skill

```sh
git clone https://github.com/Alexaaaocc/multilingual-vertical-video.git ~/.agents/skills/multilingual-vertical-video
```

[MIT license](LICENSE) · [Original renderer and optional audit scripts](references/legacy.md)
