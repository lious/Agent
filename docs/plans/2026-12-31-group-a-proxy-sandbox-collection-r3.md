# 组 A #3（P1-3）：生成代理同步落入工程沙盒 `proxies/` 与保存重开闭环规划（R3）

- **日期**：2026-12-31（基于远端 `6ce80cfd92732d9128ca5144683742fae322a71c`）
- **分支**：`feat/studio-foundation-20261125`（不合入 `main`）
- **责任人**：啾啾（须 字幕导出 / 音频 / 跨端 / 美术设计 4/4 审核同意后编码）
- **所属模块**：组 A 第 3 项（跨端工程互通与归档、资源路径相对化、保存/自动保存/归档性能与正确性）
- **R2 → R3 修订摘要**（闭合跨端 2 项必改）：
  1. **[`file://localhost/...` 先剥离 `localhost` authority]** 参照 `packages/studio_document/lib/project_asset_resolver.dart:504-509`，新增私有 `_decodeFileUriToLocalPath` 辅助函数：对 `file:` URI 在 `uri.host.toLowerCase() == 'localhost'` 时先 `uri.replace(host: '')` 再调 `toFilePath()`（避免 Dart 在 Linux 下抛 `UnsupportedError` 或 Windows 下错拼 `\localhost\`）；`importProxyArtifact` 与 `importMediaEntry` 判定是否在 `projectRoot` 下均复用同一辅助函数，T1 补 `file://localhost/...` 用例。
  2. **[相对/空原素材仅收纳外部代理]** `importMediaEntry` 当 `entry.source.uri` 为空或为相对路径（如 `originals/a.mp4`）时，跳过 `originals/` 原素材拷贝并原样保留 `entry.source`（绝不按当前工作目录 `File(entry.source.uri)` 误抛 `MEDIA_SOURCE_MISSING` 标离线），继续完成外部代理收纳。
- **R1 → R2 修订摘要**（闭合跨端 3 项必改与 2 项建议、以及字幕导出/美术设计编码提示）：
  1. **[保留相对路径与已在根下的代理]** `importMediaEntry` 遍历 `entry.proxies` 时与 `uncollectedExternalMedia` 同口径：仅对**非空、非相对路径且不在 `projectRoot` 下**的外部代理调用 `importProxyArtifact`，相对路径代理（如 `proxies/x.mkv`）与已在 `projectRoot` 下的代理原样保留，绝不按当前工作目录误删。
  2. **[错误码脱敏与异常消化]** 代理源缺失错误码改名为 `MEDIA_PROXY_SOURCE_ABSENT`（不含 `MISSING` 字样）；`importMediaEntry` 内部彻底捕获 `MEDIA_PROXY_SOURCE_ABSENT` 与 `FileSystemException` 并温和剔除该失效外部代理，绝不向外泄漏触发 `workbench_session.dart:2035` 将原素材误标离线。
  3. **[`file://` URI 解码]** `importProxyArtifact` 入口先通过 `Uri.parse(raw).toFilePath()`（兼容 `file://localhost/...` 与百分号编码）将 `file://` URI 转为本地路径，再做存在性、`projectRoot` 归属与符号链接校验。
  4. **[细化实现与回归清单]** 明确 `importProxyArtifact` 返回新构造的 `ProxyArtifact`（该类无 `copyWith`）；`uncollectedExternalMedia` 拆分 `originalNeedsCollect` 与 `proxyNeedsCollect` 避免提前 `continue` 漏检；`_SchedulerManagedHighResProxyRunner.run()` 透传 `isCancelled: () => context.cancellationToken.isCanceled`；T5 补齐 3 个回归测试文件。

## 1. 现状与实测问题

源码核对与隔离复现确认：
1. 桌面端 `FfmpegProxyGenerator`（`apps/studio_demo/lib/main.dart:241-243`）与 `_SchedulerManagedHighResProxyRunner`（`main.dart:838`）将生成的代理文件写入全局缓存 `$root/media-cache/proxies/<sourceHash>-<mode>.mkv`。
2. `MediaBinPanel._proxy()`（`media_bin_panel.dart:645-649`）将全局缓存路径直接写入 `MediaBinEntry.proxies`。由于此时原素材 `entry.source.uri` 已在 `<projectRoot>/originals/` 下，`uncollectedExternalMedia`（`workbench_session.dart:1653-1668`）仅检查 `entry.source.uri` 不检查 `entry.proxies`，且 `ProjectSandboxMediaStore.importMediaEntry()`（`studio_media_cache_io.dart:1825-1857`）也未复制 `entry.proxies`。
3. 保存工程时，`toProjectJson()`（`workbench_session.dart:1731-1734`）将工程根之外的 `p.uri` 序列化为相对路径 `proxies/<sourceHash>-<mode>.mkv`；重开草稿时，`restoreProjectJson()`（`workbench_session.dart:5438`）将其解析为 `<projectRoot>/proxies/<sourceHash>-<mode>.mkv`——**该文件从未写入 `<projectRoot>/proxies/`**，导致同机重开草稿在代理模式下直接丢失代理源。

