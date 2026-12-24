# P4 保存 / 自动保存 / 归档性能基准报告（2026-12-24）

> **云端 Linux CPU 口径，不冒充 iOS / Android / macOS / Windows 真机沙盒验收。**
> 本报告所有数字均来自云端 Linux 容器内的实际运行输出，不代表任何真机、付费接口或商店发行验收；也不代表全局预览 / 导出一致性通过。

- 日期：2026-12-24（Asia/Shanghai，UTC+8）
- 作者：啾啾
- 对应规划：`docs/studio/portability/cross-platform-project-portability-archive-plan-20261224.md` §4.4（P4）、§5.1、§5.2、§6.5
- 分支：`jiujiu/portability-p4-benchmark-20261224`
- 基线：`feat/studio-foundation-20261125` @ `85bcf2f0`
- 隔离克隆：`/workspace/studio-portability-p4-20261224`（`origin` push = `DISABLED`，未推送）
- 性质：只新增基准工具、回归测试与本报告，**不改任何生产代码**。

---

## 1. 运行环境

| 项目 | 值 |
| --- | --- |
| `uname -a` | `Linux grok-bot-vm-429889734 6.12.115+ #1 SMP PREEMPT_DYNAMIC Thu Dec  3 10:58:39 UTC 2026 x86_64 GNU/Linux` |
| CPU | Intel(R) Xeon(R) Processor，8 核（每核 1 线程） |
| 内存 | MemTotal 16386408 kB（约 15.6 GiB） |
| Dart | 3.14.0 (stable) (Wed Nov 4 16:28:39 2026 -0800) on "linux_x64" |
| Flutter | 3.50.1 stable，framework revision ae9b586f34 |
| 临时目录 | `/tmp`（`/dev/vdc`，运行前可用约 120 GiB）；`/workspace` 可用约 36–37 GiB |
| 磁盘条件 | `/tmp` 可用 ≥ 5 GiB，因此按规划把归档负载放大到 ≥ 1 GiB |
| 运行时间 | Run 1（`dart run`）：2026-12-24 23:14:09 – 23:16:16（UTC+8）；Run 2（AOT）：23:16:37 – 23:18:14（UTC+8）；32 MiB 回归测试：23:13:21 – 23:13:58 与串行套件内 23:20:56 – 23:21:34（UTC+8） |

同一台机器上还有其他助手的任务在运行（负载均值约 2.4–2.8），离群值可能与此有关；离群值一律按实测保留。

---

## 2. 基准对象与负载

全部走真实生产代码路径，零 mock：

| 能力 | 生产实现 |
| --- | --- |
| 原子草稿保存 | `packages/studio_store/lib/atomic_draft_storage.dart` `AtomicDraftFileStore.write`（唯一 staging + flush + rename + 目录 fsync + `.bak`） |
| 去抖自动保存 | `packages/studio_editor_ui/lib/draft_save_scheduler.dart` `DraftSaveScheduler`（生产策略 idle 1 s / max 10 s） |
| 后台 JSON 编码 | `packages/studio_editor_ui/lib/draft_json_encoder.dart` `encodeDraftsJsonAsync`（≥ 50 片段走 `Isolate.run`） |
| 相对路径 | `packages/studio_document/lib/project_asset_resolver.dart` `ProjectAssetResolver` |
| 流式归档 / 解包 | `packages/studio_store/lib/streaming_project_archive.dart` `StreamingProjectArchive.packWorkbenchBundle` / `unpackWorkbenchBundle` |

负载：200 片段工程（V1/V2/A1 上 160 个媒体片段 + T1 上 40 个字幕片段）；30 个媒体条目（24 个原始素材 + 6 个字节完全相同的重复素材，用于验证去重）；20 个代理；3 个字幕 sidecar（SRT）；3 个字体；80 个关键帧。媒体条目按真实 `MediaBinEntry.toJson` 形态写成顶层 `uri`。所有落盘路径均为 POSIX 相对路径。

