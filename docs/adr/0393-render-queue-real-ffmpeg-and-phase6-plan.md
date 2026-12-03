# ADR 0393 — 真实本地 FFmpeg 渲染队列与 Phase 6 规划

- Increment: **5.10**
- 状态：Accepted（本地提交；不自动推送）
- 日期：2026-12-03，Asia/Shanghai
- 基线：`3519cefdb3395790a9fc5ebcf7e06533d670695a`
- 关联：ADR 0385 / 0391 / 0392；`phase-6-creator-workflow-expansion-v1.md`

## 决策

1. **执行器契约放在 Web 安全的 `studio_interchange`**：
   `RenderJobExecutor` / `RenderExecutionRequest` / `RenderExecutionResult` /
   `UnavailableRenderExecutor`。队列与智能缓存继续零 `dart:io`。
2. **真实编码只存在于桌面 IO 库** `studio_media_cache_io.dart` 的
   `FfmpegRenderExecutor`：H.264(`libx264`)+AAC、ProRes(`prores_ks`)、
   WebM（本机探测 `libvpx-vp9`/`libvpx` + `libopus`）、纯音频 AAC。
   通过 `-progress pipe:1` 解析 `out_time_us`，支持 `kill` 取消。
3. **SmartRenderCache 闭环**：执行前用 5.09 无歧义指纹查询；仅当
   `payloadRef` 指向的文件真实存在且非空才算命中并跳过重编码；成功出片后
   `put` 缓存。禁止在 Web 或缺失执行器时伪造 completed/cache hit。
4. **默认工作台**：渲染队列弹窗展示能力横幅、入队、执行队列、取消/重试、
   输出路径与缓存命中。`apps/studio_demo` 注入真实执行器与输出目录；
   `apps/studio_web` 注入 `UnavailableRenderExecutor`。
5. **同期输出 Phase 6 规划**：面向创作者工作流的 6 个高价值方向与
   Increment 6.01–6.08 分期，不堆空话、不改冻结台账。

## 诚实边界

- 本增量导出是**按绑定媒体裁剪拼接的真实 FFmpeg 编码**，不是完整多轨
  filtergraph 编译器（列入 Phase 6.07–6.08）。`rate != 1` 明确拒绝。
- ProRes/WebM 等取决于本机 FFmpeg 构建；不可用时返回明确错误码。
- 无真实输入媒体时失败，不生成空白片或假进度完成。
- Web 永不调用本地编码器。
- 不宣称商店、真机 GPU、商业许可或平台内容审核通过。

## 核验记录

| 检查 | 结果 |
| --- | --- |
| `dart/flutter analyze`（interchange/media_cache/editor_ui/demo/web） | **0 issues** |
| `dart test` packages/studio_interchange + studio_media_cache（含真实 FFmpeg 出片） | **57/57 全绿**；其中新增 FFmpeg 用例验证 MP4/WebM/Audio-only、`ffprobe` 流信息、二次缓存命中、取消与队列重试 |
| editor 定向 `professional+motion+workbench+prefab` | **179/179**；demo **41/41**；web **16/16** |
| 阶段 Python 护栏 | **46/46** |
| `flutter build web --debug --output /tmp/studio-web-build-5.10` 与 `apps/studio_demo` linux debug | **均 exit 0**；未提交 build/ 或测试媒体 |

### 冻结红线

- `LICENSE.core`、台账 `0/62/12/13`、XD `0/8/1/1`、SQLite `user_version = 9` 不变。
- 不提交 `build/`、临时媒体或权重；Author/Committer：`Grok Bot <grok-bot@example.invalid>`。
