# 组 A #3（P1-2）：本地 AI 媒体路径序列化相对化与跨沙盒重定位迁移（R3）

- **日期**：2026-12-31
- **分支**：`feat/studio-foundation-20261125`（基于远端 `215d207af5763df1f237d592ff1c32c41b2edc1c`）
- **归属**：组 A #3（跨端工程互通与归档：沙盒相对路径与归档打包零绝对路径泄漏）
- **责任人**：啾啾（须 字幕导出 / 音频 / 跨端 / 美术设计 4/4 审核同意后编码）
- **R2 → R3 修订摘要**（闭合跨端 1 项必改与 1 项小修、以及字幕导出 `lastIndexOf` 提示）：
  1. **[防离线原路径短路]** `legacyMediaUriRemap` 仅记录**真正成功重定位到新 `projectRoot` 下**的素材与代理条目（须同时满足 `resolvedUri != rawUri` 且 `assetResolver.toRelative(resolvedUri, projectRoot: root) != null`）；未迁移成功而保留旧绝对路径的离线条目绝不写入，放行给第 ②–④ 步处理。
  2. **[生产桌面等价用例]** T2 补测「既不传 `previousProjectRoot`、也不传 `findByHash`」的生产桌面正常重开旧草稿场景，验证第 ③ 步可正确重定位到新 `root` 且不误写回旧绝对路径。
  3. **[文档一致与 `lastIndexOf`]** §2.1 恢复规则与 §3.3 四步回退完全对齐；第 ③ 步截取 `/originals/`、`/proxies/` 明确使用 `lastIndexOf`。
- **R1 → R2 修订摘要**（闭合跨端 2 项必改与 1 项非阻塞建议）：
  1. **[对齐真实方法名]** 统一更正为 `assetResolver.tryExtractLegacyRelative`（`project_asset_resolver.dart:262`）。
  2. **[支持不传 `previousProjectRoot` 的正常桌面重开旧草稿]** 在 `restoreProjectJson()` 恢复 `media`（含 `proxies`）时同步构建 `legacyMediaUriRemap`（旧原始 `uri` → 新重定位运行时 `uri`）；`_restorePortableProfessionalPaths` 遇旧绝对路径时按序：① 查 `legacyMediaUriRemap[trimmed]` → ② 调 `assetResolver.tryExtractLegacyRelative(trimmed, previousProjectRoot: previousProjectRoot)` → ③ 从规范化路径截取已知工程资产后缀（`/originals/`、`/proxies/`）并经 `normalizeRelative` 校验后解析到新 `root` → ④ 均不命中再移除陈旧键；T2 补不传 `previousProjectRoot`（含 `findByHash` 与多素材）的桌面重开用例。
  3. **[非法相对路径剔除]** 恢复时对含 `..` 或反斜杠导致 `assetResolver.normalizeRelative(trimmed)` 抛 `ProjectAssetPathException` 的脏路径直接 `map.remove(key)` 剔除。

## 1. 背景与已复现问题（P1-2）

在只读审计中复现了本地 AI 路径导致的归档打包失败与跨沙盒迁移失效：

1. `ProfessionalWorkbenchController` 在运行本地 AI 后会将运行时绝对路径写入 `professional['clips'][clipId]`：
   - `asrMediaPath`（`professional_workbench_controller.dart:6072`）
   - `visionMediaPath`（`professional_workbench_controller.dart:6231`）
   - `mattingMediaPath`（`professional_workbench_controller.dart:6362`）
2. `DesktopWorkbenchSession.toProjectJson()`（`packages/studio_editor_ui/lib/workbench_session.dart:4970-4971`）原样输出 `'professional': professionalData`，未将上述 3 个路径键转为工程相对路径。
3. 导致两个直接故障：
   - **归档打包与解包失败**：运行过本地 AI 的工程调用 `StreamingProjectArchive.packWorkbenchBundle()` 时，`ProjectAssetResolver.scanProjectJsonForAbsolutePaths()`（`streaming_project_archive.dart:974,1102`）检出 `professional.clips.<id>.asrMediaPath: ASSET_PATH_SUSPECT_ABSOLUTE`，直接抛出 `ARCHIVE_PATH_SYNC_FAILED` 阻断打包。
   - **跨容器 / 跨目录重定位失效**：在 iOS/macOS 沙盒容器 UUID 变化或工程迁移至新根目录后，`restoreProjectJson()`（`workbench_session.dart:5353-5358`）会重定位 `media[].uri`，但未迁移 `professional` 中的 AI 路径，导致 `resolveAsrMediaPath()` / `resolveVisionMediaPath()` 继续返回旧容器的失效绝对路径。

