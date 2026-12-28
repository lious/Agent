# 剪映能力对齐规划索引（2026-12-28）

- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`。本次用 `git ls-remote` 复核，tip 未变。源码取自 `/tmp/agent-src/Agent-feat-studio-foundation-20261125`。
- **能力清单**：`docs/studio/plan/pro-nle-capability-alignment-v1.md` P-001 至 P-032。2026-12-03 的状态表只作起点，下面每项都重新对照了 `6c25c604` 源码和之后的切片文档。
- **状态**：本索引和所列新草稿都是**待 4/4**，未送审，未获通过。只在本地，未写入仓库，未提交，未推送，未编码。
- **编号**：不使用 C31、M40、X34。
- **流程**：`docs/studio/DEVELOPMENT-PROCESS.md`，规划设计 → 审核优化 → 编码 → 测试。

## 一、双总清单（两组都保留，缺一不可）

### 组 A（2026-12-18 五项）

| 项 | 当前状态 | 证据 | 对应草稿 |
| --- | --- | --- | --- |
| A1 Undo/Redo | 部分。U12 只打磨顶栏入口，文档写明不宣称全部完成 | `docs/plans/2026-12-27-slice-u12-transport-undo-redo-polish.md`；部分 Phase 演示规划也写入 `commitProfessional` 历史 | `capability-group-a-remaining-20261228.md`；D2、D7 草稿的审核点 |
| A2 Agent 时间线路由 | 部分。52 个注册能力中，审批卡片未出现 4 个：`timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`、已关闭的 `timeline.caption.explicitSourceCrop` | `timeline_a3_capabilities.dart` 与 `agent_approval_diff_card.dart` 对照；U12 文档记 AG20 后余 11 项 | `capability-group-a-remaining-20261228.md`（只写载荷合同草案，不接线） |
| A3 跨端工程互通与归档 | 部分。归档、交接、Relink 面板已有；互通导出为文本显示，导入为粘贴文本 | `streaming_archive_panel.dart`、`export_rail_taskbar.dart` 的 `ProfessionalInterchangeRail` | `capability-d7-interchange-render-20261228.md`（P-027）、`capability-d8-workspace-interaction-20261228.md`（P-032） |
| A4 后台任务中心 | 部分。任务中心与管线面板已有；长素材波形超过 60 秒直接失败；预渲染不可用时本地标为已缓存 | `background_task_center_panel.dart`、`studio_media_cache_io.dart`、`workbench_session.dart` `runDirtyPreRenders` | `capability-d1-media-cache-20261228.md`（P-002、P-004）、`capability-d7-interchange-render-20261228.md`（P-025、P-026） |
| A5 全量测试 | **暂停**。等功能与 UI 收口后启动。不写成已完成，本轮不编写 | `docs/studio/CURRENT-PROGRESS.md` | 无草稿；保留在本索引 |

### 组 B（其余四项）

| 项 | 当前状态 | 证据 | 对应草稿 |
| --- | --- | --- | --- |
| B1 时间线预览与导出一致 PEC | 未达成。调色页分级结果只用于调色页缩略图和示波器，不进入节目合成器；PEC G54 实时播放规划仍写整体不一致 | `gradedPixels` 只在 `_color` 使用；`docs/studio/preview-export-consistency/g54-live-playback-consistency-plan-20261224.md` | D1（胶片条、波形区间）、D3、D4（节目接线单列）、D5 草稿 |
| B2 美术设计与商业化 UI 工作台 | 部分。12-25 至 12-27 的切片多为深色、触控、播报打磨 | `docs/plans` 中 M、U 系列 polish 切片 | `capability-d8-workspace-interaction-20261228.md`。之前三份界面打磨候选不属于能力对齐，不作为下一步 |
| B3 音频 / 字幕 / 跨端三条专项线收口 | 部分。A28、C30、X33 为诊断与打磨；混音仍是逐轨试听，翻译仍是演示句 | `professional_workbench_controller.dart` `mix()`、`runLocalCaptionTranslate` | `capability-d5-audio-20261228.md`、`capability-d6-caption-20261228.md`、`capability-d7-interchange-render-20261228.md` |
| B4 六端全量可视化交互测试 | **暂停**。每端 ≥10000 条，等功能与 UI 收口后统一落地。不写成已完成，本轮不编写 | `docs/studio/CURRENT-PROGRESS.md` | 无草稿；保留在本索引 |

## 二、P-001 至 P-032 逐项状态

统计：已具备 **0**，部分 **32**，完全缺失 **0**。多项里有演示数据或只读、禁用的部分，下面逐项写明。

| 编号 | 能力 | 状态 | 源码证据（`6c25c604`） | 草稿 | 组 |
| --- | --- | --- | --- | --- | --- |
| P-001 | 真实抽帧 Filmstrip | 部分 | 有缓存时显示真实抽取帧；抽取按整个源文件均匀取样，不含 `sourceInUs`/`rate`；无取消；Web 未注入缓存 | D1 | B1、A4 |
| P-002 | PCM 峰值与缓存 | 部分 | 超过 60 秒抛 `PCM_EXTRACTION_LIMIT`；单级 256 帧桶；绘制整段源峰值，不按片段区间截取 | D1 | B1、A4 |
| P-003 | Proxy 与离线 Relink | 部分（接近具备） | Relink 校验 hash/类型/时长；替换保持结构；导出取母版；Web 无媒体适配器 | D1（只补回归口径） | A3、B1 |
| P-004 | 媒体缓存生命周期 | 部分 | 帧、峰值、代理落盘并可重建；未找到帧/峰值目录的配额、LRU、清理、pin | D1 | A4 |
| P-005 | Ripple/Roll/Slip/Slide | 部分 | 只有 ±1 帧按钮；Ripple 固定出点；步进按 30fps；边缘拖动走 `editClip`，不看专业模式；`syncLock` 固定 true | D2 | A1、B1 |
| P-006 | J/L-cut、音画分离重连 | 部分 | 分离、重连、J/L 按钮已有；J/L 位移固定 ±1/30 秒 | D2 | A1 |
| P-007 | 复合片段与嵌套 | 部分 | 创建复合片段走 NLE；进入子时间线只读；Phase 12 复合片段面板用演示片段，只预览 | D2 | A1、A2 |
| P-008 | 多机位与多类标记 | 部分 | 工具栏多机位音频对齐用真实 PCM；Phase 12 多机位用演示机位，展平不改时间线；会话标记只是时间点 | D2 | A1 |
| P-009 | Bezier 曲线编辑器 | 部分 | 动效页有 `BezierCurveEditorCard`，写入片段 curve 配置；Phase 13 在固定演示轨求值；未见证曲线进入节目合成器 | D3 | B1 |
| P-010 | 统一关键帧模型 | 部分 | motion_fx 有属性 schema；会话准入通道仍只有 opacity、transform2d、gain | D3 | B1 |
| P-011 | Speed Ramp 与音频 | 部分 | 检查器速度曲线写入文档，retime 与节目音频读取曲线；倒放、定格禁用；保调只是请求；Phase 14 为演示规划器 | D3 | B1、B3 |
| P-012 | 蒙版与跟踪 | 部分 | 动效页有形状、羽化、反转参数；检查器蒙版是占位元数据，不渲染；Phase 13 用演示蒙版；无 AI 权重 | D3 | B1 |
| P-013 | 三段 LUT | 部分 | 调色页三段只有 identity/warm，warm 为写死映射；序列文件 LUT 可进节目帧，但不是三段 | D4 | B1 |
| P-014 | 色轮、HSL/RGB 曲线 | 部分 | Lift/Gamma/Gain 各一个标量滑条；HSL 只有色相；亮度曲线只有 linear/contrast | 色轮：最新为 `candidate-color-wheels-capability-20261228-r4.md`（R4 已获字幕导出、音频、跨端、美术设计 4/4 通过，正在按 R4 编码）；其余：D4 | B1、B2 |
| P-015 | 四类示波器 | 部分 | 四种示波器已有；采样为 filmstrip 缓存 `frameCount: 1` 的 64 宽缩略图，不跟随播放头 | D4 | B1 |
| P-016 | HDR 色彩管理 | 部分，实屏资格受阻 | HDR 面板为数值预览；无 HDR 实屏、硬编、交付证据 | D4 | B1 |
| P-017 | 多轨 Mixer 与自动化 | 部分 | 每轨只取第一个有 PCM 的片段试听，非时间线离线混音；未连接设备输出 | D5 | B3、B1 |
| P-018 | EQ / 压缩 / 降噪 | 部分 | eq/compressor/gate 为开关，默认参数；Phase 13 效果链为演示规划器；无音频降噪结果 | D5 | B3 |
| P-019 | Auto-Ducking 与节拍标记 | 部分 | 双路真实 PCM 闪避开关已有；Phase 15 用固定演示区间；节拍检测用真实 PCM，但直接写入标记，无确认 | D5 | B3 |
| P-020 | LUFS / true-peak | 部分 | 节目声音可选 true-peak limiter，默认关闭；未见两遍 LUFS 标准化接入导出 | D5 | B3、B1 |
| P-021 | 字级时间戳高亮 | 部分 | 有 `asrWords` 时用 ASR 词级时间，否则均分；demo 注入 Whisper，但 `/workspace/models` 不存在；无逐字时间编辑 | D6 | B3 |
| P-022 | 双语字幕 | 部分 | 副字幕手工输入；Phase 9 翻译写死演示句，不写入 `secondaryText` | D6 | B3 |
| P-023 | 动态花字与排版 | 部分 | 样式缩略图和 karaoke/bounce/typewriter 已有；与节目字幕绘制是否同一套样式无直接证据 | D6 | B3、B1 |
| P-024 | SRT/VTT/ASS 互通 | 部分 | 三格式预览与边车诊断已有；ASS 需字体策略；损失清单未在导出旁列出 | D6 | B3 |
| P-025 | 渲染队列 | 部分 | 队列控制与桌面 Ffmpeg 执行器已有；队列在内存中，未见重开恢复 | D7 | A4、B1 |
| P-026 | Smart Render Cache | 部分 | 预渲染不可用时把脏区标为 valid 并写 `mem://`；指纹不含 professional 调色、动效、字幕配置 | D7 | A4、B1 |
| P-027 | OTIO/FCPXML/EDL | 部分 | 导出为可选中文本，导入为粘贴；Phase 12 审计用合成压力数据 | D7 | A3、B3 |
| P-028 | 硬件编解码与崩溃恢复 | 部分，设备资格受阻 | 执行器用 libx264；Phase 11 为演示探测；崩溃恢复用演示日志，不恢复队列 | D7 | A4 |
| P-029 | 快捷键方案 | 部分 | 四套预设可选；无逐条改键、导入导出；核心支持 override 但界面未用 | D8 | B2 |
| P-030 | 工作区布局保存 | 部分 | 五个内置预设只切换栏目和页签；无命名布局保存与恢复 | D8 | B2 |
| P-031 | 触控板与移动端手势 | 部分，真机受阻 | 手势协调器用于触控修剪预览；时间线缩放靠快捷键；无真机证据 | D8 | B2、B3 |
| P-032 | 跨端能力协商与无障碍 | 部分，真机受阻 | 各端口有诚实降级文案；无统一能力表；无读屏真机证据 | D8 | B3、A3 |

