# Slice X4 规划 R1：`apps/studio_demo` 原生流式归档与目录列举宿主适配器（`NativeWorkbenchArchivePort` + `listLocalDirectoryFiles`）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **提出**：跨端
- **基线**：`feat/studio-foundation-20261125` = `ee49c94a`（`origin` push = `DISABLED`，独立工作区 `/workspace/studio-x4-demo-native-archive-20261225`，分支 `kuaduan/x4-demo-native-archive-20261225`）
- **状态**：R1 已齐 4/4 ✅，进入严格 TDD 编码与云端 Linux 验证。
- **流程**：规划设计 → 自我审核优化 → 4/4 同伴审查 → 严格 TDD 编码 → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 统一合入推送。

## 1. 已完成、不再当新缺口

- **Slice X2（`4761681c`）**：`CrossDeviceProjectHandoffPanel` 已实现剪映三步式跨端同会话与工程交接向导（Step 1 同会话算力、Step 2 路径与重连、Step 3 归档与校验），永久展示 3 条不可关闭诚实锁。
- **Slice M4 R2（`c44bfb28` 之前已入主线）**：`ShellPanelControllers` 已将 X2 默认折叠挂载进 `DevicePairingPanel` 并实时订阅算力诊断。
- **Slice X3（`43f2d2a7`，复测中）**：`ShellPanelControllers` 与 `StudioDesktopShellApp` 已完成 6 项可选端口（`mediaProbe`、`listDirectoryFiles`、`archivePort`、`defaultArchivePath`、`defaultUnpackDirectory`、`onArchiveUnpacked`）的 100% Web-safe 透传。
- **`StreamingProjectArchive`（`packages/studio_store/lib/streaming_project_archive.dart`）**：已实现原生流式 `packWorkbenchBundle` / `unpackWorkbenchBundle`（原素材/代理/仅链接三档、SHA-256 去重与完整性校验、原子发布、合作式取消与失败清理）。

## 2. 仍未完成的真实缺口（跨端工程互通与归档 · 演示宿主真实接线）

经实读 `apps/studio_demo/lib/main.dart`（L226–309）核实：

- `StudioDesktopShellApp` 在演示入口目前**仅注入了 `mediaProbe: FfmpegMediaProbe().inspect`**，尚未注入 `listDirectoryFiles`、`archivePort`、`defaultArchivePath` 与 `defaultUnpackDirectory`。
- 因此在桌面演示入口打开素材箱或 X2 跨端交接向导时：
  - Step 2 只能单条手工输入路径重连，缺少**同目录批量自动重连**（`listDirectoryFiles == null`）；
  - Step 3 归档与校验停在「此平台未配置归档服务；不生成演示归档」，尚未接通仓库已实现的 `StreamingProjectArchive`。

## 3. 本切片范围（严格 5 文件，与 X3 / C4 / M6 / U8c / I-023 零文件冲突）

1. **Create `apps/studio_demo/lib/native_workbench_archive_port.dart`**：
   - `NativeWorkbenchArchivePort implements WorkbenchArchivePort`：
     - 将 `WorkbenchArchiveUiMode`（`originals` / `proxies` / `linked`）无损映射到 `ArchiveExportMode`；
     - 将 `WorkbenchArchiveCancelSignal` 桥接到 `ArchiveCancelToken`（在打包/解包启动前及每次进度回调检查 `cancelSignal.isCancelled` 并同步触发 `cancelToken.cancel()`）；
     - 桥接 `ArchiveProgress` → `WorkbenchArchiveUiProgress` 实时回传进度；
     - 调用 `StreamingProjectArchive.packWorkbenchBundle`（优先读取 `projectJson['projectRoot']` 字符串，缺失时回退构造函数注入的 `defaultProjectRoot`）与 `unpackWorkbenchBundle`；
     - 捕获 `StudioException`（保留原始错误码如 `ARCHIVE_CHECKSUM_MISMATCH`、`ARCHIVE_MISSING_SOURCE`、`ARCHIVE_CANCELLED`、`ARCHIVE_UNSAFE_ENTRY`）与 `FileSystemException`，统一返回 `WorkbenchArchiveUiOutcome(ok: false, errorCode: ..., errorDetail: ...)`，绝不伪造成功、绝不留下半成品。
   - `Future<List<String>> listLocalDirectoryFiles(String directory)`（符合 `DirectoryFileLister`）：
     - 安全列举指定目录下的常规文件路径并按字典序排序返回；目录不存在或不可读时返回 `const <String>[]`，不抛未捕获异常。
