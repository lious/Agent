# ADR 0392 — 默认专业工作台 UI 总装配与缓存指纹消歧

- Increment: **5.09**
- 状态：Accepted（本地提交；不自动推送）
- 日期：2026-12-03，Asia/Shanghai
- 基线：`86bb6e5546012e93619dc1b389b86f32edb7e1e3`
- 关联：ADR 0383、0388–0391；`pro-nle-capability-alignment-v1.md` Phase 5B–5F。

## 决策与真实入口

不能把独立引擎库或未挂载组件称为默认产品体验。本次在默认
`DesktopWorkbenchShell` 及设置中心实际挂载下列入口；保留原四区布局、
基础检查器、预制素材、已有快捷键及高对比主题。窄屏把工程互通、渲染队列、
快捷键速查收入“更多专业工具”，不挤占 400px 顶栏。

| 阶段 | 默认 UI 入口 | 实际执行与状态 |
| --- | --- | --- |
| 5B | 时间线专业工具栏：选择 / Ripple / Roll / Slip / Slide、±1 帧、音画分离重连、J/L-cut、复合片段、多机位对齐 | `ProfessionalNleAdapter` 构造并验证工程，调用真实 `NleEngine`；发布前验证核心 inverse 的 canonical JSON 恢复一致，随后原子写入会话历史。显式补齐间隙；导入音轨类型不靠 ID 猜测。未绑定真实素材元数据的参考片段、锁定、越界和非相邻约束明确拒绝，不伪造素材哈希。多机位使用已提供 PCM 的互相关结果并检查负时间/碰撞。 |
| 5C | 右侧“动效”：已存在的 `BezierCurveEditorCard` / `MotionFxInspectorPanel`、变速预设、倒放/定格/保调、形状/羽化/反转、调节图层 | 与当前选中片段关联；调用现有曲线、重映射、蒙版及图层栈求值器。配置纳入草稿 JSON 与共享 Undo/Redo；不是 GPU 渲染器或已实现的 AI 跟踪推理。 |
| 5D | 右侧“调色”：三段 LUT、Lift/Gamma/Gain、HSL、亮度曲线、真实帧采样、四类示波器 | 真实缓存 PNG 经 Web-safe `dart:ui` 解码后，执行 `ThreeStageLutPipeline` / 色轮 / HSL / 曲线和 `VideoScopesAnalyzer`；CustomPainter 显示 Waveform / Parade / Vectorscope / Histogram 与处理后像素。无真实像素时明确空态，不拿参考胶片伪造示波器。 |
| 5E | 右侧“混音”“动态字幕” | 推子/声像、EQ/压缩/噪声门、双路自动闪避通过真实 `AudioMixerGraph` / DSP 求值；`BeatMarkerDetector` 检测结果落为可撤销时间线标记且保留区间外既有标记。双语手工文字进入字级时间戳、动态高亮、双语模型及 SRT/VTT/ASS 格式引擎。 |
| 5F | 顶栏“工程互通”“渲染队列”；设置中心“快捷键方案” | OTIO/FCPXML/EDL 导出、文本导入、往返预览、结构化损失警告与可撤销中立时间线导入。`RenderQueueManager` 真实入队/暂停/恢复/取消/重试；`SmartRenderCache` 实际查询而非虚构命中。4 套 `KeymapPresetCatalog` 方案及平台显示、冲突检测、精确修饰键匹配和输入框防误触。 |

### 共享状态、持久化与安全回退

新增 `ProfessionalWorkbenchController` 是会话的 Web-safe 适配层，不是另一套持久化服务。
按片段保存的动效、调色、字幕与全局混音/快捷键配置通过
`professional` JSON 字段加入既有草稿快照；旧草稿不需要迁移，仍可恢复。
`commitProfessional` 一次提交可同时修改可视时间线、轨道、标记和对应核心工程；
Undo/Redo 恢复完整快照，包括全轨分割原有的备用快照路径。
真实解码像素和 PCM 是临时输入，不嵌入草稿，不把波形峰值当 PCM。

## CacheFingerprint 碰撞修复

ADR 0391 所记载的 `{'a':'b,c=d'}` 与 `{'a':'b','c':'d'}` 参数碰撞来自
分隔符拼接。改为版本化结构的 canonical JSON：递归按键名排序并使用 JSON
字符串转义，保留效果数组的顺序，分离参数与导出配置的域。版本 2 有意使旧缓存键失效。
没有新增依赖或原生 IO。原有 64-bit FNV 指纹不是密码学哈希；本次修复的是编码歧义，
不声称消灭有限位哈希理论碰撞或可作为安全认证。
回归覆盖逗号、等号、空字符串、JSON 外观字符、控制符、Unicode、键插入顺序和效果顺序。