## 2. 目标与边界

### 2.1 目标
与 `media[].uri`、`captionSidecars[].uri`、`fontRefUris` 保持完全一致的「运行时解析、持久化相对、恢复重定位」口径：
1. **序列化相对化（`toProjectJson()`）**：
   - 当 `webLogicalRelativePaths` 为真或 `projectRoot` 非空时，对 `professional['clips'][*]`（及顶层 `professional`，若存在）中的 `asrMediaPath`、`visionMediaPath`、`mattingMediaPath` 执行相对化：
     - 优先使用 `assetResolver.toRelative(val, projectRoot: root)`（或对 Web 逻辑相对路径使用 `assetResolver.normalizeRelative(val)`）；
     - 若路径不在 `projectRoot` 下但精确命中 `_media` 中某条素材的 `source.uri` 或 `proxies[*].uri`，复写为该素材对应的规范化相对路径（`_fallbackMediaRelativePath(entry)` 或 `proxies/${p.sourceHash}-${p.mode.name}.mkv`）；
     - 若仍为无法相对化的外部绝对路径（`posixAbsolute`/`windowsDrive`/`windowsUnc`/`fileUri`），在便携 JSON 输出中剔除该键（不改动内存中 `_professional`），确保 `ProjectAssetResolver.scanProjectJsonForAbsolutePaths(toProjectJson())` 恒为空，`StreamingProjectArchive.packWorkbenchBundle()` 正常通过。
   - 当 `!webLogicalRelativePaths && (projectRoot == null || projectRoot.isEmpty)` 时，保持既有原样行为，兼容无 `projectRoot` 单测。
2. **恢复重定位与旧草稿迁移（`restoreProjectJson()`）**：
   - 当 `root != null && root.isNotEmpty && !webLogicalRelativePaths` 时，对 `loadedProfessional['clips'][*]`（及顶层 `loadedProfessional`，若存在）中的上述 3 个键：
     - 若为合法相对路径（如 `originals/a.mp4`），经 `assetResolver.resolve(rel, projectRoot: root)` 解析为当前新根下的运行时路径；
     - 若为旧版草稿残留的绝对路径（如 `/old-container/projects/d1/originals/a.mp4`）：置 `hadLegacyAbsolutePaths = true`，按四级顺序迁移：① 查已成功重定位到新 `projectRoot` 的 `legacyMediaUriRemap` → ② `assetResolver.tryExtractLegacyRelative(val, previousProjectRoot: previousProjectRoot)` → ③ 用 `lastIndexOf` 截取 `/originals/`、`/proxies/` 后缀并经 `normalizeRelative` 校验后解析到新 `root` → ④ 均不命中则移除该陈旧键，使后续 `resolveAsrMediaPath()`/`resolveVisionMediaPath()` 干净回退至已重定位的 `session.mediaSources`；
     - 若为含 `..` 或反斜杠等导致 `normalizeRelative` 抛 `ProjectAssetPathException` 的非法相对路径，直接移除该脏键。
   - 保持 `toCommittedProjectJson()` 受益于 `toProjectJson()`（面板会话快照同样零绝对路径泄漏）。

### 2.2 明确不做的事（边界）
- 仅改动 1 个产品文件：`packages/studio_editor_ui/lib/workbench_session.dart`；
- 不改动 `packages/studio_document/lib/project_asset_resolver.dart`、`packages/studio_store/lib/streaming_project_archive.dart` 或 `professional_workbench_controller.dart`；
- 不改动任何现有测试文件、UI 布局或诚实性门禁，零 `dart:io`。