## 2. 目标与边界

### 2.1 目标
1. **代理生成即同步落入 `<projectRoot>/proxies/`（零大原片重算开销）**：
   - 在 `ProjectSandboxMediaStore` 新增 `Future<ProxyArtifact> importProxyArtifact(ProxyArtifact proxy, {bool Function()? isCancelled})`：
     - 入口先通过私有 `_decodeFileUriToLocalPath(proxy.uri)` 解码 `file://` URI：若 `trimmed` 以 `file:`（忽略大小写）开头，参照 `project_asset_resolver.dart:504-509` 先在 `uri.host.toLowerCase() == 'localhost'` 时 `uri = uri.replace(host: '')`，再调 `uri.toFilePath()`（兼容百分号编码；解析失败时抛 `MediaCacheException('MEDIA_PROXY_SOURCE_ABSENT: ...')`）转为本地文件路径后再构造 `File(localPath)`；
     - 若 `!await sourceFile.exists()`，抛 `MediaCacheException('MEDIA_PROXY_SOURCE_ABSENT: ${proxy.uri}')`（刻意不含 `MISSING` 字样）；
     - 校验 `_validateSafeHashSegment(proxy.sourceHash)`，确定相对路径 `proxies/$safeSourceHash-${proxy.mode.name}$ext`（`_safeExtension(localPath)` 为空时默认 `.mkv`）；
     - 调用 `_streamCopyIfNeeded(sourceFile, relPath, expectedSha256: _normalizeExpectedSha256(proxy.hash), isCancelled: isCancelled, overwriteOnHashMismatch: true)`：复用既有符号链接逃逸守卫、SHA-256 校验、取消清理与 `.staging` 原子 `rename`；`overwriteOnHashMismatch` 默认 `false`，仅代理开启，确保 `originals/` 与 `importAuxiliaryFile` 保持严格 `MEDIA_TARGET_HASH_MISMATCH` 不覆盖；
     - 重建并返回新 `ProxyArtifact(uri: targetPath, sourceHash: proxy.sourceHash, hash: proxy.hash, mode: proxy.mode, width: proxy.width, height: proxy.height)`（`ProxyArtifact` 无 `copyWith`）。
   - 新增 `ProjectSandboxProxyGenerator`（实现 `ProxyGeneratorPort`，位于 `studio_media_cache_io.dart`）：委托 `inner.generate(entry, mode)` 生成至全局 `media-cache/proxies/`（保持既有全局缓存与 LRU 配额语义），生成前捕获 `startRoot = projectRootProvider()?.trim()`，生成完成后仅当 `startRoot` 非空且仍等于当前 `projectRootProvider()?.trim()`（防生成途中切换草稿写错目录）时调用 `ProjectSandboxMediaStore(projectRoot: startRoot).importProxyArtifact(artifact)` 返回沙盒内 `ProxyArtifact`。
   - 桌面宿主 `apps/studio_demo/lib/main.dart`：
     - 传给 `StudioDesktopShellApp` 的 `proxyGenerator` 改为 `ProjectSandboxProxyGenerator(inner: nativeProxyGenerator, projectRootProvider: () => boundSession?.projectRoot)`；
     - `_SchedulerManagedHighResProxyRunner.run()`（`:838`）同样在生成前捕获 `startRoot = session.projectRoot?.trim()`，生成后且根未变更时调用 `ProjectSandboxMediaStore(projectRoot: startRoot).importProxyArtifact(artifact, isCancelled: () => context.cancellationToken.isCanceled)`。