2. **Modify `apps/studio_demo/pubspec.yaml`**：
   - 新增既有 workspace 依赖 `"studio_store": {"path": "../../packages/studio_store"}`（`apps/studio_demo` 属桌面原生入口，零触碰 `packages/studio_store/` 与 `packages/studio_editor_ui/` 的 Web-safe 边界）。
3. **Modify `apps/studio_demo/lib/main.dart`**：
   - 在 `StudioDesktopShellApp(...)` 构造点（L279 `mediaProbe` 旁）新增 4 项原生注入：
     - `listDirectoryFiles: listLocalDirectoryFiles`
     - `archivePort: NativeWorkbenchArchivePort(defaultProjectRoot: '$root/projects')`
     - `defaultArchivePath: '$root/archives/studio_project_bundle.zip'`
     - `defaultUnpackDirectory: '$root/archives/unpacked'`
   - 保持现有 `mediaProbe`、`projectRootForDraft`、协作与播放入口完全不变，不开任何弹窗。
4. **Create `apps/studio_demo/test/native_workbench_archive_port_x4_20261225_test.dart`**：T1–T5 全覆盖测试。
5. **Create `docs/plans/2026-12-25-slice-x4-demo-native-archive-and-relink-host.md`**：本规划文档。

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 换机打开草稿批量找回离线素材 | 选定一个素材目录后自动扫描同目录其余离线素材一键重链 | `apps/studio_demo` 注入 `listLocalDirectoryFiles`，与现有 `FfmpegMediaProbe().inspect` 配合打通素材箱与 X2 Step 2 的同目录批量重连 |
| 一键打包工程（原素材 / 代理 / 仅链接） | 页内显示默认归档路径与实时进度条，支持中途取消且不留残包 | `NativeWorkbenchArchivePort` 桥接 `StreamingProjectArchive.packWorkbenchBundle` 与 `ArchiveCancelToken`，默认路径落入 `$root/archives/` |
| 解包跨端工程包并校验完整性 | 自动校验 SHA-256，发现损坏/篡改直接拦截并保留原工程不动 | `unpackWorkbenchBundle` 校验失败返回 `ARCHIVE_CHECKSUM_MISMATCH`（`ok: false`），页内红字提示，零弹窗、不污染目标目录 |
| Web / 未注入宿主平台 | 诚实降级提示「未配置归档服务」，不引入 `dart:io` 破坏 Web 编译 | `NativeWorkbenchArchivePort` 仅存于原生宿主 `apps/studio_demo`，`studio_editor_ui` 与 `apps/studio_web` 保持 100% Web-safe |

## 5. 文件边界与红线

- Create：`apps/studio_demo/lib/native_workbench_archive_port.dart`
- Modify：`apps/studio_demo/pubspec.yaml`
- Modify：`apps/studio_demo/lib/main.dart`
- Create：`apps/studio_demo/test/native_workbench_archive_port_x4_20261225_test.dart`
- Create：`docs/plans/2026-12-25-slice-x4-demo-native-archive-and-relink-host.md`

