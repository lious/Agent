# Phase 6 · 创作者工作流扩展规划 v1

Increment 5.10 / ADR 0393 同期规划 · 2026-12-03（Asia/Shanghai）

> **规划文档，不是功能交付或上架资格。** 审阅基线为 `3519cef`（5.09）+
> 本增量落地的真实本地 FFmpeg 渲染队列。冻结台账 `0/62/12/13` 与 XD `0/8/1/1`
> 不被本规划篡改。

## 1. 为什么是现在

5.01–5.09 已把专业剪辑引擎、默认工作台装配与真实抽帧/波形/代理/Relink 接到
Linux + Web（Web 保持零 `dart:io`）。5.10 首次让批量渲染队列能在桌面端真实出片
并命中智能缓存。创作者下一步要的不是更多“面板摆件”，而是能缩短成片时间、
适配多平台、并在协作中留下可追溯证据的工作流。

审阅口径：`docs/studio/plan/pro-nle-capability-alignment-v1.md`、已落地 ADR
0383–0392、以及 YouTube / TikTok / Reels / Shorts / 播客 / 教程的共性痛点
（竖屏重构图、响度拒收、气口冗余、品牌一致性、审片往返、导出不可复现）。

## 2. 六大高价值方向（可分期落地）

每项给出：痛点、现有可复用资产、拟议 Increment、可自动验证点、诚实边界。

### 6.1 文本剪辑与智能粗剪（Text-Based Editing）

- **痛点**：口播/教程素材气口与口癖冗长，手工 ripple 删除成本高。
- **复用**：`studio_document` 字级时间戳 / 动态字幕；`studio_audio_dsp`
  能量与节拍检测；`studio_nle_ops` Ripple/Extract。
- **拟议**：Increment **6.01–6.02**
  - 6.01：基于音频能量的静音/气口候选检测 → 可撤销 ripple 删除清单（非 ASR）。
  - 6.02：挂接已有字级字幕做“删字即删画面”（仅当字级时间戳存在；无 ASR 不伪造）。
- **验证**：合成 sine+静音 fixture 的检测阈值/假阳性上限；删除前后
  ProjectDocument canonical hash 往返；无字幕时 UI 明确降级。
- **边界**：云端不声称通用语音识别或说话人分离已完成。

### 6.2 多平台智能重构图与安全区（Auto-Reframe）

- **痛点**：16:9 主片难快速产出 9:16 / 1:1，平台 UI 遮挡标题。
- **复用**：运动跟踪路径契约（5.05）、调节图层、代理分辨率切换（5.02）。
- **拟议**：Increment **6.03**
  - 裁切框关键帧 + 平台安全区叠层（Shorts/TikTok/Reels/X）。
  - 先做规则/跟踪路径驱动，不宣称通用 AI 主体检测已上线。
- **验证**：固定测试片中心/边缘主体的裁切矩形 golden；安全区对比度 AA；
  导出 metadata 记录目标画幅。
- **边界**：无真机商店截图验收前，不得标记 I-xxx 完成。

### 6.3 广播与平台响度标准化（LUFS / True Peak）

- **痛点**：YouTube / Podcasts / EBU 拒收或听感跳变。
- **复用**：4.83 `loudness_meter` / `true_peak` / `limiter` / `normalizer`；
  5.10 真实 FFmpeg 导出可挂预处理滤镜。
- **拟议**：Increment **6.04**
  - 预设：YouTube −14 LUFS、Apple Podcasts −16、EBU R128 −23；两遍测量 + 限幅。
  - 默认工作台“混音”页一键应用，导出队列写入同一 fingerprint。
- **验证**：已知响度 WAV fixture 的集成测量误差阈值；限幅后 true-peak 上限；
  与 SmartRenderCache 指纹联动。
- **边界**：测量数值 ≠ 已获各平台内容审核通过。

### 6.4 品牌套件与参数化动态图形模板（Brand Kit）

