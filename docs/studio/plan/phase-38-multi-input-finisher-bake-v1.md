# Phase 38 · 诚实多输入拼接 + 成片烘焙施加规划 v1

日期：2026-12-07（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `57a0623a179f659030b9dc1982b5a3031fce8108`（Phase 37 / ADR 0556）  
English theme: *Honest multi-input concat + finisher-bake apply — homogeneous preflight, never silent geometry steal*

## 1. 为什么是现在

Phase 37 已把 Phase 36 烘焙图接到**单输入** `FfmpegRenderExecutor.execute` 与工作台 `_executeStarted`。多输入仍走 concat demuxer，但非空 bake 被硬拒：

```
EXPORT_BAKE_MULTI_INPUT_UNSUPPORTED
```

工作台队列**只**调用 `execute`（从不 `executePlan`），因此「多 clip + 已规划成片精修烘焙」今天会失败，而不是导出。

现场用 `/usr/bin/ffmpeg` **7.1.5** 复探（2026-12-07 Asia/Shanghai）：

| 场景 | 结果 | 产品含义 |
| --- | --- | --- |
| 同质双 clip（320×180 / yuv420p / 48 kHz / 2ch）+ colorhold / smartblur | exit 0；有/无 bake 的 H.264 与 raw SHA **不同**（smptebars 板） | 同质路径**可以**诚实挂 bake |
| 异质几何（320×180 + 640×360）+ bake | exit **0**，输出仍是 **320×180 / 50 帧** | **静默丢掉第二段几何**——比失败更糟 |
| 异质音频（48 kHz/2ch + 44.1 kHz/1ch）+ bake | exit **0**，输出跟第一段采样参数 | 同样不诚实 |

因此：**禁止**只删掉 `EXPORT_BAKE_MULTI_INPUT_UNSUPPORTED`。合法施加必须先做**同质预检**；异质必须稳定错误码 + 清理半成品，不得当成功。本阶段**不**做自动 scale/pad「强行对齐」（会在用户未授权下改构图）；对齐留给显式交付几何工具，不在本导出捷径里偷偷做。

**明确不是**滤镜拼盘、不是重开 Phase 36 规划器、不是改 `ai_pipeline_render_compiler` / `freeze_hold`、不是把时间线 `executePlan` 整路替换队列（37.03 splice 仍是另一条路径）。

## 2. 明确不做

| 已有 / 已排除 | 为何不是本阶段 |
| --- | --- |
| 自动 scale/pad/resample 把异质素材捏成同质再 bake | 静默改画幅/采样＝不诚实；本阶段只 **reject** |
| 新 FFmpeg 滤镜拼盘 | Phase 35/36 已否决 |
| 重写 `ai_pipeline_render_compiler`、改 `freeze_hold` | 红线 |
| 把队列默认改成 `TimelineFiltergraphCompiler`/`executePlan` | 范围膨胀；本阶段只修 `execute` 多输入 + bake |
| 真机 / 付费 / 商店 / I-010 / I-023 / I-060 / V-024 标 complete | 不抢 |
| 新页签、改 `desktop_workbench_shell.dart`、预制 overflow | 工作台已接线 bake；同质多输入打通后队列自然受益 |
| LICENSE.core / SQLite 9 / 公开计数 / frozen tests | 硬红线 |

## 3. 增量结构（诚实小结构：2 片 + 父助手自研，不凑四包）

用户授权（t392u）由父助手在 dest **直接实现**，不派队友、不开隔离克隆占用 ADR。

| Increment | 主题 | 包与落点 | ADR（实现时写） | 主要验收 |
| --- | --- | --- | --- | --- |
| 38.01 | 多输入 bake 同质预检契约 | `studio_interchange`：web-safe `export_multi_input_bake/`（facts + preflight planner）；**不**改 `ai_pipeline_render_compiler` | **0557** | 单测：同质 ok；几何/音轨声明/采样/声道异质 → 稳定 issue；单输入 / 空 bake → no-op |
| 38.02 | 执行器：探测 + 同质允施加 / 异质拒绝 | `studio_media_cache_io.dart` `FfmpegRenderExecutor.execute` + 单测 + E2E（`STUDIO_P38_MULTI_INPUT_BAKE_E2E_DIR`） | **0558** | 同质多输入 + bake 成功且像素/几何锁定；异质不静默成功；空 bake 多输入仍可 concat；非法 bake 仍 fail-closed；单输入 37 行为不变 |