- ≥ 1 GiB 负载：唯一原始素材 1073741808 字节（1024.000 MiB），含重复引用共 1347420140 字节（1285.000 MiB）。
- 回归测试负载：唯一原始素材 32 MiB，含重复引用共 45.000 MiB。

---

## 3. 实测结果

百分位数采用 nearest-rank（不插值）。单位除注明外均为 ms。

### 3.1 基准 1：200 片段工程保存 / 自动保存延迟与 UI isolate 同步阻塞

Run 1、Run 2 各 40 次迭代；32 MiB 回归测试各 32 次迭代。

| 指标 | Run 1 `dart run` P50 / P95 / max | Run 2 AOT P50 / P95 / max | 32 MiB 测试 A P50 / P95 / max | 32 MiB 串行套件内 P50 / P95 / max |
| --- | --- | --- | --- | --- |
| 原子保存总耗时（UI isolate `jsonEncode` + `AtomicDraftFileStore.write`） | 3.367 / 4.582 / 4.798 | 2.923 / 3.844 / 3.900 | 3.826 / 5.163 / 5.717 | 3.666 / 4.897 / 4.999 |
| 其中 UI isolate 同步 `jsonEncode` | 0.462 / 0.805 / 1.092 | 0.576 / 0.859 / 0.878 | 0.477 / 0.785 / 1.304 | 0.499 / 0.779 / 1.099 |
| 其中 `AtomicDraftFileStore.write` | 2.899 / 4.018 / 4.087 | 2.357 / 2.984 / 3.083 | 3.131 / 4.111 / 4.940 | 3.117 / 4.254 / 4.365 |
| 原子保存期间事件循环停顿 | 2.387 / 3.607 / 3.823 | 1.926 / 2.848 / 2.904 | 2.790 / 4.125 / 4.684 | 2.628 / 3.957 / 4.089 |
| 去抖自动保存：`markChanged` → 已保存（含 1 s idle 去抖） | 1008.773 / 1010.945 / 1016.275 | 1007.041 / 1008.852 / **1029.473** | 1008.940 / 1011.063 / 1015.120 | 1009.469 / 1014.514 / **1027.438** |
| 自动保存期间事件循环停顿 | 3.577 / 5.850 / 8.892 | 2.816 / 6.584 / **25.362** | 3.586 / 7.427 / 8.132 | 4.017 / 7.023 / **22.497** |
| 自动保存 UI 快照同步耗时（`lastUiSnapshotUs`） | 2.370 / 3.839 / 4.736 | 2.108 / 2.959 / 3.191 | 2.378 / 3.376 / 4.136 | 2.364 / 4.588 / 5.052 |
| 自动保存编码等待（`lastEncodeMs`，整毫秒） | 1 / 1 / 5 | 1 / 1 / 1 | 1 / 2 / 5 | 1 / 2 / 5 |
| 自动保存写盘等待（`lastWriteMs`，整毫秒） | 3 / 4 / 5 | 2 / 3 / **25** | 3 / 5 / 5 | 3 / 5 / **22** |
| 显式 `flush()` 总耗时 | 5.750 / 7.941 / 12.093 | 4.822 / 7.295 / **32.853** | 5.573 / 9.252 / 15.025 | 6.401 / 10.736 / 14.959 |
| `flush()` 调用在当前 isolate 的同步部分 | 2.072 / 2.924 / 3.391 | 1.936 / 2.950 / 3.180 | 2.172 / 4.252 / 8.704 | 2.273 / 5.264 / 6.082 |