## 3. 具体设计（`packages/studio_editor_ui/lib/workbench_session.dart`）

1. 新增私有常量：
   ```dart
   static const Set<String> _portableProfessionalMediaPathKeys = <String>{
     'asrMediaPath',
     'visionMediaPath',
     'mattingMediaPath',
   };
   ```
2. 新增私有纯辅助方法 `_serializePortableProfessional(Map<String, dynamic> raw)`：
   - 若 `!webLogicalRelativePaths && (projectRoot == null || projectRoot.isEmpty)` 直接返回 `raw`。
   - 浅/结构化拷贝 `raw`（仅在命中路径键时拷贝对应 clip map 与 `clips` map，不污染 `_professional` 内存状态），对每个目标键调用 `_serializeProfessionalMediaPath(String value)`：
     - 空白字符串原样保留；
     - 若 `webLogicalRelativePaths`：尝试 `assetResolver.normalizeRelative(trimmed)`，失败时按 `_media` 精确匹配 `source.uri`/`proxies[*].uri` 取对应相对路径，仍失败且 `classifyLegacy` 属绝对/文件 URI（或 `blob:`）时返回 `null`（剔除该键）；
     - 否则（`root` 非空）：先尝试 `assetResolver.toRelative(trimmed, projectRoot: root)`；抛出 `ProjectAssetPathException` 时按 `_media` 精确匹配 `source.uri`/`proxies[*].uri` 取对应相对路径；仍无匹配且 `classifyLegacy` 为绝对/文件 URI 时返回 `null`（剔除该键）。
   - 在 `toProjectJson()`（`:4971`）改为 `'professional': _serializePortableProfessional(professionalData)`。
3. 在 `restoreProjectJson()` 恢复 `media`（含 `proxies`）时同步构建 `final legacyMediaUriRemap = <String, String>{};`（**仅写入真正成功重定位到新 `projectRoot` 下的条目**，即同时满足 `resolvedUri != rawUri` 且 `assetResolver.toRelative(resolvedUri, projectRoot: root) != null`；未迁移成功而保留旧绝对路径的离线条目绝不写入，避免 `oldAbs -> oldAbs` 短路后续回退），并新增私有纯辅助方法 `_restorePortableProfessionalPaths(Map<String, dynamic> loadedProfessional, {required String root, String? previousProjectRoot, Map<String, String> legacyMediaUriRemap = const {}})`（返回 `({bool hadLegacyAbsolute, int migrated})`）：
   - 在 `restoreProjectJson()`（`:5355` 之后、`lastMigrationReport` 构造之前），当 `root != null && root.isNotEmpty && !webLogicalRelativePaths` 时调用，将 `hadLegacyAbsolute` 合并进 `hadLegacyAbsolutePaths`、`migrated` 累加进 `migratedCount`；
   - 对每个目标键：
     - `final kind = assetResolver.classifyLegacy(trimmed);`
     - 若属于 `posixAbsolute`/`windowsDrive`/`windowsUnc`/`fileUri`：
       - 置 `hadLegacyAbsolute = true`；
       - ① 若 `legacyMediaUriRemap[trimmed]` 命中，直接写入新运行时 `uri` 并 `migrated++`；
       - ② 否则调用 `assetResolver.tryExtractLegacyRelative(trimmed, previousProjectRoot: previousProjectRoot)`，非空则写入 `assetResolver.resolve(extracted, projectRoot: root)` 并 `migrated++`；
       - ③ 否则在统一 `/` 后的路径上用 `lastIndexOf` 截取最后一次出现的已知工程资产目录后缀（`/originals/` 或 `/proxies/`）并经 `assetResolver.normalizeRelative` 校验，成功则写入 `assetResolver.resolve(rel, projectRoot: root)` 并 `migrated++`；
       - ④ 仍无法迁移（其他机器不可定位外部路径）则 `map.remove(key)`；
     - 否则尝试 `assetResolver.normalizeRelative(trimmed)`：成功则写入 `assetResolver.resolve(norm, projectRoot: root)`；抛 `ProjectAssetPathException`（含 `..` 或反斜杠的非法相对路径）则直接 `map.remove(key)` 剔除。