## 三、本地草稿清单

| 文件 | 覆盖 | 组 | 状态 |
| --- | --- | --- | --- |
| `capability-d1-media-cache-20261228.md` | P-001–P-004 | B1、A4、A3 | 待 4/4，未送审 |
| `capability-d2-editorial-20261228.md` | P-005–P-008 | A1、B1、A2 | 待 4/4，未送审 |
| `capability-d3-motion-mask-20261228.md` | P-009–P-012 | B1 | 待 4/4，未送审 |
| `capability-d4-color-scopes-hdr-20261228.md` | P-013、P-014 其余、P-015、P-016 | B1、B2 | 待 4/4，未送审 |
| `capability-d5-audio-20261228.md` | P-017–P-020 | B3、B1 | 待 4/4，未送审 |
| `capability-d6-caption-20261228.md` | P-021–P-024 | B3、B1 | 待 4/4，未送审 |
| `capability-d7-interchange-render-20261228.md` | P-025–P-028 | A3、A4、B3、B1 | 待 4/4，未送审 |
| `capability-d8-workspace-interaction-20261228.md` | P-029–P-032 | B2、B3、A3 | 待 4/4，未送审；P-029 部分与专项稿重叠 |
| `capability-group-a-remaining-20261228.md` | 组 A 五项核对 | A1–A5 | 待 4/4，未送审 |
| `candidate-color-wheels-capability-20261228-r4.md` | P-014 分通道色轮 | B1、B2 | R4 已齐 4/4，正在编码 |
| `candidate-custom-keymaps-p029-20261228.md` | P-029 自定义快捷键（另一份更细的 R1） | B2、A1 | 已送 4/4 只读审核。P-029 以这份专项稿为准，D8 的 P-029 只作现状说明 |
| `candidate-*-polish.md` 三份 | 界面打磨 | B2 | 不是能力对齐，不作为下一步 |

## 四、不能规划为可实现或受阻的部分

- **P-016 HDR 实屏与交付资格**：需要 HDR 显示器和交付链路证据，云端 Linux 无法取得。只规划元数据和明示。
- **P-028 硬件编解码**：需要各系统驱动和设备证据。只规划诚实显示软件编码。
- **P-031、P-032 真机手势、读屏、触控资格**：需要 macOS、iOS、Android 真机证据。
- **P-012 AI 蒙版、P-021 ASR、P-022 翻译**：`/workspace/models` 不存在，模型权重缺失。只规划不可用提示和人工路径，不下载模型。
- **Agent `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`**：缺载荷定义或进入路径。只写合同草案，不接线，不伪造载荷。
- **组 A 第 5 项全量测试、组 B 第 4 项六端全量可视化交互测试**：按既有规则暂停。

## 五、本轮没有做的事

没有送审任何新草稿，没有联系其他协助角色，没有改仓库，没有提交或推送，没有编码。
