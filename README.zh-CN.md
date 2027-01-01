# 多语种竖屏视频（Multilingual Vertical Video）

<p>
  <a href="README.md">English</a> · <strong>中文</strong>
</p>

**多套实用的 9:16 轮播与产品广告模板，同一条时间线一键切换四种语言。** 把素材和文案交给 AI，直接套用现成广告模板，或让它按你的想法用原生 Swift 自由编排版式与动效。排版校验、渲染和 60fps 导出全部在 Mac 本地完成，原生支持 **English、繁體中文、日本語、한국어**。

![四套 9:16 广告模板分别以英文、繁體中文、日本語、한국어 渲染演示](demos/templates_showcase.gif)

<sub>联动轮播 (EN) · 操作演示 (繁體中文) · 同图多风格 (日本語) · 自由换色 (한국어)</sub>

[Agent Skill](SKILL.md) · [模板说明](references/templates.md) · [自定义版式](references/custom-layout.md) · [早期动效研究](references/legacy.md)

## 五套开箱即用的 9:16 广告模板

每套模板均支持本地渲染 1080 × 1920（60 fps 或 30 fps），通过 Core Text 自动测量多语种文本防溢出，一键输出 `en`、`zh-TW`、`ja`、`ko` 四个版本。

![联动轮播、作品展示、操作演示、同图多风格与自由换色五套版式一览](demos/layouts.jpg)

| 模板 | 适用场景 | 画面动效 | 示例配置 |
| --- | --- | --- | --- |
| `gallery` | 多图轮播广告 | 作品图、选中风格、勾选态与提示词同步切换。 | [JSON](examples/room/gallery.json) |
| `showcase` | 主视频 + 参考图展示 | 上方播放视频或双图，下方配两张参考图与滚动文案。 | [JSON](examples/room/showcase.json) |
| `walkthrough` | 产品交互与生成流程 | 指针依次选择选项、点击提交并展示生成结果。 | [JSON](examples/room/walkthrough.json) |
| `compare` | 同图多风格对比 | 原图固定，切换顶部风格标签并实时切换成图。 | [JSON](examples/room/compare.json) |
| `custom` | 品牌定制自由排版 | 色板选中环滑动切换，椅子面料同步变换。 | [Swift](Templates/Custom.swift) |

## 在 macOS 上快速体验

需要 Xcode Command Line Tools。在仓库根目录运行以下命令，首次运行会自动编译原生 Swift 渲染器；内置的 Room 06 虚构项目可完全离线运行：

```sh
bash render.sh --template gallery --lang all --preview --out output/review
bash render.sh --template gallery --lang all --render --out output/films
```

导出完成后可在 `output/films` 中看到四条 1080 × 1920 H.264 MP4 和时间线报告。可用 `--fps 30` 切换 30 帧，用 `--template walkthrough`（或 `showcase`、`compare`、`custom`）切换模板，或用 `--lang ja,ko` 只导出指定语种。

## 替换为你自己的素材

将 [examples/room](examples/room) 复制到工作目录，替换 Logo、产品图、多语种文案与结尾按钮，再通过 `--project` 指定目录：

```sh
bash render.sh --template gallery --project /path/to/project --lang all --check
bash render.sh --template gallery --project /path/to/project --lang ja --fps 30 --render \
  --captions captions/gallery.json --out output/ja
```

预览时加 `--guides` 可叠加平台安全区参考线；加 `--captions` 可输出与画面事件同步的 SRT 字幕；加 `--audio /path/to/file.m4a` 可合入自有配乐。更多参数与视频输入方式见 [模板说明](references/templates.md)。

## 直接对你的 Agent 这样说

> 用我的六组产品图做一条 9:16 竖屏轮播广告。换图时同步更新选中风格和文案，结尾放购买按钮。英文、繁中、日文和韩文用同一条时间线，各导出一条视频。

> 按我的产品系列设计一套新的 9:16 版式：主体满屏展示，底部滑入色号标签，导出英文和日文两个版本。

需要全新构图时，直接基于 [Templates/Custom.swift](Templates/Custom.swift) 修改即可——原生渲染器自带时间轴、Core Text 排版测量、MP4 编码与成片回读，无需浏览器、Python 或 FFmpeg。

## 作为 Agent Skill 安装

```sh
git clone https://github.com/Alexaaaocc/multilingual-vertical-video.git ~/.agents/skills/multilingual-vertical-video
```

[MIT 协议](LICENSE) · [早期渲染器与可选质检脚本](references/legacy.md)