## 4. 跨端 / 音频 / 字幕导出 / 美术设计影响核查

- **跨端**：纯 Dart 零 `dart:io`，iOS/macOS 沙盒容器 UUID 变化、Windows/POSIX 跨端解包迁移后 AI 路径自动重定位，归档扫描 0 泄漏。
- **音频**：本地 Whisper ASR 与语音增强读取 `asrMediaPath` 迁移后始终命中新根目录下的音频源，不读失效旧容器路径。
- **字幕导出**：运行本地 Whisper 字幕后工程可正常 `StreamingProjectArchive.packWorkbenchBundle()` 打包与跨端解包。
- **美术设计**：视觉追踪（`visionMediaPath`）与人像抠图（`mattingMediaPath`）保存/迁移/归档行为一致，不改动 UI。

## 5. 测试计划（仅新增 1 个测试文件，不改现有测试）

新增 `packages/studio_editor_ui/test/group_a_local_ai_relative_media_paths_20261231_test.dart`：
- **T1（序列化相对化 + 归档打包端到端）**：在 `projectRoot = /sandbox/projects/d1` 下对媒体 `originals/a.mp4` 写入 `asrMediaPath`/`visionMediaPath`/`mattingMediaPath`（含运行本地 Whisper ASR 真实写回）→ `toProjectJson()` 中 3 个键全部序列化为 `originals/a.mp4`，`ProjectAssetResolver.scanProjectJsonForAbsolutePaths(saved)` 为空，且内存中 live 路径不受影响；
- **T2（跨容器重定位与旧草稿迁移）**：
  - 将 T1 保存的便携 JSON 恢复到新根目录 `/new-container/projects/d1` → `resolveAsrMediaPath()` 与 `resolveVisionMediaPath()`、`mattingMediaPath` 均自动解析为 `/new-container/projects/d1/originals/a.mp4`；
  - 将含旧版绝对路径 `/old-container/projects/d1/originals/a.mp4` 的旧草稿恢复到 `/new-container/projects/d1`（**含不传 `previousProjectRoot`、仅经 `findByHash` 的多素材场景**）→ `lastMigrationReport.hadLegacyAbsolutePaths == true`、`migratedCount >= 3`，多素材下 `asrMediaPath` 精准重定位到目标素材而非误退回首条素材；
  - **生产桌面等价场景（既不传 `previousProjectRoot`、也不传 `findByHash`）**：旧绝对 `media[].uri` 处于未迁移离线状态时，不会向 `legacyMediaUriRemap` 写入 `oldAbs -> oldAbs`，第 ③ 步仍可将 `/old-container/projects/d1/originals/b.mp4` 重定位到 `/new-container/projects/d1/originals/b.mp4`（且无旧绝对路径残留）；
  - 含 `../escape.mp4` 或反斜杠的非法相对路径恢复时被直接剔除，不留脏路径；
  - 含不可迁移外部绝对路径 `/other-machine/raw/x.mp4` 的旧草稿恢复时自动清除陈旧键，回退到已重定位的 `session.mediaSources`；
- **T3（外部未收纳路径防泄漏 + 无 `projectRoot` 兼容）**：
  - 当 `asrMediaPath` 命中外部未收纳 `_media` 条目时序列化为对应相对路径；当指向完全未知的外部绝对路径时从便携 JSON 剔除，确保 `scanProjectJsonForAbsolutePaths` 为空；
  - 当 `projectRoot == null` 且 `!webLogicalRelativePaths` 时保持原值不破坏无根单测。

回归必跑（全部原样不改）：
- `packages/studio_editor_ui/test/group_a_local_ai_source_fingerprint_guard_20261230_test.dart`
- `packages/studio_editor_ui/test/group_a_step2_portability_autosave_20261228_test.dart`
- `packages/studio_editor_ui/test/portability/portability_p1_relative_paths_and_migration_test.dart`
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（带 `LD_LIBRARY_PATH=/tmp/sqlite-3541-step5`）
- `flutter analyze` 0 问题。