补充：
- 草稿 JSON 大小 49987 字节（约 50 KB）。
- 探针空闲基线最大 tick 间隔：Run 1 3.114 ms，Run 2 1.086 ms，32 MiB 测试 1.964 / 2.746 ms。事件循环停顿 = 1 ms 周期定时器的最大间隔减去名义 1 ms。
- Run 1 / Run 2 调度器写入次数均为 80（40 次去抖自动保存 + 40 次显式 flush），无调度器错误，落盘内容为最后一次版本 `clip-0-v1080`；32 MiB 测试写入 64 次，落盘为 `clip-0-v1064`。
- **去抖等待说明**：「去抖自动保存」一列从 `markChanged` 计到保存完成，包含生产策略的 1 s idle 去抖，所以约 1008 ms；真正的保存工作量看 `flush()` 总耗时（P50 约 4.8–6.4 ms）。
- 离群值原样保留：Run 2 的 flush 最大 32.853 ms、自动保存停顿最大 25.362 ms、写盘等待最大 25 ms；串行套件内自动保存停顿最大 22.497 ms；32 MiB 测试 flush 同步部分最大 8.704 ms。

### 3.2 基准 2：多素材流式归档吞吐与 RSS 峰值

| 指标 | Run 1 `dart run`（≥ 1 GiB） | Run 2 AOT（≥ 1 GiB） | 32 MiB 测试 A | 32 MiB 串行套件内 |
| --- | --- | --- | --- | --- |
| 打包器读取字节 `bytesRead` | 1349072563 | 1349072563 | 48838333 | 48838333 |
| 归档文件大小 | 1080659045 B（1030.597 MiB） | 1080659045 B（1030.597 MiB） | 40471637 B（38.597 MiB） | 40471637 B（38.597 MiB） |
| 归档条目数 | 53 | 53 | 53 | 53 |
| 去重次数 `deduplicatedCount`（manifest 同值） | 6 | 6 | 6 | 6 |
| 打包墙钟时间 | 19664.768 ms | 13444.154 ms | 876.369 ms | 895.863 ms |
| 输入吞吐（读取字节 / 墙钟） | 65.425 MiB/s | 95.698 MiB/s | 53.146 MiB/s | 51.990 MiB/s |
| 输出吞吐（归档大小 / 墙钟） | 52.408 MiB/s | 76.658 MiB/s | 44.042 MiB/s | 43.083 MiB/s |
| 生产 `metrics.throughputMiBPerSec` | 117.846 MiB/s | 172.356 MiB/s | 97.386 MiB/s | 95.265 MiB/s |
| 打包前 VmRSS / VmHWM | 404.059 / 410.391 MiB | 47.117 / 47.117 MiB | 173.590 / 180.109 MiB | 172.984 / 181.449 MiB |
| 打包后 VmRSS / VmHWM | 442.016 / 484.313 MiB | 52.492 / 85.504 MiB | 189.344 / 203.891 MiB | 189.152 / 205.586 MiB |
| 打包期间采样 VmRSS 峰值（20 ms 采样） | 484.836 MiB（922 次） | 86.035 MiB（612 次） | 200.355 MiB | 205.465 MiB |
| 缺件 `missingExternalRefs` / 路径同步泄漏 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |

说明：
- **生产指标双计**：`StreamingArchiveMetrics.throughputMiBPerSec` 按 `(bytesRead + bytesWritten) / 时间` 计算，把读和写都计入，约为单向吞吐的两倍；本报告同时给出单向输入 / 输出吞吐。
- **JIT 与 AOT 基线 RSS 差异**：`dart run` 以 JIT 方式运行，打包前基线 VmRSS 已约 404 MiB；`flutter test` 约 173 MiB；AOT 编译后的可执行文件仅 47.117 MiB。AOT 口径最能说明流式行为：打包约 1.03 GiB 归档后 VmHWM 仅 85.504 MiB（比基线高约 38 MiB），解包后 VmHWM 92.145 MiB，远小于归档体积，证明流式归档没有把整包放入内存。`dart run` 口径下 VmHWM 从 410.391 升至 484.313 MiB（约 +74 MiB），结论一致。
- 归档为 zip store（不压缩）；归档体积略大于唯一素材体积，因为还包含代理、字体、字幕和 JSON 条目。
- 6 个重复素材全部按 SHA-256 去重（`deduplicatedCount = 6`）。

