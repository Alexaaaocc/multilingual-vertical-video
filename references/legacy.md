# Four vertical motion studies

Four six-second layouts share a 60 fps timeline. The English study animates a waveform under a speaker. The Traditional Chinese version compares two desk setups with a slider. The Japanese version moves a loupe across a lens. The Korean version pairs soft typography with orbiting highlights.

用同一套节奏编排四种竖屏设计。每条作品有独立的主题、版式和字幕，也可以连成一条 24 秒短片。

<table>
  <tr>
    <td width="25%" align="center">
      <img src="../demos/vertical_en.gif" width="100%" alt="English 9:16 Showcase" /><br/>
      <sub><b>English (EN)</b><br/>Audio waveform</sub>
    </td>
    <td width="25%" align="center">
      <img src="../demos/vertical_zhtw.gif" width="100%" alt="Traditional Chinese 9:16 Showcase" /><br/>
      <sub><b>繁體中文 (zh-TW)</b><br/>居家改造對照</sub>
    </td>
    <td width="25%" align="center">
      <img src="../demos/vertical_ja.gif" width="100%" alt="Japanese 9:16 Showcase" /><br/>
      <sub><b>日本語 (JA)</b><br/>レンズの断面</sub>
    </td>
    <td width="25%" align="center">
      <img src="../demos/vertical_ko.gif" width="100%" alt="Korean 9:16 Showcase" /><br/>
      <sub><b>한국어 (KO)</b><br/>향수와 빛</sub>
    </td>
  </tr>
</table>

[Swift renderer](../core/VerticalEngine.swift) · [Storyboard](../examples/beats.csv) · [Agent instructions](../SKILL.md)

## Render on macOS

Run from the repository root with Xcode Command Line Tools installed. The bundled artwork is local. Each 1080 × 1920 MP4 is silent. The smaller GIFs are previews.

```sh
mkdir -p output
swiftc -O core/VerticalEngine.swift -o output/vertical_engine
./output/vertical_engine
```

| Command | Result |
| --- | --- |
| `./output/vertical_engine --locale ja` | One edition in `output/` and its preview in `demos/`. Choose `en`, `zhtw`, `ja` or `ko`. |
| `./output/vertical_engine --reel` | Four scenes with sliding transitions in `output/showcase_reel.mp4` |
| `./output/vertical_engine --locale ja --safe-zone` | A review copy with overlay guides in `output/qa/` |

## Check the timing and layout

The SRT files are separate sample captions. The English file supplies the cut points. The other tracks describe their own scenes. The Python linter estimates text width, so check the rendered layout as well.

```sh
python3 scripts/verify_beats.py examples/beats.csv --fps 60 --frames 360
python3 scripts/lint_subtitles.py --master examples/subtitles/EN.srt examples/subtitles/zh-TW.srt examples/subtitles/JA.srt examples/subtitles/KO.srt
swift scripts/breakdown_video.swift output/showcase_en.mp4 output/breakdown_sheet.png
```

Replace the example art with cleared material before adapting a scene for a client. Check names, device screens, metadata and captions before publishing.