2. **收纳兜底覆盖“先生成代理、后确定 `projectRoot`”或外部代理场景**：
   - `ProjectSandboxMediaStore.importMediaEntry()`：若 `entry.source.uri` 为空或为相对路径（非 `/` 开头、非盘符 `C:\`/`C:/`、非 UNC `\\`、非 `file:` URI），跳过 `originals/` 拷贝并原样保留 `entry.source`（不按当前工作目录查文件、不抛 `MEDIA_SOURCE_MISSING`）；否则按既有逻辑完成 `originals/` 收纳。随后遍历 `entry.proxies`（复用 `_decodeFileUriToLocalPath` 做 `projectRoot` 归属判定）：
     - 与 `uncollectedExternalMedia` 保持同口径：若 `p.uri` 为空、为相对路径（非 `/` 开头、非盘符 `C:\`/`C:/`、非 UNC `\\`、非 `file:` URI）或规范化本地路径（含 `file://` 解码后）已位于 `projectRoot` 内，则**原样保留**不调用 `importProxyArtifact`；
     - 仅对外部代理调用 `importProxyArtifact(p, isCancelled: isCancelled)`；
     - 内部捕获 `MediaCacheException`（消息含 `MEDIA_PROXY_SOURCE_ABSENT`）与 `FileSystemException`（取消异常 `MEDIA_IMPORT_CANCELLED` 继续上抛），温和剔除该已失效的外部缓存代理，**绝不向外抛出**以免触发 `workbench_session.dart:2035` 将有效原素材误标 `offline: true`。
   - `DesktopWorkbenchSession.uncollectedExternalMedia`（`workbench_session.dart:1653-1668`）拆分为 `originalNeedsCollect` 与 `proxyNeedsCollect`（不因 `entry.source.uri` 为空或为相对路径而提前 `continue` 跳过 `entry.proxies` 检查）：凡 `originalNeedsCollect || proxyNeedsCollect` 均纳入待收纳列表，使未收纳外部代理被 `hasUncollectedExternalMedia` 准确识别并经 `collectExternalMedia` 一次性收纳。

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
   - **T1（`importProxyArtifact` 原子复制、覆盖与 `file://` 解码）**：从全局缓存复制代理到 `<projectRoot>/proxies/<sourceHash>-<mode>.mkv`，验证字节一致与 SHA-256 校验；`file://` 与 `file://localhost/...` URI（含空格百分号编码）均正确解码并复制；同 `(sourceHash, mode)` 重新生成不同内容代理时原子覆盖成功；`originals/` 保持 `MEDIA_TARGET_HASH_MISMATCH` 拒绝覆盖不变；缺失代理抛 `MEDIA_PROXY_SOURCE_ABSENT`（不含 `MISSING`）；符号链接逃逸与非法 `sourceHash` 拦截；`isCancelled` 清理 staging 文件。
   - **T2（`ProjectSandboxProxyGenerator` 与草稿切换竞态）**：有 `projectRoot` 时生成后自动落入 `<projectRoot>/proxies/` 且全局缓存原文件保留；`projectRoot` 为空时直接返回全局缓存路径；生成途中 `projectRootProvider` 切换到另一草稿时绝不复制到错误目录。
   - **T3（`importMediaEntry` 携带代理收纳、保留相对代理与缺失代理脱敏）**：同时收纳外部原素材与外部代理；已有相对路径代理（`proxies/already.mkv`）与已在 `projectRoot` 下的代理原样保留不被误删；当外部缓存代理已被 LRU 清理缺失时，温和剔除该失效代理且原素材仍 `offline == false` 收纳成功。
2. `packages/studio_editor_ui/test/group_a_proxy_sandbox_reopen_20261231_test.dart`：
   - **T4（`uncollectedExternalMedia` 与保存-重开闭环）**：原素材已在 `<projectRoot>/originals/`（以及原素材为相对路径 `originals/a.mp4`）但代理在外部全局缓存时，`hasUncollectedExternalMedia == true`；经 `collectExternalMedia` 收纳后 `hasUncollectedExternalMedia == false`，`toProjectJson()` 写出相对路径 `proxies/<hash>-half.mkv`，`scanProjectJsonForAbsolutePaths` 为空；`restoreProjectJson()` 重开后代理 URI 指向 `<projectRoot>/proxies/<hash>-half.mkv` 且磁盘真实存在；外部缓存代理缺失时 `collectExternalMedia` 仍保留原素材在线不误标 `offline`。
3. **T5（回归与门禁）**：
   - `flutter analyze` 改动与新增文件 0 问题；
   - 回归 `group_a_step2_media_sandbox_20261228_test.dart`、`group_a_step2_portability_autosave_20261228_test.dart`、`group_a_step2_relink_panel_r4_20261228_test.dart`、`portability_p1_relative_paths_and_migration_test.dart`、`group_a_local_ai_relative_media_paths_20261231_test.dart`、`group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`、`native_workbench_archive_port_x4_20261225_test.dart`、`native_background_runners_registration_r4_test.dart` 与 `u3` 守卫（12/12）。
