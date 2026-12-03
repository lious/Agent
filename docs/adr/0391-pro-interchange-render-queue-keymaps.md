# ADR 0391 — 工程互通、渲染队列、缓存与快捷键核心

- 状态：Accepted（Increment 5.08 / Phase 5F 核心切片；自动缓存生产接线仍受下述已知缺陷阻挡）。
- 来源：`63e51f3ac9e07bbeaffac95f5592477440d3045a`；唯一父提交 `82a9994f94091748ac29e522fb623f150224a454`。
- 集成位置：Increment 5.07 / ADR 0390 之后；本笔仅本地提交，不推送。

## 决策与最小合并

新建 `studio_interchange` 纯 Dart 包：中立时间线模型，OTIO JSON / FCPXML 1.11 / CMX3600 EDL 受支持子集的确定性导入导出，结构化 InterchangeWarning 损失报告；内存 RenderQueueManager（预设、优先级+FIFO、暂停/恢复/取消/重试及进度通知）；SmartRenderCache（fingerprint、脏区间、复用和 LRU）；KeymapPresetCatalog（defaultStudio / jianyingStyle / premiereStyle / resolveStyle，平台化 Cmd/Ctrl 映射、覆盖、JSON、冲突检测）。

唯一上下文冲突是根 `pubspec.yaml` workspace 列表：从 5.07 HEAD 的 JSON 恢复全部原字段及 152 个现有成员，仅追加 `packages/studio_interchange` 为第 153 个成员；保留 media_cache 与 motion_fx。包内全部 25 个文件与冻结源提交逐字节一致，没有借解决冲突改写源实现或测试。

## 诚实边界

这是 Phase 5F 核心引擎与契约，不是默认工作台 UI 总装配：尚未挂载工程导入导出界面、渲染队列面板、设置页快捷键预设选择器，也未把预设绑定替换进既有 StudioShortcutMap。交换格式不承诺任意外部工程的无损互通或外部商业软件端实测兼容，未支持字段/轨道/效果需遵守结构化 warning；内部往返测试不是第三方应用认证。

RenderQueueManager 是内存状态机，不自行调用编码器；H.264 / ProRes / WebM / Audio-only 是参数预设，不代表这些编码器可用、商业许可合格或已有成片导出。SmartRenderCache 管理区间及 opaque payloadRef，不自行渲染媒体或持久化磁盘；fingerprint 不是安全摘要。GPU/硬件编码、崩溃后队列恢复、真实媒体调度及多端实际快捷键事件接线均未据此宣称完成。实际增量 5.08 与原规划 Phase 5F 的计划编号分离登记，冻结规划/台账不改。

### 只读审阅额外发现：缓存指纹拼接歧义（待修复）

除指定测试外额外运行了独立复现：相同 sourceContentHash=`same`，参数 A=`{'a':'b,c=d'}` 与参数 B=`{'a':'b','c':'d'}` 都产生 fingerprint `0640787583913218`。原因是参数 key/value 直接用 `=` / `,` 拼接，缺少转义或结构化 canonical 编码；这不是随机哈希碰撞，而是不同输入被编码成同一串。任意字符串参数下可能错误复用缓存。

遵守本次“包内文件与源提交逐字节一致”要求，未就地改源包、未篡改测试遮盖；该缺陷作为本地审阅结果明确保留。**在默认工作台启用自动缓存复用之前，应以独立后续修复采用无歧义的结构化/长度前缀编码，并增加上述不相等断言的回归测试。** 本次测试通过不等于该缺陷消失，不能据此宣称生产缓存正确性已完成。

## 父级联合验证

工具链：`PATH=/workspace/toolchains/flutter/bin:$PATH`。

| 验证 | 实际结果 |
| --- | --- |
| `dart analyze packages/studio_color_hdr packages/studio_nle_ops packages/studio_interchange packages/studio_motion_fx packages/studio_audio_dsp packages/studio_document` | 0 issues |
| `dart test packages/studio_color_hdr` | 33/33；5.06 独立验证同样通过 |
| `dart test packages/studio_nle_ops` | 35/35；5.07 独立验证同样通过 |
| `dart test packages/studio_interchange` | 46/46 |
| `flutter analyze packages/studio_media_cache packages/studio_editor_ui apps/studio_demo apps/studio_web` | 0 issues |
| 阶段 Python 护栏 | 46/46 |
| studio_web: `flutter build web --debug --output /tmp/studio-web-build-5.08` | exit 0，Wasm dry run 通过；不是 Wasm 运行时验收 |
| studio_demo: `flutter build linux --debug` | exit 0，产物不提交 |

Python 模块：tools.tests 下 test_pro_nle_5c_motion_fx、test_pro_nle_5a_proxy_relink、test_pro_nle_5a_media_cache、test_pro_nle_capability_alignment、test_s1_live_preview_and_pro_timeline、test_s10_cast_scenes_nle_persistence、test_prefab_character_scenes、test_s10_prefab_library_shell_wiring、test_prefab_asset_expansion、test_packable_prefab_asset_library、test_s10_creation_hub_desktop_interaction。本笔按指定阶段核验，不将上述 46 项写成历史全量 Python 或未过滤原生 UI 套件全部通过；已有全量边界保留于 ADR 0388。

## 来源与冻结红线

三份源克隆的分支、干净状态、HEAD、唯一父提交、作者及提交者均符合指定值。整个 color_hdr / interchange 包与 nle_ops/lib 无 `dart:io` 导入；NLE 新测试读取已有 fixture 的 IO 不扩散到核心库。全部重放包文件与源提交一致，原有测试未修改。无 build/模型权重/其他助手源克隆变更。

- LICENSE.core SHA-256：`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`。
- SQLite user_version=9；studio_store.dart SHA-256：`ef14a0b4b2310d7f04ffaa17e384a73696cb1d769d717f51c3ba66b8ed912367`。
- task-status.json SHA-256：`5a3caccd508f1784e097fe20744fcfc28e5cd01a7d5a20294a3433bfb93ae545`；87 项 0/62/12/13。
- multidevice-status.json SHA-256：`7245d9b5431cd5041369bd91df581cae11235bead8f4639df9b5ff85dd75dd13`；XD 0/8/1/1。
- 三笔作者/提交者统一 `Grok Bot <grok-bot@example.invalid>`；不 amend、不 force-push、不合 main。

完整日志和缓存歧义复现脚本位于 `/workspace/pro-engine-506-508-notes/`。
