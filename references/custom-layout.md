# Design a Swift scene

In a writable copy of the skill, edit [Templates/Custom.swift](../Templates/Custom.swift) and [custom.json](../examples/room/custom.json). Keep the function signature `func customScene(_ lang: Lang) -> Scene`. The bundled chair example shows how to animate a new design without editing the exporter.

1. Read your project file with `read("custom.json")`. Load images with `picture`. Resolve each translated field through `localized` and check its measured width with `fitted` or `wrap`.
2. Return `Scene(duration, previewTimes, events: events)`. Express times in seconds. Keep event IDs unique, begin at zero and use the same event sequence for every language.
3. Draw into the supplied 1080 × 1920 context. Coordinates start at the upper left. Use the supplied time `t` for all animation. Previews can seek to nonconsecutive frames.
4. Reuse [layout helpers](../Sources/Layout.swift) for images, rounded cards, text, easing, pointer movement and end cards. Keep image loading outside the frame closure.
5. Use `bash render.sh --template custom --lang all --preview --out output/custom-preview`. Replace `--preview` with `--render` and switch the output directory to export.

Only compile trusted Swift code. For projects that only need new assets or copy, edit JSON in a project copy and use `--project`.