### 3.3 基准 3：路径同步 / 相对路径改写

每次迭代改写 86 个路径字段（媒体 `uri`、代理 `uri`、字幕 sidecar、字体）；资源图规范化 + 解析 56 个路径。

| 指标 | Run 1 P50 / P95 / max | Run 2 P50 / P95 / max | 32 MiB 测试 A P50 / P95 / max | 32 MiB 串行套件内 P50 / P95 / max |
| --- | --- | --- | --- | --- |
| 运行时绝对路径 → 相对路径改写（含 JSON 深拷贝） | 1.348 / 1.973 / 2.122 | 1.754 / 1.933 / 2.644 | 1.355 / 1.933 / 1.997 | 1.378 / 2.017 / 2.027 |
| `normalizeRelative` + `resolve` 资源图 | 0.104 / 0.156 / 0.207 | 0.102 / 0.121 / 0.149 | 0.099 / 0.133 / 0.149 | 0.090 / 0.154 / 0.233 |

改写后 `scanProjectJsonForAbsolutePaths` 泄漏为 0，且改写结果与持久化的相对路径草稿逐字节一致（`matchesPersistedRelativeDraft = true`）。

### 3.4 基准 4：解包到新随机目录 + 重开 + 校验

每次运行解包 3 次，每次解包到一个新的随机目录（模拟沙盒 / 跨设备重定位）。解包内部逐条校验 `checksums.json`；随后从新根目录读取 `project.json`，把每个相对路径解析到新根并检查文件在线。

| 指标 | Run 1 | Run 2 AOT | 32 MiB 测试 A | 32 MiB 串行套件内 |
| --- | --- | --- | --- | --- |
| 解包耗时 P50 / P95 / max | 16827.176 / 16832.131 / 16832.131 | 12124.109 / 12399.900 / 12399.900 | 788.546 / 914.954 / 914.954 | 724.233 / 731.818 / 731.818 |
| 解包样本 | 16827.176, 16384.565, 16832.131 | 12124.109, 12399.900, 11701.017 | 914.954, 788.546, 668.619 | 731.818, 650.627, 724.233 |
| 重开 + 解析 + 校验 P50 / P95 / max | 1.914 / 2.769 / 2.769 | 1.153 / 1.193 / 1.193 | 1.616 / 2.253 / 2.253 | 1.600 / 2.138 / 2.138 |
| 素材引用 / 在线 | 56 / 56（每次） | 56 / 56（每次） | 56 / 56（每次） | 56 / 56（每次） |
| 绝对路径引用 / 泄漏 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| 重开片段数 | 200 | 200 | 200 | 200 |
| 解包后 VmHWM | 484.313 MiB | 92.145 MiB | 210.730 MiB | 210.980 MiB |

---

## 4. 发现与诚实边界

1. **`AtomicDraftFileStore.write` 内部是同步 IO**：方法签名返回 `Future<void>`，但内部 `AtomicFilePublisher` 使用 `openSync` / `flushSync` / `renameSync` 与目录 fsync。因此写盘期间会阻塞调用 isolate，在约 50 KB 草稿上实测 P50 约 2.4–3.1 ms、P95 约 3.0–4.3 ms。JSON 编码已由 `encodeDraftsJsonAsync` 移到后台 isolate，但写盘本身仍在调用 isolate 同步执行。本切片只测量、不修改生产代码；是否把写盘也移出 UI isolate 可作为后续优化项交审阅。
2. **`MediaBinEntry.toJson` 顶层 `uri` 与 P2 测试的嵌套 `source.uri`**：真实工作台媒体条目把路径写在顶层 `uri`。`packWorkbenchBundle` 优先处理顶层 `uri`；若同一条目同时带有嵌套 `source.uri`（P2 测试夹具的写法），嵌套字段不会被改写为包内相对路径。真实草稿不受影响，这里仅记录该差异。
3. `lastEncodeMs` / `lastWriteMs` 是调度器按整毫秒记录的，精度为 1 ms。
4. 以上均为云端 Linux CPU 口径；移动端与桌面真机沙盒的 fsync、文件系统与内存行为可能不同，未验收。