工作台：37.05 已把 pinned bake 写入 `RenderExecutionRequest`；本阶段**不强制**改 editor_ui。若 38.02 后需定向回归，父助手可在同 tip 追加最小 directed 用例（可选，不计第四包）。

预留 ADR：**0557–0558**（仅规划文案；ADR 文件在对应增量落地时由父助手写入）。

## 4. 契约与错误码

预检输入（每段）：

- 声明：`RenderInputClip.hasVideo` / `hasAudio`（跨段必须一致，否则未探测即可拒）
- 探测（IO）：`width` / `height` / `pix_fmt`（有视频时）；`sample_rate` / `channels`（有音频或音频 bake 时）

同质定义（全部相等）：

- `hasVideo`、`hasAudio`
- 若 `hasVideo`：`width`、`height`、`pix_fmt`
- 若任一段 `hasAudio` 或 bake 含音频图：`sample_rate`、`channels`，且每段真实存在音轨

错误码（稳定字符串，清理 stage）：

| 码 | 何时 |
| --- | --- |
| `EXPORT_BAKE_MULTI_INPUT_INHOMOGENEOUS` | 声明或探测维度不一致（含几何/采样/声道/轨有无） |
| `EXPORT_BAKE_MULTI_INPUT_PROBE_FAILED` | ffprobe 失败 / 缺流 / 无法读尺寸 |
| `invalidExportBakeSpec` / `insufficientExportBakeSpec` | 沿用 37.01（非法图仍先拒） |
| `EXPORT_BAKE_AUDIO_TRACK_MISSING` | 沿用 37.04 |
| （删除路径）`EXPORT_BAKE_MULTI_INPUT_UNSUPPORTED` 作为**同质可施加**时的硬拒 | 仅当预检通过后才允许挂 bake；不再对「任意多输入」一刀切。若需兼容旧测试名，可保留为异质/未探测的别名文档说明，但成功路径不得再抛它 |

空 bake：多输入 concat **不**跑 bake 预检挂图逻辑（与今日无 bake 行为位级兼容）。  
单输入：完全保持 Phase 37。

concat demuxer 仍产出**单个** `-i`；同质通过后，把已校验的 `-filter_complex` 与 37.04 `-map` 规则接到该输入上（`[0:v]`/`[0:a]` 语义不变）。

## 5. 现场探针锁（实现 E2E 须复测，勿盲抄）

FFmpeg 7.1.5；内容板 smptebars/smptehdbars 320×180 各 1s + sine 48 kHz/2ch：

- concat **无** bake vs **smartblur mild**：H.264 SHA 不同；raw SHA 不同；输出 **320×180 / 50 帧**
- concat + **colorhold_red** 夹心：H.264/raw 均不同于 none 与 mild
- 异质几何 320×180+640×360：本机 concat+bake 仍 exit 0 且输出 320×180——**实现必须在 encode 前拒绝**，不得依赖 FFmpeg 失败

E2E 环境变量：`STUDIO_P38_MULTI_INPUT_BAKE_E2E_DIR`（唯一子目录 + trap）；脚本 mode `100755`。

## 6. 验收总则

- `PATH=/workspace/toolchains/flutter/bin:$PATH`（Dart 3.14 / Flutter 3.50.1）
- 触及包 `dart analyze` 0；包测只增不减（基线 interchange **465**、media_cache **95**）
- pytest guardrails **44/44**；LICENSE.core sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`；SQLite `user_version` 9；公开计数 `0/62/12/13`
- 不派队友、不改 p36/p37 克隆、不合入 main

## 7. 实现顺序（父助手）

1. 推送本规划。  
2. 实现 38.01 → ADR 0557 → 核验 → push。  
3. 实现 38.02 → ADR 0558 → 核验（含异质拒绝 E2E）→ push。  
4. 若发现同质预检仍无法在无自动归一化下边界化，停在规划或 38.01，**不得**上线不诚实成功路径。
