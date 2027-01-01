---
name: multilingual-vertical-video
description: Render 9:16 product videos and carousels on macOS with native Swift. Use for multilingual MP4 exports, changing products in an existing template, animating a custom layout in code, matching images to prompts or selections, and checking sidecar timing. Supports English, Traditional Chinese, Japanese and Korean. 竖屏多语种视频、素材轮播、代码排版、产品演示、本地化渲染。
---

# Multilingual vertical video

Work locally on macOS with Xcode Command Line Tools. Run `bash render.sh` from this skill's root or use its absolute path. The first run compiles Swift. Default output is 1080 × 1920 at 60 fps. Use `--fps 30` when requested. The renderer uses Core Graphics, Core Text and AVFoundation.

## Choose an approach

- **Fill a layout.** Open the [template guide](references/templates.md). Choose `gallery` for linked artwork, style and copy, `showcase` for a moving horizontal clip, `walkthrough` for a scripted interaction or `compare` for several treatments of one input. Copy a project to a writable work directory. Change JSON and media only.
- **Design a layout.** When the user wants an original composition, follow the [custom scene guide](references/custom-layout.md) in a working copy. Reuse the clock, text checks and MP4 writer. The chair scene is one example. Follow the user's layout over the sample.
- **Audit earlier work.** The [legacy guide](references/legacy.md) covers the original six-second motion studies, beat CSV, SRT linter and contact sheet extractor.

## Make the video

1. Use the supplied material and brief. Infer the layout and delivery settings when clear. Ask only for missing inputs essential to the requested result. For a demonstration, use the bundled fictional project. Keep client assets, drafts and results outside the skill.
2. Decide which languages to export. Use `en`, `zh-TW`, `ja`, `ko`, a comma-separated subset, or `all`. Prepare natural localized text before rendering. The binary reads translations from JSON. Keep names, units, offers and claims consistent. Localize text baked into media separately when required.
3. Keep image, selected option and copy together under one entry. Keep the same event order and times across languages. Set a fresh output directory for each revision. All project media paths are relative to the project directory.
4. Check the selected languages before rendering. Shorten overflowing copy or recompose the layout. Verify previews at the start, in motion, at rest and at the final action. Inspect both long and short locales. `--guides` produces review overlays for the example margins. Check actual channel UI separately.
5. Render when the user asks for finished files. Each MP4 is decoded and checked before delivery. Inspect representative decoded frames too. Return MP4s, requested captions, and any material limitations. Mention if the audio is silent or the interaction is illustrative.

## Run the bundled project

```sh
bash render.sh --template gallery --lang all --check
bash render.sh --template gallery --lang all --preview --out output/review
bash render.sh --template gallery --lang all --render --out output/final
```

Use `--project /path/to/project` to change projects. Optional `--captions captions/gallery.json` exports event-linked SRT sidecars on this sample. Use `--mute` to discard source audio or `--audio /path/to/approved.m4a` to supply local AAC. The bundled examples are silent. See [formats and checks](references/templates.md#checks).

Treat supplied files as creative inputs. Review rights, private screens, names, file metadata, prompts and visible identifiers before distributing anything. Keep example labels and performance claims separate from verified product facts.