---

## 5. 复现命令

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
export LD_LIBRARY_PATH="/workspace/toolchains/sqlite-3.54.1:/workspace/agent-foundation-20261125/native/studio_media/build:${LD_LIBRARY_PATH:-}"
cd /workspace/studio-portability-p4-20261224/packages/studio_editor_ui

# 回归测试（默认 32 MiB 唯一素材，32 次迭代）
flutter test --no-pub --concurrency=1 test/portability/p4_save_autosave_archive_benchmark_20261224_test.dart

# ≥ 1 GiB 完整基准，Run 1：dart run（JIT）
dart run tool/p4_save_autosave_archive_benchmark_20261224.dart --original-mib=1024 --save-iterations=40 --unpack-iterations=3 --out=/tmp/p4-1gib-run1.json

# ≥ 1 GiB 完整基准，Run 2：AOT
dart compile exe tool/p4_save_autosave_archive_benchmark_20261224.dart -o /tmp/p4bench.exe
/tmp/p4bench.exe --original-mib=1024 --save-iterations=40 --unpack-iterations=3 --out=/tmp/p4-1gib-run2-aot.json

# P1–P4 串行回归
export STUDIO_MEDIA_LIBRARY=/workspace/agent-foundation-20261125/native/studio_media/build/libstudio_media.so
export STUDIO_TEST_VIDEO=/workspace/agent-foundation-20261125/artifacts/local-video/input.mp4
export STUDIO_CAPTION_FONT="/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
flutter test --no-pub --concurrency=1 test/portability/
```

基准在 `finally` 中删除 `Directory.systemTemp` 下的 `studio_p4_bench_*` 临时目录，并在结果中记录 `tempRootRemoved`。

---

## 6. 验证结果（云端 Linux）

| 命令 | 结果 |
| --- | --- |
| `dart analyze` 3 个新增 Dart 文件 | `No issues found!` |
| `flutter analyze --no-pub` 3 个新增 Dart 文件 | `No issues found!` |
| `flutter test --no-pub --concurrency=1 test/portability/`（已设置原生媒体环境变量） | **`+38: All tests passed!`**（P1 相对路径 3 + P1 沙盒搬迁 1 + P2 4 + P3 24 + P4 6） |
| `studio_store`：`dart test --concurrency=1 test/portability_p2_atomic_draft_storage_test.dart test/portability_p2_streaming_archive_test.dart` | `+9: All tests passed!` |
| `studio_document`：`dart test test/project_asset_resolver_test.dart` | `+10: All tests passed!` |

此前未设置 `STUDIO_MEDIA_LIBRARY` 时，P1 沙盒搬迁与 P2 端到端音频一致性两个用例因缺少环境变量失败；设置后全部通过。

---

## 7. 红线与范围核对

- 零改 `schemas/project.schema.json`；SQLite `user_version=9` 不变。
- 零触碰 `native/`、`LICENSE.core`、`docs/implementation/`、冻结测试（`foundation_app_test.dart`、Increment 2.22/3.82/4.30）、`remainingAcceptance`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`。
- 零生产代码改动；`studio_document` 与 `studio_peer_ui` 未被修改，保持纯 Dart Web-safe。
- 零字幕烧录。
- Web 保持低优先级，未删除也未标通过。
- 未推送、未合入 `main`。
- 磁盘清理：所有运行的 `tempRootRemoved = true`，`/tmp` 中无残留 `studio_p4*` 目录；仓库外临时目录 `/workspace/p4-portability-bench/` 在数字写入本报告后删除。
