# 组 A #3（P1-3）：生成代理同步落入工程沙盒 `proxies/` 与保存重开闭环规划（R1）

- **日期**：2026-12-31（基于远端 `cbc9c5aa7da1fe9445cb25b1d02726058605ee2a`）
- **分支**：`feat/studio-foundation-20261125`（不合入 `main`）
- **责任人**：啾啾（须 字幕导出 / 音频 / 跨端 / 美术设计 4/4 审核同意后编码）
- **所属模块**：组 A 第 3 项（跨端工程互通与归档、资源路径相对化、保存/自动保存/归档性能与正确性）

## 1. 现状与实测问题

源码核对与隔离复现确认：
1. 桌面端 `FfmpegProxyGenerator`（`apps/studio_demo/lib/main.dart:241-243`）与 `_SchedulerManagedHighResProxyRunner`（`main.dart:838`）将生成的代理文件写入全局缓存 `$root/media-cache/proxies/<sourceHash>-<mode>.mkv`。
2. `MediaBinPanel._proxy()`（`media_bin_panel.dart:645-649`）将全局缓存路径直接写入 `MediaBinEntry.proxies`。由于此时原素材 `entry.source.uri` 已在 `<projectRoot>/originals/` 下，`uncollectedExternalMedia`（`workbench_session.dart:1653-1668`）仅检查 `entry.source.uri` 不检查 `entry.proxies`，且 `ProjectSandboxMediaStore.importMediaEntry()`（`studio_media_cache_io.dart:1825-1857`）也未复制 `entry.proxies`。
3. 保存工程时，`toProjectJson()`（`workbench_session.dart:1731-1734`）将工程根之外的 `p.uri` 序列化为相对路径 `proxies/<sourceHash>-<mode>.mkv`；重开草稿时，`restoreProjectJson()`（`workbench_session.dart:5438`）将其解析为 `<projectRoot>/proxies/<sourceHash>-<mode>.mkv`——**该文件从未写入 `<projectRoot>/proxies/`**，导致同机重开草稿在代理模式下直接丢失代理源。

## 2. 目标与边界

### 2.1 目标
1. **代理生成即同步落入 `<projectRoot>/proxies/`（零大原片重算开销）**：
   - 在 `ProjectSandboxMediaStore` 新增 `importProxyArtifact(ProxyArtifact proxy, {bool Function()? isCancelled})`：将代理文件流式复制到 `<projectRoot>/proxies/<safeSourceHash>-<mode><ext>`（保留 `.mkv` 等安全扩展名，无扩展名时默认 `.mkv`），走既有符号链接逃逸守卫、SHA-256 校验（对合法 64 位 hex `proxy.hash`）、取消清理与临时文件原子 `rename`；因为代理按 `(sourceHash, mode)` 命名且属可重算派生缓存，允许同名旧代理哈希不同时原子覆盖（`_streamCopyIfNeeded` 新增默认 `false` 的可选参数 `overwriteOnHashMismatch`，`originals/` 与 `importAuxiliaryFile` 保持严格拒绝不覆盖）。
   - 新增 `ProjectSandboxProxyGenerator`（实现 `ProxyGeneratorPort`，位于 `studio_media_cache_io.dart`）：委托 `inner.generate(entry, mode)` 生成至全局 `media-cache/proxies/`（保持既有全局缓存与 LRU 配额语义），生成前捕获 `startRoot = projectRootProvider()?.trim()`，生成完成后仅当 `startRoot` 非空且仍等于当前 `projectRootProvider()?.trim()`（防生成途中切换草稿写错目录）时调用 `ProjectSandboxMediaStore(projectRoot: startRoot).importProxyArtifact(artifact)` 返回沙盒内 `ProxyArtifact`。
   - 桌面宿主 `apps/studio_demo/lib/main.dart`：
     - 传给 `StudioDesktopShellApp` 的 `proxyGenerator` 改为 `ProjectSandboxProxyGenerator(inner: nativeProxyGenerator, projectRootProvider: () => boundSession?.projectRoot)`；
     - `_SchedulerManagedHighResProxyRunner.run()`（`:838`）同样在生成前捕获 `startRoot = session.projectRoot?.trim()`，生成后且根未变更时调用 `ProjectSandboxMediaStore(projectRoot: startRoot).importProxyArtifact(artifact)`。