## 诚实边界（未因 UI 挂载而消失）

1. 调色/示波器是用户触发的 CPU 缩略图像素采样，不是实时 GPU 全分辨率视频流。
   动效/蒙版/变速/保调配置与模型求值不等于已接通实时合成、光流/AI 分割或导出编码。
2. 混音目前是已提供源 PCM 的逐通道试听求值，不冒充已经完成时间线时域对齐的最终母带。
   `ProfessionalPcmLoader` 可由宿主注入真实解码委托；缺少委托/输入时明确提示。
   未连接设备播放、硬件麦克风和实时音频输出；峰值缓存不能反推出真实 PCM。
3. 字幕使用手工输入与均分字级时间戳；不声称执行 ASR 或自动翻译。
   ASS 必须显式提供实际字体准入策略；默认入口无策略时展示真实拒绝原因，而非伪造字体可用性。
4. 交换是中立时间线元数据互通。动效、混音、字幕等尚未完整映射的高级状态与离线媒体有显式提示；
   不宣称无损完整工程打包。导入后媒体仍需重连。
5. 渲染队列真实管理状态，默认没有注入编码执行器：“开始”进入明确失败，支持重试；
   不伪造输出文件、完成状态或缓存载荷。H.264 / ProRes / WebM / 纯音频预设不代表编码器可用或商业许可。
6. 快捷键方案中未接通的动作显示明确提示；不是因为有预设描述就宣称全部外部软件行为已复制。
7. 本次新增库与 Web 可达专业界面没有原生 IO import，Web debug 可编译。
   **不宣称整个历史 `studio_editor_ui` 包零 IO**：基线桌面旧入口
   `studio_editor_ui.dart` 与 `resource_preservation_panel.dart` 已含原生 IO，保持原样，
   本次仅在旧入口增加导出，没有向 Web 引入它们。生成的 `.dart_tool` 插件注册文件不是源码。
8. 未改变真机、商店、商业接口、硬件编解码、GPU、AI 模型与公开冻结验收状态。

## 核验记录

最终实跑日志已于 2026-12-03（Asia/Shanghai）核对，所有下列命令均 exit 0。仅声明定向回归，不声明历史未过滤原生媒体测试全部通过。日志保存在盒子 `/workspace/pro-workbench-509-notes/verified-*`，不提交临时日志。

| 检查 | 结果 |
| --- | --- |
| `dart analyze packages/studio_interchange` | **0 issues，exit 0** |
| `dart test packages/studio_interchange` | **48/48 全绿**（含 2 项新增指纹回归） |
| `flutter analyze packages/studio_editor_ui apps/studio_demo apps/studio_web` | **0 issues，exit 0** |
| editor: `flutter test test/professional test/motion_fx_authoring_test.dart test/workbench test/prefab` | **178/178 全绿**：新 professional 30 项 + 原定向 148 项 |
| `apps/studio_demo`: `flutter test` | **41/41 全绿** |
| `apps/studio_web`: `flutter test` | **16/16 全绿** |
| 11 个阶段 Python 护栏模块 | **46/46 全绿** |
| `apps/studio_web`: `flutter build web --debug --output /tmp/studio-web-build-5.09` | **exit 0** |
| `apps/studio_demo`: `flutter build linux --debug` | **exit 0** |

新增回归文件：`test/professional/{professional_controller_test,professional_nle_adapter_test,professional_panels_test}.dart`
（16 控制器 + 6 NLE 适配器 + 8 默认工作台 Widget）；另有 interchange 2 项指纹回归。
测试使用显式 fixture / 测试 PCM / 测试像素，不在生产缺失媒体时生成假样本。
收口测试发现并修复实际工程时长与显式间隙合同、音轨类型保留、区间外标记保留、
ASS 字体策略拒绝时的安全预览，以及窄屏顶栏溢出，未删减冻结回归断言。

### 冻结红线

- `LICENSE.core` sha256：`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`。
- 公开台账 sha256：`5a3caccd508f1784e097fe20744fcfc28e5cd01a7d5a20294a3433bfb93ae545`；计数 **0/62/12/13**。
- XD 台账 sha256：`7245d9b5431cd5041369bd91df581cae11235bead8f4639df9b5ff85dd75dd13`；计数 **0/8/1/1**。
- `studio_store.dart` sha256：`ef14a0b4b2310d7f04ffaa17e384a73696cb1d769d717f51c3ba66b8ed912367`；SQLite **user_version = 9**。
- 冻结 `remainingAcceptance`、既有测试、`FoundationApp` / `WebStudioApp` 构造签名未改；
  无构建产物或权重入库，未触碰任何独立助手源克隆。
- 本次仅生成一笔 `Grok Bot <grok-bot@example.invalid>` 本地提交，交父级核对后普通推送。