- **痛点**：跨项目片头/字幕/Logo 不一致，重做成本高。
- **复用**：339 条 CC0 预制库、花字样式、创作首页模板入口、草稿持久化。
- **拟议**：Increment **6.05**
  - Brand Kit：色板/字体策略/Logo 水印/片头片尾槽位。
  - 参数化标题卡（MOGRT 风格 JSON，非 Adobe 二进制兼容宣称）。
- **验证**：套用前后工程 diff；缺字体策略时 ASS/烧录拒绝；CC0/授权字段不漂洗。
- **边界**：不实现商业模板市场，不抓取第三方品牌资产。

### 6.5 帧级审片批注与工程快照 Diff

- **痛点**：远程协作靠聊天时间码对不齐，版本回滚靠猜。
- **复用**：时间线 markers、草稿 JSON、`studio_interchange` 警告模型、CAS/revision。
- **拟议**：Increment **6.06**
  - 时间码锚定批注（作者/状态/附件 hash）。
  - 工程快照列表 + canonical JSON diff + 一键回滚（媒体仍需 Relink）。
- **验证**：批注 Markdown/JSON 导出 roundtrip；快照 diff 对故意改动的 clip 命中；
  回滚精确恢复 professional + timeline。
- **边界**：不是完整 OTIO 协同服务器；不替代付费云审片。

### 6.6 真实媒体时间线 Filtergraph 编译器

- **痛点**：5.10 已能按素材裁剪拼接出片，但多轨转场/变速/LUT/音量包络/字幕烧录
  仍未编译为单条可复现的 `filter_complex`。
- **复用**：NLE 文档、调色 LUT、混音自动化、字幕导出、FfmpegRenderExecutor、
  SmartRenderCache。
- **拟议**：Increment **6.07–6.08**
  - 6.07：确定性 compiler（输入：正式 ProjectDocument 切片；输出：argv + 图谱说明）。
  - 6.08：接入渲染队列；失败时保留 FFmpeg stderr 与部分产物清理策略。
- **验证**：多 clip + dissolve + gain 自动化的 argv golden；二次同指纹缓存命中；
  Web 仍走 Unavailable 边界。
- **边界**：compiler 覆盖声明必须列出未支持算子；禁止“导出成功即全特效已烧录”的暗示。

## 3. 分期路线（Increment 6.01–6.08）

| Increment | 主题 | 端 | 自动验证重心 |
| --- | --- | --- | --- |
| 6.01 | 气口/静音粗剪候选 | Linux+Web 模型；桌面可听预览可选 | DSP 检测 + ripple 往返 |
| 6.02 | 字级删字删画面 | 同上 | 有/无字幕双路径 |
| 6.03 | 重构图与安全区 | UI Web 安全；导出桌面 | 裁切 golden + AA |
| 6.04 | LUFS 预设进导出 | DSP Web 安全；FFmpeg 桌面 | fixture 响度误差 |
| 6.05 | Brand Kit 模板 | 全端配置；字体策略诚实 | diff + 拒签 |
| 6.06 | 审片批注与快照 | 全端 JSON | export/diff/rollback |
| 6.07 | Filtergraph compiler | 纯 Dart | argv golden |
| 6.08 | Compiler 接入队列 | 桌面 FFmpeg；Web 拒绝 | 缓存命中 + stderr |

## 4. 非目标（本阶段明确不做）

- 不把真机 GPU/NPU、商店审核、付费云渲染或商业编解码许可标为完成。
- 不抓取剪映/Premiere/CapCut 素材或商标资产。
- 不在 Web 注入 `dart:io` 或伪造本地出片。
- 不修改冻结 `remainingAcceptance` 或公开 87/XD 计数。

## 5. 成功判据（规划层）

当 6.01–6.08 按上表落地后，创作者应能：导入真实媒体 → 粗剪与多画幅 →
响度合规 → 品牌一致 → 批注回滚 → 用可复现 FFmpeg 图谱导出，并在缓存命中时
跳过重编码。任一环节缺失媒体、字体、编码器或授权时，产品必须诚实失败。