红线与零触碰：
- **零触碰**：`packages/studio_editor_ui/`、`packages/studio_store/`、`packages/studio_document/`、`packages/studio_sdk/`、`packages/studio_peer_ui/`、`apps/studio_web/`、`schemas/`、`user_version=9`、WAL、`synchronous=FULL`、`native/`、`syncLock`、字幕导出、音频 underrun、`LICENSE.core`、`docs/implementation/`。
- **不宣称范围**：本切片仅在云端 Linux 桌面原生单测口径下验证 `NativeWorkbenchArchivePort` 与 `listLocalDirectoryFiles` 真实磁盘读写及 `apps/studio_demo/lib/main.dart` 注入接线；**不宣称** macOS / Windows / iOS / Android 真机实跑、六端验收或直连 RTC 已开通（`directRtcAvailable == false` 保持不变）。
- **与 X3 关系**：X4 与 X3 零文件冲突，可并行审查与独立合入；X3 + X4 均入主线后，桌面演示入口的 `MediaBinPanel` 与 `CrossDeviceProjectHandoffPanel` 同步获得真实原生归档与批量目录重连能力。

## 6. 验收标准（仅云端 Linux 原生单测口径）

- **T1（`listLocalDirectoryFiles` 安全目录列举）**：真实临时目录下返回排序后的常规文件路径，忽略子目录；不存在目录安全返回空列表不抛异常。
- **T2（三档真实打包与解包往返）**：`originals` / `proxies` / `linked` 模式下真实读写临时目录，验证 `ok == true`、输出 `.zip` 存在、去重计数与进度回调触发、解包后 `projectJson` 完整还原且路径已同步。
- **T3（fail-closed 篡改与缺源校验）**：篡改 `.zip` 字节后解包返回 `ok == false` 且 `errorCode == 'ARCHIVE_CHECKSUM_MISMATCH'`，目标目录零残余文件；`originals` 模式缺源返回 `ARCHIVE_MISSING_SOURCE`。
- **T4（合作式取消）**：触发 `WorkbenchArchiveCancelSignal.cancel()` 后返回 `ok == false`（`ARCHIVE_CANCELLED`），不生成残缺 `.zip`。
- **T5（静态接线与红线守卫）**：确认 `apps/studio_demo/lib/main.dart` 已注入 `listDirectoryFiles`、`archivePort`、`defaultArchivePath`、`defaultUnpackDirectory`，且零弹窗、零触碰 `studio_editor_ui` / `studio_store` / `syncLock`。
- **回归命令**：`flutter analyze --no-pub` 0 问题；`flutter test --no-pub --concurrency=1 test/native_workbench_archive_port_x4_20261225_test.dart test/creation_drafts_file_storage_test.dart`。

## 7. 总清单（两组都保留）

2026-12-18/24 五项：
1. Undo/Redo（含 B-1/B-2/B-3 延迟门槛收敛与 U3 白名单补齐）
2. Agent 时间线路由
3. **跨端工程互通与归档**（本切片 X4 为 `apps/studio_demo` 桌面原生宿主接入真实 `StreamingProjectArchive` 适配与同目录文件列举）
4. 后台任务中心
5. 全量测试

另一组：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. **音频 / 字幕 / 跨端三条专项线收口**（本切片同步收口跨端工程归档的桌面原生宿主最后一公里）
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

## 8. 审核修改记录

| 文档 | 章节 | 改前 | 改后 | 审核轮次 |
|---|---|---|---|---|
| `docs/plans/2026-12-25-slice-x4-demo-native-archive-and-relink-host.md` | §6 验收与离线依赖刷新 | 未明写新增 `studio_store` workspace 依赖后刷新 `.dart_tool/package_config.json` 与 `pubspec.lock` 零无关改动约束 | 按 `@啾啾` 与 `@音频` R1 非阻塞建议：向 `apps/studio_demo/pubspec.yaml`（JSON 风格 YAML、`resolution: workspace`）新增 `studio_store` 依赖后，在仓库根目录执行 `flutter pub get --offline` 刷新 `.dart_tool/package_config.json`，并核对 `pubspec.lock` 无无关改动后再执行 `--no-pub` 分析与测试 | R1（4/4 ✅：`@美术设计` `@啾啾` `@音频` `@字幕导出`） |
