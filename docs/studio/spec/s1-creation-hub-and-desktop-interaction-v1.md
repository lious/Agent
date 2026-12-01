# S1 — Creation hub, desktop interaction, and feature placement v1

Protocol for Increment 4.91 / ADR 0374. This is a code-layer product
shell. It does not mark I-055, I-061, or I-035 complete and does not
rewrite FoundationApp.

## 1. Creation home — three layers, no engineering dump

The home screen (`CreationHubScreen`) is organized strictly in three
layers. Increment 4.72–4.89 settings, diagnostics, and compliance
panels must not be tiled here.

| Layer | Contents |
| --- | --- |
| Hero | Primary CTA 「开始创作（视频剪辑)」; parallel 「图像编辑与擦除」 and 「AI 脚本成片」; compact / collapsible official scene wizards `marketing` / `display` / `story` / `script`. |
| Mid | High-frequency creation shortcuts: 智能字幕, 音频分离与响度, 抠图与局部擦除, 画质/HDR 色彩, 模板玩法. A shortcut creates or opens a draft and focuses the matching workbench drawer (templates stay on the hub). |
| Body | 我的草稿箱: search, kind filter, create, rename, duplicate, confirm-delete, double-click or context-menu Open to enter the workbench. |

Side / top navigation on desktop: 创作, 草稿, 模板, 设置与能力. The
settings item opens the capability center; it does not dump those
panels onto the home body.

## 2. Official three-way placement of 12+ feature entries

| Entry | Surface |
| --- | --- |
| 开始创作 / 图像编辑与擦除 / AI 脚本成片 | Creation hub |
| Scene wizards `marketing` `display` `story` `script` | Creation hub |
| 智能字幕, 音频分离与响度, 抠图与局部擦除, 画质/HDR, 模板玩法, 草稿箱 | Creation hub (shortcuts navigate into the drawer where noted) |
| AI 执行工作台 | Workbench drawer |
| 音频响度与限幅 | Workbench drawer |
| HDR 色彩 | Workbench drawer |
| 3D 预览 | Workbench drawer |
| QA 与局部擦除 | Workbench drawer |
| 跨端协作冲突 | Workbench drawer |
| 模型包管理 | Settings and capability center |
| 硬件编解码诊断 | Settings and capability center |
| 订阅与付费墙 | Settings and capability center |
| 云端额度与任务队列 | Settings and capability center |
| 多语言 / RTL / 无障碍 | Settings and capability center |
| 发布合规预检 | Settings and capability center |

The workbench drawer shows at most one selected official panel at a
time. It never tiles all twelve panels.

## 3. `StudioPlatformUxProfile`

| Kind | Modifier | Pointer splitters & shortcut badges | Distinct chrome |
| --- | --- | --- | --- |
| `macOSDesktop` | `⌘` (`LogicalKeyboardKey.meta`) | Yes | Local draft directory and local model / hardware capabilities visible in settings. |
| `linuxDesktop` | `Ctrl` (`LogicalKeyboardKey.control`) | Yes | Local model-pack and hardware-codec probe entries visible in settings. |
| `webDesktop` | Host: macOS Web uses `⌘`, other desktop browsers use `Ctrl` | Yes | Banner 「浏览器草稿（IndexedDB）」; cross-device handoff entry; native-only weight download / hardware passthrough stowed in settings with a Web-boundary note; no inert native-only buttons on the home screen. |
| `mobileCompact` | Badges hidden | No (splitters hidden) | Used for iOS / Android and for width `< 720`. Bottom navigation 创作 / 草稿 / 模板 / 设置. Large touch CTAs. |

Windows native desktops follow the Linux Control map via
`linuxDesktop`. Layout breakpoints: wide ≥ 1280, medium 960–1279,
narrow 720–959, compact < 720. All four must layout without
RenderFlex overflow.

## 4. Desktop shortcuts and pointer contract

Defined in `desktop_interaction.dart`. Primary modifier is platform
aware and overridable in tests. While an `EditableText` / `TextField`
is focused, single-key shortcuts (`Space`, `J`/`K`/`L`, `S`, `I`/`O`,
`Backspace`/`Delete`, `?`) and text-editing conflicts (`⌘/Ctrl+A`,
`⌘/Ctrl+Z`) must not trigger timeline actions. `⌘/Ctrl+S`,
`⌘/Ctrl+E`, `⌘/Ctrl+N`, and view shortcuts remain available.

Transport: `Space`, `J`/`K`/`L`, arrows, `Shift+arrows`, `Home`/`End`,
`I`/`O`. Edit: undo / redo (`⌘/Ctrl+Z`, `⌘/Ctrl+Shift+Z`, `Ctrl+Y`),
split (`⌘/Ctrl+B` or `S`), delete, select all, `Esc`, save, export,
new draft. View: zoom `⌘/Ctrl+=` / `-` / `0`, cheatsheet `?` or
`⌘/Ctrl+/`.

Pointer: hover cursors (`click`, `resizeColumn`, `resizeRow`,
`grab`); `⌘/Ctrl` + wheel zooms the timeline; `Shift` + wheel pans;
right-click menus on draft cards and clips; ruler click-drag scrubs
the playhead; double-click a draft opens the workbench; double-click
a splitter resets layout.

## 5. Honesty

Badge: `code-layer creation hub / desktop shell`. Official I-055,
I-061, and I-035 remain planned or otherwise unchanged.
`FoundationApp` and `WebStudioApp` constructors stay intact for
frozen tests. New libraries import no `dart:io`.