2. **收纳兜底覆盖“先生成代理、后确定 `projectRoot`”或外部代理场景**：
   - `ProjectSandboxMediaStore.importMediaEntry()` 在完成 `originals/` 收纳后，遍历 `entry.proxies` 逐条调用 `importProxyArtifact`；若某条外部缓存代理已被 LRU 清理而不存在（`MEDIA_PROXY_MISSING`），视为可重算缓存并温和剔除，不阻断原素材收纳。
   - `DesktopWorkbenchSession.uncollectedExternalMedia`（`workbench_session.dart:1653-1668`）除检查 `entry.source.uri` 外，同步检查 `entry.proxies` 中是否存在非空、非相对且不在 `projectRoot` 下的代理路径，使未收纳外部代理被 `hasUncollectedExternalMedia` 准确识别并经 `collectExternalMedia` 一次性收纳。

### 2.2 明确不做的事（边界）
- 仅改动 3 个产品文件：
  1. `packages/studio_media_cache/lib/studio_media_cache_io.dart`
  2. `packages/studio_editor_ui/lib/workbench_session.dart`
  3. `apps/studio_demo/lib/main.dart`
- 不改动 `MediaBinPanel`、`WorkbenchArchivePort`、`MediaCollector` 或 `registerNativeSchedulerManagedProductionRunners` 对外签名；
- 不在 `packages/studio_editor_ui` 引入 `dart:io`；
- 不改动任何现有测试文件、UI 布局或诚实性门禁。

## 3. 测试与验收计划

新增 2 个独立测试文件：
1. `packages/studio_media_cache/test/group_a_proxy_sandbox_collection_20261231_test.dart`：
   - **T1（`importProxyArtifact` 原子复制与覆盖）**：从全局缓存复制代理到 `<projectRoot>/proxies/<sourceHash>-<mode>.mkv`，验证字节一致与 SHA-256 校验；同 `(sourceHash, mode)` 重新生成不同内容代理时原子覆盖成功；`originals/` 保持 `MEDIA_TARGET_HASH_MISMATCH` 拒绝覆盖不变；符号链接逃逸与非法 `sourceHash` 拦截；`isCancelled` 清理 staging 文件。
   - **T2（`ProjectSandboxProxyGenerator` 与草稿切换竞态）**：有 `projectRoot` 时生成后自动落入 `<projectRoot>/proxies/` 且全局缓存原文件保留；`projectRoot` 为空时直接返回全局缓存路径；生成途中 `projectRootProvider` 切换到另一草稿时绝不复制到错误目录。
   - **T3（`importMediaEntry` 携带代理收纳与缺失代理宽容）**：同时收纳外部原素材与外部代理；原素材已在 `originals/` 而代理在全局缓存时正确把代理落入 `proxies/`；当某条外部缓存代理已被清理缺失时，剔除该失效代理且原素材收纳仍成功。
2. `packages/studio_editor_ui/test/group_a_proxy_sandbox_reopen_20261231_test.dart`：
   - **T4（`uncollectedExternalMedia` 与保存-重开闭环）**：原素材已在 `<projectRoot>/originals/` 但代理在外部全局缓存时，`hasUncollectedExternalMedia == true`；经 `collectExternalMedia` 收纳后 `hasUncollectedExternalMedia == false`，`toProjectJson()` 写出相对路径 `proxies/<hash>-half.mkv`，`scanProjectJsonForAbsolutePaths` 为空；`restoreProjectJson()` 重开后代理 URI 指向 `<projectRoot>/proxies/<hash>-half.mkv` 且磁盘真实存在。
3. **T5（回归与门禁）**：
   - `flutter analyze` 改动与新增文件 0 问题；
   - 回归 `group_a_step2_media_sandbox_20261228_test.dart`、`group_a_step2_portability_autosave_20261228_test.dart`、`group_a_local_ai_relative_media_paths_20261231_test.dart`、`group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`、`native_workbench_archive_port_x4_20261225_test.dart` 与 `u3` 守卫（12/12）。
