# Template guide · 模板选择

![Five example layouts](../demos/layouts.jpg)

The previews show the bundled layouts in the same order as the table.

| Layout | Use when | Replace | Example duration |
| --- | --- | --- | --- |
| [gallery](../examples/room/gallery.json) | Several works have matching settings and prompts | `items`, `styles`, header, labels, CTA | 12 s |
| [showcase](../examples/room/showcase.json) | The hero is a 16:9 clip | Movie, two reference times, highlight interval, [scrolling copy](../examples/room/copy/showcase.json) | 8.87 s |
| [walkthrough](../examples/room/walkthrough.json) | Explain a sequence of selections | Mock controls, request, media, event times, CTA | 14 s |
| [compare](../examples/room/compare.json) | Keep one source and vary the output | Sketch, instruction, list of looks and results | 12.6 s |
| [custom](../examples/room/custom.json) | A new layout calls for code | [Swift scene](../Templates/Custom.swift) and its inputs | 7.8 s |

## Use your own project

Copy `examples/room` outside the installation. Keep only the needed template JSON, referenced files and optional captions in a new project. The following commands assume a new work directory. Replace files and copy in the new project before rendering.

```sh
mkdir -p output
cp -R examples/room output/my-project
bash render.sh --project output/my-project --template gallery --lang ja,ko --check
bash render.sh --project output/my-project --template gallery --lang ja,ko --preview --guides --out output/guides
bash render.sh --project output/my-project --template gallery --lang ja,ko --render --out output/films
```

- **Shared.** Use an alpha-mask logo on transparent PNG. The layout tints the opaque pixels. Use upright sRGB images in PNG, JPEG or WebP. Each localized string is an object keyed by `en`, `zh-TW`, `ja` and `ko`. Only requested languages are required. Change embedded sample copy, addresses and brand artwork together.
- **Gallery.** Set 2–4 styles with unique IDs. Supply at least one item with a unique `id`, an `image`, a matching `style` ID and its `prompt` map. Reorder whole items. `slideSeconds` is part of `secondsPerItem`. The selection and checkmark move together while the image dissolves and the prompt scrolls. Set `outroSeconds` to zero to remove the closing card.
- **Showcase.** The sample animates two stills using `stills` and `seconds`. To use a local movie, replace those fields with `"video": "media/clip.mp4"` and `"referenceSeconds": [0, 3.5]`. Use an upright 16:9 video starting at zero. `referenceSeconds` holds two source times. Keep `highlightStart` and `highlightEnd` inside the clip. Each `parts` array starts with a heading followed by manually broken lines. Update any time labels when replacing footage. They are display copy. The clip supplies the clock. `keepAudio` retains compatible audio.
- **Walkthrough.** This is a coded UI illustration. Use accurate product states and only depict supported actions. `choice` and `formatChoice` are zero-based. Set 1–4 entries per menu. Keep times in ascending order. The optional header `video` plays once before the closing card. Omit it to animate the still `hero` instead. The result uses `hero`. Header audio is ignored.
- **Compare.** Supply 2–8 looks with distinct IDs. Keep the same input, update each look's name and image, and shorten long labels if the navigation does not fit. Both compare and walkthrough use an optional `address`. Omit it for a simple closing card.
- **Custom.** Use [custom-layout.md](custom-layout.md) to replace this example in a project copy.

## Checks

`--check` loads the selected scenes and checks their inputs, text bounds and common timeline. `--preview` saves event-based PNGs and a JSON report. `--guides` shades the top 96 px, bottom 200 px and the lower-right control region starting at x=940 and y=1180. These are review aids. Position important text for the intended platform.

`--render` exports H.264 MP4 and a matching JSON report for each language. The renderer reads back decoded frame count, timestamps, dimensions, nominal rate, duration and audio presence. The report uses zero-based frame indices. Use a fresh output directory to avoid collisions. Inspect readability, crops, transitions and claims manually. A 30 fps input displayed at 60 fps retains the original motion samples.

Optional `--captions captions/gallery.json` maps [event names to short localized captions](../examples/room/captions/gallery.json). A cue lasts until the next keyed event or the end of the film. Use an empty object to close a cue early. The exporter derives timecodes from frames, allows two lines up to 900 px each, and checks 18 non-space characters per second in English and 9 in the other locales. Read the event names from a preview report when adding subtitles to a different layout. Sidecars remain separate from text drawn into the frames.

Optional `--audio /absolute/file.m4a` supplies a local AAC track. Long tracks are trimmed and short tracks end without looping. Use `--mute` for a silent export. Review audible sync yourself. No network or model calls are made by the renderer.
