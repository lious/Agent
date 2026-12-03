# ADR 0383 — 专业剪辑能力对齐规划

Increment 5.00 · 2026-12-03（Asia/Shanghai）

状态：接受规划分层；仅文档与护栏交付，后续能力尚未实施。

## 背景与事实

用户要求“规划对齐专业剪辑能力”。基线
`8915f73bad9fd930b811251de4ca42c158e7521f` 已有 NLE 语义、DSP/HDR 数值、
代理/音频受限媒体路径、默认壳交互和参考实时预览。
默认壳 Filmstrip 仍是非解码参考瓦片，波形需要真实 PCM 注入；不能把已有 UI
描述成专业媒体管线已经贯通，也不能抹掉更早 SDK/Foundation 的真实媒体核心。

## 决策

采用 [专业剪辑能力对齐规划](../studio/plan/pro-nle-capability-alignment-v1.md)：
八大能力域、32 个独立 P 定义，分别记录已有核心、契约/界面缺媒体管线、
原规划未给独立验收的新缺口、真机/付费/许可边界。四份主审阅归档的选择和
不确定性在规划来源表公开，不伪称核验了未提供的外部四份 Page。

Phase 5A–5F 对应 Increment 5.01–5.12，优先 Phase 5A：
- 5.01：真实视频抽帧胶片条、真实 PCM 提取和多分辨率峰值缓存，接入默认壳；
- 5.02：代理切换、离线媒体重连、cache 配额/失效/重开，复用现有 SDK/媒体底座。

后续依次推进专业结构编辑、曲线/蒙版/跟踪、调色示波器/HDR、混音字幕、
队列/互通/多端工作区。不因云端缺少真机而停止纯代码工作；也绝不把云端合成
测试通过变成设备、听感、HDR 外观、商业授权或真实多设备资格。

## 与冻结台账隔离

原 87 项保持 complete/partial/planned/blocked = **0/62/12/13**；
XD 保持 **0/8/1/1**。P 索引不加入旧台账计数，不改 I/V/XD 状态或
remainingAcceptance；邻接映射不扩写旧验收合同。冻结测试、LICENSE.core、
SQLite `userVersion = 9`、代码、权重与 build 文件均不改。

## 后果和风险

优点：先连通真实媒体/正式文档真值，复用现有实现，不重复造一套假 NLE；
每阶段有自动门禁与明确的拒绝/降级提示。成本：专业范围较大，分阶段需按通过的
子集开放，未通过项继续列未交付。交换格式不承诺全效果无损，Web codec 不支持
不得静默换云服务，HDR/硬编/模型质量保持独立资格门禁。

## 核验记录

- 新规划护栏 7/7 通过；历史 4.91–4.99 Python 护栏 30/30 通过，合计 **37/37**，exit 0。
- 运行模块：`test_pro_nle_capability_alignment`、`test_s1_live_preview_and_pro_timeline`、
  `test_s10_cast_scenes_nle_persistence`、`test_prefab_character_scenes`、
  `test_s10_prefab_library_shell_wiring`、`test_prefab_asset_expansion`、
  `test_packable_prefab_asset_library`、`test_s10_creation_hub_desktop_interaction`。
- 两份台账完整字节 hash 与基线一致（包含全部 remainingAcceptance），计数及逐项状态汇总一致；
  LICENSE.core SHA-256 为 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`；
  studio_store.dart 全文件 hash 不变，最高迁移为 9。
- 仅新增规划、ADR 与护栏三个文件，无现有代码/测试/规划/台账修改，无 build/权重。
- 本次不运行 Flutter、媒体性能、GPU/硬编或真机验收；规划内容和历史基线不视作这些验收已通过。
- 运行日志保留 `/workspace/pro-nle-plan-notes/python-guardrails.log`（Asia/Shanghai）。
