# 组 A #3：桌面宿主归档接线（排除未使用素材与递归文件夹重连）及 X33/X12 归档测试修复规划 R1

> **For agentic workers:** 按 superpowers:executing-plans 执行，遵守本仓库四步流程。字幕导出、音频、跨端、美术设计 4/4 同意前不编码。

**Goal:** 桌面用户可打包仅时间线在用的素材，并从指定文件夹及子文件夹找回离线素材；恢复既有 X12、X33 归档测试。

**Architecture:** 复用 `cc2b484e` 已合入的存储层与面板能力。`NativeWorkbenchArchivePort` 实现既有可选归档接口；桌面 `main.dart` 在应用根部注入 Web 安全的 `InheritedWidget`，同时覆盖素材箱和跨端工程交接面板中的离线素材面板。

**Tech Stack:** Flutter / Dart、`studio_store`、`studio_editor_ui`、`studio_demo`、`flutter_test`。

- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 负责：`@啾啾`
- 基线：`origin/feat/studio-foundation-20261125` @ `8e0e7de7`（包含 `f6cdd7a4`）
- 分支：`jiujiu/archive-host-wiring-20261231`
- 状态：R2，规划 R1 `c3ff0c73` 已齐 4/4 只读审查；已完成纯 RED → GREEN 编码，待代码审查。（R1 提交仅新增本文档，零 Dart 改动。）

## 0. 完整总清单

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档（本切片）
4. 后台任务中心
5. 全量测试

### 组 B（其余总清单）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频/字幕/跨端三条专项线收口
4. 六端全量可视化交互测试

### 2026-12-31 商业化新增两项
1. 全站多语言接入：将 `studio_i18n_a11y` 5 语种（英、简中、日、西、阿）与 RTL 逐步接入主工作台及各面板，替代硬编码文案。
2. 多皮肤动态令牌：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 `EditingBayTokens` 静态色值升级为可动态切换的 ThemeExtension/令牌层。

组 A、组 B 与两项商业化新增内容全部保留，互不替代。组 A 第 5 项全量测试、组 B 第 4 项六端全量可视化交互测试继续暂停，等其他功能与 UI 工作全部完成后再继续。六端标准不变：iOS、Android、Windows、Linux、macOS、Web 各自 ≥10000 条互不相同、按平台分别设计并实际执行的可视化交互用例。本切片只做定向测试。

## 1. HANDOFF.md 冲突审计与严格文件边界

- 开工前只读核对了 `/workspace/agent-foundation-20261125` 的远端（当时 `f6cdd7a4`），在独立克隆中读取 `docs/plans/HANDOFF.md`，并核对了 `8e0e7de7` 的最新台账。
- 台账第 46 行：上一刀 `docs/plans/2026-12-31-group-a-archive-unused-exclusion-and-folder-relink-r1.md` 已合入推送（`cc2b484e`），桌面宿主接线及 X33/X12 编译错误留待后续独立切片。本切片承接这两项。
- 台账第 20 行提到 `offline_media_relink_panel.dart`，来自另一账号已合入的 X35 打磨（`57a2aa72`）；本账号随后在 `e6354fc4` 增补过该文件。当前没有进行中的独占认领。本切片保留 X35 的视觉、语义和全部既有 Key；若对方重新认领，先协调。
- `apps/studio_demo/lib/main.dart` 和 `native_workbench_archive_port.dart` 在台账中仅见于已合入切片。

| 并行轨道 | 避开的文件 | 结论 |
| --- | --- | --- |
| 另一 bot 账号 PEC | `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`、`packages/studio_editor_ui/lib/professional_workbench_panels.dart`、`docs/plans/2026-12-31-group-b-pec-native-transition-adjustment-layer-r1.md` 所列 9 个文件，以及变速曲线和监视器等 PEC 文件 | 零交集 |
| 组 A #1 滑块撤销 | `studio_workbench_inspector.dart` 及对应测试 | 零交集；不改 `workbench_session.dart` |
| 全站多语言 R1 | `creation_hub.dart`、`desktop_workbench_shell.dart`、`compact_workbench_drawer.dart`、`workbench_locale.dart`、`studio_i18n_a11y` | 零交集 |
| 美术 M47 | `workbench_editing_bay_theme.dart`、`workbench_theme_switcher_panel.dart` 及 M47 测试 | 零交集，只使用既有令牌 |
| 音频 A36 | `audio_envelope_loudness_strip.dart` 及 A36 测试（基线已合入） | 零交集 |
| 字幕 C38 | `caption_batch_diagnostics_panel.dart` 及 C38 测试（基线已合入） | 零交集 |
| 跨端 X39 | `packages/studio_peer_io/lib/compute_live_failover_runner.dart` 及 X39 测试 | 零交集 |

### 严格文件边界：编码阶段共 8 个文件

规划阶段只新增并提交第 1 项。4/4 通过后只允许修改：

1. `docs/plans/2026-12-31-group-a-archive-desktop-host-wiring-and-test-fix-r1.md`：修订与实测记录。
2. `apps/studio_demo/lib/native_workbench_archive_port.dart`：原生归档排除、递归扫描和 Linux 目录选择。
3. `apps/studio_demo/lib/main.dart`：仅在正常工作台根部包裹注入作用域。
4. `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`：Web 安全的注入作用域、扫描取消、目录选择和定位。
5. `packages/studio_store/lib/streaming_project_archive.dart`：仅新增一个只读、可取消的流式文件哈希方法。
6. `apps/studio_demo/test/group_a_archive_desktop_host_wiring_20261231_test.dart`（新增测试）：T1–T6。
7. `packages/studio_editor_ui/test/streaming_archive_panel_x12_20261225_test.dart`（既有测试修复）。
8. `packages/studio_editor_ui/test/streaming_archive_panel_x33_20261227_test.dart`（既有测试修复）。

不修改：上表列出的并行文件；`streaming_archive_panel.dart`（已能自动识别可选接口）；`media_bin_panel.dart`；`cross_device_project_handoff_panel.dart`；`shell_panel_host.dart`；跨账号热点 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart` 与 `studio_workbench_monitor.dart`；`workbench_session.dart`；`apps/studio_web`；所有 `pubspec.yaml`、`pubspec.lock` 和 `analysis_options.yaml`。

本次规划提交只包含本文档且不推送。集成方下次更新 `docs/plans/HANDOFF.md` 时，登记本切片、上述 8 个文件及审核状态。编码前、代码送审前、合入推送前再次 `git fetch` 并核对 `HANDOFF.md`；发现新冲突时先协调，超出边界须补规划并重新送审。

## 2. 现状核对

| 位置 | 已实现 | 本切片要补的缺口 |
| --- | --- | --- |
| `packages/studio_store/lib/streaming_project_archive.dart:940` | `packWorkbenchBundle` 支持 `includeUnusedAssets`（默认 true）和 `runtimeSourcePaths`，返回排除数量与字节数 | 打包逻辑无需改变 |
| `packages/studio_editor_ui/lib/streaming_archive_panel.dart:87` | 可选接口 `WorkbenchArchiveUnusedAssetOptionPort`；开关 `streaming-archive-only-used-assets` 默认关闭 | 桌面端口未实现该接口，开关禁用并提示不支持 |
| `apps/studio_demo/lib/native_workbench_archive_port.dart` | :431 实现基础打包与解包；:14 `listLocalDirectoryFiles` 只列直接子文件 | 缺排除能力与递归扫描 |
| `packages/studio_editor_ui/lib/offline_media_relink_panel.dart` | 已有递归预览、逐项勾选、确认和定位回调 | `media_bin_panel.dart:1250`、`cross_device_project_handoff_panel.dart:1235` 均未注入递归扫描器和定位回调 |
| `apps/studio_demo/lib/main.dart:320-325` | 注入同目录列表函数和原生归档端口 | 未注入递归扫描 |

## 3. 宿主接线设计

### 3.1 接入点选择

基线仓库中不存在 `ArchiveIoBundle` 类型，也不存在 `apps/studio_demo/lib/studio_desktop_shell_app.dart`。实际入口是 `apps/studio_demo/lib/main.dart` 创建的 `StudioDesktopShellApp`，该类定义在跨账号热点 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`；实际归档接口是 `WorkbenchArchivePort`、`WorkbenchArchiveUnusedAssetOptionPort` 和 `NativeWorkbenchArchivePort`。本方案直接扩展现有的独立原生适配文件，并通过根部作用域注入 UI，不另建同义的打包容器，避免修改外壳热点和中间传递文件。

逐层传参需要改 `studio_desktop_shell_app.dart`、`shell_panel_host.dart`、`media_bin_panel.dart`、`cross_device_project_handoff_panel.dart`；全局单例会在多个会话和测试之间串状态。两者均不采用。

### 3.2 归档排除未使用素材

类声明改为：

```dart
final class NativeWorkbenchArchivePort
    implements WorkbenchArchivePort, WorkbenchArchiveUnusedAssetOptionPort {
```

把现有 `pack`（:455-530）的函数体抽成私有方法 `_pack`，参数与原方法相同，另加 `required bool includeUnusedAssets`：

- 原 `pack(...)` 保留签名，转发全部参数并传 `includeUnusedAssets: true`。
- 新增 `@override Future<WorkbenchArchiveUiOutcome> packWithUnusedAssetOption(...)`，完全按照 `streaming_archive_panel.dart:87-97` 的签名实现，包括默认值 `Map<String, String> runtimeSourcePaths = const <String, String>{}` 与 `bool includeUnusedAssets = true`，并转发全部参数。
- `_pack` 向 `_archive.packWorkbenchBundle` 传入 `includeUnusedAssets` 和原始 `runtimeSourcePaths`。
- 成功的 `WorkbenchArchiveUiOutcome` 增加 `excludedUnusedAssetCount: result.excludedUnusedAssetCount` 和 `excludedUnusedAssetBytes: result.excludedUnusedAssetBytes`。

保留工程根目录解析、三种模式映射、开始前取消、进度中协作取消、`StudioException` / `FileSystemException` 错误映射、解包和收纳逻辑。失败结果沿用现有构造，排除统计保持默认 0。

### 3.3 Web 安全的递归重连注入

在 `offline_media_relink_panel.dart` 中新增以下内容，不新增 import：

```dart
final class WorkbenchRelinkException implements Exception {
  const WorkbenchRelinkException(this.code, this.messageZh);
  final String code;
  final String messageZh;
  @override
  String toString() => messageZh;
}

typedef CancellableRecursiveDirectoryScanner =
    Future<List<RelinkScanEntry>> Function(
  String directory, {
  required bool computeSha256,
  required bool Function() isCancelled,
});

class WorkbenchRelinkHostScope extends InheritedWidget {
  const WorkbenchRelinkHostScope({
    super.key,
    required this.scanner,
    required this.cancellableScanner,
    this.pickDirectory,
    required super.child,
  });

  final RecursiveDirectoryScanner scanner;
  final CancellableRecursiveDirectoryScanner cancellableScanner;
  final Future<String?> Function()? pickDirectory;

  static WorkbenchRelinkHostScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WorkbenchRelinkHostScope>();

  @override
  bool updateShouldNotify(WorkbenchRelinkHostScope oldWidget) =>
      scanner != oldWidget.scanner ||
      cancellableScanner != oldWidget.cancellableScanner ||
      pickDirectory != oldWidget.pickDirectory;
}
```

面板在 `didChangeDependencies` 缓存作用域。扫描器优先级为：显式 `widget.recursiveDirectoryScanner` > 根部作用域 > 无。搜索分支（:728）、按钮语义（:1672）和按钮回调（:1680）使用同一个解析结果。存在显式扫描器时，不显示宿主的目录选择按钮。两者都没有且存在离线素材时，递归按钮禁用，显示页内文字「当前平台不支持按文件夹递归搜索，可使用单个重新链接」，Key 为 `offline-recursive-relink-unsupported`。`_describe` 遇到 `WorkbenchRelinkException` 时直接显示其中文消息。

`apps/studio_demo/lib/main.dart` 增加 import `package:studio_editor_ui/offline_media_relink_panel.dart`，将 :253-528 的正常分支改为：

```dart
: WorkbenchRelinkHostScope(
    scanner: scanLocalDirectoryRecursively,
    cancellableScanner: scanLocalDirectoryRecursivelyCancellable,
    pickDirectory: Platform.isLinux ? pickLocalRelinkDirectory : null,
    child: StudioDesktopShellApp(
      // 保留现有全部构造参数
    ),
  ),
```

`STUDIO_SIGNED_IMPORT_PREVIEW` 的 `SkillImportHost` 分支不变。保留字面量 `listDirectoryFiles: listLocalDirectoryFiles` 和 `archivePort: NativeWorkbenchArchivePort(`，满足 X4 静态守卫。作用域位于外壳之上，两个现有挂载点都能读取。

### 3.4 原生递归扫描

在 `StreamingProjectArchive` 中新增只读方法（`_DigestSink` 的字段为 `digest`，见 :111）：

```dart
Future<({String hash, int bytes})> hashFileForRelink(
  File file, {
  required bool Function() isCancelled,
}) async {
  final sink = _DigestSink();
  final input = crypto.sha256.startChunkedConversion(sink);
  var total = 0;
  final raf = await file.open(mode: FileMode.read);
  try {
    while (true) {
      if (isCancelled()) {
        throw const StudioException('ARCHIVE_CANCELLED');
      }
      final chunk = await raf.read(64 * 1024);
      if (chunk.isEmpty) break;
      input.add(chunk);
      total += chunk.length;
    }
    if (isCancelled()) {
      throw const StudioException('ARCHIVE_CANCELLED');
    }
  } finally {
    await raf.close();
  }
  input.close();
  return (hash: 'sha256:${sink.digest!}', bytes: total);
}
```

此方法只新增，不改变既有打包和解包。

原生适配文件增加两个 import：`package:studio_editor_ui/offline_media_relink_panel.dart` 和 `package:file_selector_platform_interface/file_selector_platform_interface.dart`。新增：

```dart
Future<List<RelinkScanEntry>> scanLocalDirectoryRecursively(
  String directory, {
  required bool computeSha256,
}) => scanLocalDirectoryRecursivelyCancellable(
  directory,
  computeSha256: computeSha256,
  isCancelled: () => false,
);

Future<String?> pickLocalRelinkDirectory() =>
    FileSelectorPlatform.instance.getDirectoryPath(
      confirmButtonText: '选择文件夹',
    );
```

`scanLocalDirectoryRecursivelyCancellable` 的签名与 `CancellableRecursiveDirectoryScanner` 一致，使用栈迭代遍历：

| 项目 | 规则 |
| --- | --- |
| 输入路径 | 去除首尾空白；空路径抛 `RELINK_SCAN_INVALID_DIRECTORY`「请输入要搜索的文件夹路径」。接受普通文件系统路径，相对路径转为绝对路径。返回路径保持所选绝对目录作为前缀，使面板能显示相对子路径。 |
| 根目录 | 不存在或不是目录时抛 `RELINK_SCAN_NOT_FOUND`「找不到所选文件夹，请检查路径」。用户明确选择的根目录可以是目录链接；开始时记录其规范路径。拒绝直接扫描文件系统根目录，提示选择具体素材文件夹。 |
| 符号链接 | 根目录以下的文件链接、目录链接和悬空链接全部跳过。读取前用 `FileSystemEntity.type(path, followLinks: false)` 确认是普通文件，并确认其规范路径位于根目录规范路径内；否则跳过。只返回普通文件。 |
| 哈希 | `computeSha256 == true` 时调用 `StreamingProjectArchive().hashFileForRelink`，返回带 `sha256:` 前缀的摘要。现有 `FfmpegMediaProbe` 保存裸十六进制，面板的 `_normalizeSha256` 已能统一比较。为 false 时 `sha256` 为 null，不读取文件内容。同时返回 `bytes`。 |
| 排序 | 按路径字典序排序后返回不可修改列表。 |
| 上限 | 最多 20000 个普通文件、50000 个目录项、64 层深度。超限抛 `RELINK_SCAN_LIMIT`「文件夹内容过多或层级过深，请选择更具体的子文件夹」，不返回部分结果。 |
| 权限与文件变化 | 任一目录或文件无法读取时整次失败，抛 `RELINK_SCAN_IO_ERROR`「无法读取所选文件夹中的部分内容，请检查权限后重试」。哈希前后比较文件长度和修改时间；变化则抛 `RELINK_SCAN_CHANGED`「扫描期间文件发生变化，请重新搜索」。 |
| 取消 | 每个目录项、每个数据块以及返回之前检查取消；取消抛 `RELINK_SCAN_CANCELLED`「已取消递归搜索，工程未修改」。捕获哈希方法的 `ARCHIVE_CANCELLED` 并转换为此错误。扫描全程只读。 |

错误类型统一为 `WorkbenchRelinkException`。旧的 `listLocalDirectoryFiles` 保持不变。

## 4. 对齐剪映的用户交互与路径边界

### 4.1 导出打包工程

1. 用户在素材箱或跨端工程交接面板展开归档面板（`streaming-archive-toggle`）。面板有未应用修改时，沿用 `ARCHIVE_UNAPPLIED_PANEL_SESSION` 拦截，提示先应用或取消。
2. 选择打包模式：完整原件 `originals`（适合换设备交付）、代理 `proxies`（体积较小，原件按既有规则记录为外部引用）、仅链接 `linked`（只记录链接，不嵌入媒体）。
3. 默认不勾选「仅打包时间线在用素材」，即打包全部素材，保留备用素材。勾选后只打包当前时间线视频与音频片段、预制件、专业序列及嵌套序列引用的素材及其代理。字幕侧车、字体、专业 blobs 保守全部保留；工程缺少 `clips` 列表时不排除任何素材。
4. 保存路径默认 `<数据根目录>/archives/studio_project_bundle.zip`。数据根目录为 `STUDIO_DEMO_DATA_DIR`，未设置时使用既有系统临时目录下的默认目录。用户可修改保存路径。
5. 点击打包后进入既有 `archive:write` 后台任务，页内显示进度并可取消。开关关闭时调用原 `port.pack`；打开时调用 `packWithUnusedAssetOption(includeUnusedAssets: false)`。两条路径都传 `session.runtimeSourcePathsForArchive()`。
6. 成功后显示输出路径、去重数量，以及「已排除未使用素材 N 个 · 节省 X」。排除只影响归档副本；当前工程、素材箱、磁盘原文件不变，也不产生撤销记录。
7. 在用素材缺失时沿用失败提示，不把不完整包显示为成功。用户可先重连素材再重新打包。取消或切换工程沿用既有处理，不残留半成品。

### 4.2 导入工程包

1. 用户在归档面板填入工程包路径和解包目录。默认解包目录为 `<数据根目录>/archives/unpacked`。
2. 点击解包后，宿主先校验解包目录，store 再校验包内条目路径、大小和校验和。跨端交接面板解包成功后保留待应用状态，用户确认后才应用，不自动覆盖当前工程。
3. 导入后若仍有离线素材（代理模式、仅链接模式或旧工程），用户在离线素材面板发起「按文件夹递归搜索重连」。
4. 素材收纳继续使用既有 `adoptNativeUnpackedArchiveDirectory`，仅收纳既有白名单目录 `originals/`、`proxies/`、`captions/`、`fonts/`、`assets/` 及既有允许的队列文件，并拒绝符号链接。

### 4.3 递归重连（对齐剪映「链接媒体」）

1. 点击「按文件夹递归搜索重连」，页内展开目录输入框。Linux 桌面额外显示「选择文件夹」（Key `offline-recursive-pick-directory`），调用操作系统目录选择器。选中后只填入路径，用户再点「搜索」；关闭选择器时保持原输入；选择器报错时页内提示手动输入路径。选择器返回时若面板已销毁或工程已切换，丢弃结果。macOS / Windows 当前没有声明对应的桌面 file_selector 依赖，因此保留手动输入路径，不新增依赖。
2. 「校验 SHA-256（推荐）」默认勾选。搜索只生成预览，列出相对子路径、匹配依据和仍缺失的素材；此时不改工程、不入撤销栈。
3. 匹配继续要求文件名等于素材名或源 URI 基名，默认校验内容哈希；同名不同内容的文件列为仍缺失，多个候选按路径字典序确定。重命名过的文件使用单行「重新链接」。
4. 用户可逐项取消勾选，再点「确认重连 N 个」。确认时再次探测文件，校验哈希、类型和时长，并按既有流程收纳到工程目录。整批为一步撤销，撤销和重做沿用 `DesktopWorkbenchSession.undo/redo`。
5. 现有 `prepareBatchRelinkOfflineMedia` 会遍历全部离线素材，并按文件名匹配候选。为防止取消勾选的同名素材被连带重连，确认前在面板内预检：对每个离线素材，按与会话方法相同的规则计算它会匹配到的已选路径集合。若未勾选素材的集合非空，或已勾选素材的集合包含预览路径以外的其他路径，则整次不提交，提示「所选文件与其他同名离线素材存在重连冲突，请调整勾选或使用单个“重新链接”」。准备完成后、提交前，再检查 `prepared.replacements` 的键是否全部属于已勾选集合；否则不提交。无需修改 `workbench_session.dart`。
6. 桌面递归扫描期间，「取消」按钮保持可用。取消后标记本次扫描已取消并丢弃结果；等待当前扫描退出后再解除忙碌状态，避免旧结果覆盖新搜索。面板销毁、会话对象切换或注入作用域变化时，同样取消扫描并清除预览。保留既有草稿与工程代次检查：预览后工程发生变化，放弃预览并提示重新搜索。
7. 桌面作用域下，未显式传入 `onLocateMissingMedia` 时，面板提供默认行为：在 `widget.session.clips` 中找出 `assetId` 等于该素材 id 的片段，按 `startUs`、再按片段 `id` 排序，对第一个片段调用 `selectClip(id)` 和 `scrubTo(startUs)`，页内显示「已定位到时间线片段」。没有对应片段时显示「该素材未在当前时间线中使用」。显式定位回调优先。定位只改变选择和播放头，不入撤销栈；不承诺时间线视口自动滚动。Web 和未注入作用域的面板保持原样。

### 4.4 路径边界

- 打包读取根目录保持现有优先级：`projectJson['projectRoot']` 非空时用它，否则用 `NativeWorkbenchArchivePort.defaultProjectRoot`（桌面为 `<数据根目录>/projects`）。传给 store 的 JSON 副本移除 `projectRoot`，不修改调用方数据。本切片不改变默认根目录解析。
- 外部素材通过运行时 `runtimeSourcePaths` 读取；归档内工程改写为包内相对路径，保留 `ARCHIVE_PATH_SYNC_FAILED` 路径泄漏守卫，不把本机绝对路径写入归档。
- 解包目标与当前活跃工程根目录相同或互为父子目录时，继续返回 `ARCHIVE_DESTINATION_IN_USE`。Windows 盘符路径沿用既有规范化比较。
- 包内越界路径 `ARCHIVE_UNSAFE_ENTRY`、校验失败 `ARCHIVE_CHECKSUM_MISMATCH`、损坏包等继续 fail-closed，不覆盖当前工程。
- 递归扫描只读取用户指定目录，不跟随子级符号链接，不删除、移动或改写扫描到的原文件。

## 5. X12 / X33 测试修复

### 根因

提交 `9932825a`（2026-12-28）给 `streaming_archive_panel.dart:74` 的 `WorkbenchArchivePort.pack` 新增了命名参数 `Map<String, String> runtimeSourcePaths = const <String, String>{}`。X12（2026-12-25）和 X33（2026-12-27）的测试替身没有同步。Dart 要求实现类接受被实现方法的全部命名参数。

本工作区实际分别运行得到：

```text
test/streaming_archive_panel_x12_20261225_test.dart:17:37: Error: The method '_FakeArchivePort.pack' has fewer named arguments than those of overridden method 'WorkbenchArchivePort.pack'.
test/streaming_archive_panel_x33_20261227_test.dart:22:37: Error: The method '_ControllableArchivePort.pack' has fewer named arguments than those of overridden method 'WorkbenchArchivePort.pack'.
```

### 修复

在两个文件各自 `pack` 参数列表的 `required void Function(WorkbenchArchiveUiProgress progress) onProgress,` 之后加入：

```dart
Map<String, String> runtimeSourcePaths = const <String, String>{},
```

- X12：`_FakeArchivePort.pack`，从 :17 开始，在 :21 后插入。
- X33：`_ControllableArchivePort.pack`，从 :22 开始，在 :26 后插入。
- 函数体和原有断言不变。两个替身继续只实现基础接口，保留旧端口兼容性覆盖。不删除产品接口参数，不用 `noSuchMethod` 掩盖错误。

X33 T5（:564 起）的精确导入白名单缺少面板第 7 行现有的导入。该导入由 `28fecad5`（2026-12-28）加入，对应依赖是 Web 安全的。编译错误使这项静态测试目前无法运行；比对两份源码可知，编译恢复后该项会失败。修复时保持白名单精确匹配，在预期列表的以下两行之间插入新行：

```dart
"import 'workbench_editing_bay_theme.dart';",
"import 'package:studio_media_cache/studio_media_cache.dart';",
"import 'workbench_session.dart';",
```

保留全部禁止项（`dart:io`、弹窗、硬编码色值等），不放宽为包含匹配，不删除产品文件中的既有导入。本切片不改 `streaming_archive_panel.dart`。

静态检索还发现另外 6 个测试文件存在同类旧替身，均位于 `packages/studio_editor_ui/test/`：`cross_device_project_handoff_panel_x17_20261225_test.dart`、`cross_device_project_handoff_panel_x2_20261225_test.dart`、`cross_device_shell_handoff_wiring_x3_20261225_test.dart`、`cross_device_unpacked_apply_x5_20261225_test.dart`、`p3_landscape_workbench_u10_20261225_test.dart`、`portability/portability_p3_workbench_ui_test.dart`。这些文件本轮未运行，不纳入本切片，留待另行规划修复；本切片不宣称全仓归档测试都已通过。

## 6. TDD 测试计划

### RED → GREEN 顺序

1. **记录基线**：在 `packages/studio_editor_ui` 分别运行 X12、X33，记录编译错误。
2. **纯 RED**：只新增 `apps/studio_demo/test/group_a_archive_desktop_host_wiring_20261231_test.dart`，不改任何 `lib/`。在 `apps/studio_demo` 运行：

```bash
flutter test --no-pub --concurrency=1 test/group_a_archive_desktop_host_wiring_20261231_test.dart
```

预期非零退出，记录 `ARCHIVE_HOST_PURE_RED_EXIT_CODE` 和日志。若因新增 API 尚未定义而编译失败，如实记为编译型 RED。
3. **GREEN**：实现第 2–5 项产品文件改动，并修复 X12、X33；重新逐文件运行至全部通过。
4. **回归与静态检查**：执行下列串行清单，对本次改动的 Dart 文件运行 `flutter analyze --no-pub`，预期无问题。最后核对改动只涉及 8 个文件。

### T1–T6

新增测试的临时目录在每个用例后清理。工程 JSON 参照 `apps/studio_demo/test/native_workbench_archive_port_x4_20261225_test.dart` 的 `buildFixtureProject`；离线素材参照 `packages/studio_editor_ui/test/group_a_archive_unused_exclusion_relink_20261231_test.dart` 的 `_offlineEntry`。Widget 测试中的真实文件 IO 使用 `tester.runAsync`。

- **T1 默认兼容**：临时工程含在用素材、未使用素材及其代理。以 `originals` 模式分别调用原 `pack` 和 `packWithUnusedAssetOption(includeUnusedAssets: true)`；解包后两者都保留全部素材，manifest 不含排除字段，排除统计为 0。另以 `proxies` 和 `linked` 验证默认调用仍成功。
- **T2 排除、引用闭包与运行时路径**：挂载使用真实原生端口的 `StreamingArchivePanel`，勾选仅打包在用素材并打包。端口级用例覆盖视频片段、音频片段、预制件、带 `asset-` 前缀的嵌套序列引用，以及通过运行时映射读取的外部在用素材；在用素材全部进入归档，未使用素材及代理不进入。排除统计与实际字节一致，界面出现 `streaming-archive-excluded-unused`。调用方 JSON 和磁盘原文件不变；归档 JSON 不含临时目录绝对路径。移除 `clips` 后不排除任何素材；在用素材缺失返回 `ARCHIVE_MISSING_SOURCE`。
- **T3 归档取消与解包守卫**：打包开始前取消、进度回调中取消，均返回 `ARCHIVE_CANCELLED` 且不发布目标文件；篡改归档后解包失败；解包到活跃工程根目录返回 `ARCHIVE_DESTINATION_IN_USE`。
- **T4 原生递归扫描**：在临时目录根部、`a/b/` 和中文目录下各放文件，并创建指向外部的文件链接和指回根目录的目录链接。开启哈希时返回全部普通文件，排序确定，SHA-256 与已知摘要一致，不包含链接；关闭哈希时哈希为空。空路径、不存在目录、取消、深度超过 64 层分别返回对应错误码。旧同目录列表函数仍不递归。
- **T5 作用域内重连完整交互**：用 `WorkbenchRelinkHostScope` 包裹离线素材面板，不传显式扫描器。假目录选择器关闭时输入不变，选中后填入临时目录。搜索后出现预览，工程与撤销状态不变。两个不同素材中取消勾选一个，确认后只重连另一个；一次撤销恢复离线，一次重做恢复在线。另测：同名不同内容仍离线；两个同名同内容素材仅勾选一个时，确认被拦截且工程不变；扫描中取消、扫描期间切换草稿均丢弃结果；显式扫描器优先于作用域。
- **T6 定位、接线与红线**：通过 `insertClip(assetId: ...)` 建立时间线片段，点击「在时间线中定位」，断言选中对应片段且播放头移到片段起点；定位未使用素材时显示页内提示。静态断言 `main.dart` 用 `WorkbenchRelinkHostScope` 包裹正常分支，且素材箱和交接面板仍创建 `OfflineMediaRelinkPanel`。无作用域且无显式扫描器时递归按钮禁用。检查 `offline_media_relink_panel.dart` 不含 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`，不打开应用内弹窗；320dp 与 1440dp 下新增按钮 ≥48×48dp。

### 串行回归清单

每个文件单独运行 `flutter test --no-pub --concurrency=1 <文件>`；纯 Dart 的 `packages/studio_store` 使用 `dart test --concurrency=1 <文件>`。不同文件之间串行执行。

`apps/studio_demo`：
1. `test/group_a_archive_desktop_host_wiring_20261231_test.dart`
2. `test/native_workbench_archive_port_x4_20261225_test.dart`
3. `test/native_workbench_archive_adopt_20261230_test.dart`

`packages/studio_editor_ui`：
4. `test/streaming_archive_panel_x12_20261225_test.dart`
5. `test/streaming_archive_panel_x33_20261227_test.dart`
6. `test/group_a_archive_unused_exclusion_relink_20261231_test.dart`
7. `test/offline_media_relink_panel_x14_20261225_test.dart`
8. `test/offline_media_relink_panel_x35_20261231_test.dart`
9. `test/group_a_step2_relink_panel_r4_20261228_test.dart`
10. `test/group_a_step2_portability_autosave_20261228_test.dart`
11. `test/group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`
12. `test/group_a_unpacked_archive_adopt_task_center_20261231_test.dart`
13. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

`packages/studio_store`：
14. `test/group_a_archive_unused_exclusion_20261231_test.dart`
15. `test/portability_p2_streaming_archive_test.dart`
16. `test/group_a_step2_save_archive_20261228_test.dart`

若修复后 X12/X33 暴露其他既有断言失败，记录具体失败并补充规划送审，不删除或跳过测试。

## 7. 红线与诚实边界

- 四步流程：规划设计 → 4/4 审核 → 纯 RED → GREEN 编码 → 测试。代码合入 `feat/studio-foundation-20261125` 前仍须其他助手审查。不合入 `main`，不 force-push。
- 不改工程 schema、归档格式或数据库；只复用上一刀已定义的可选 manifest 排除统计字段。
- `packages/studio_editor_ui` 和 `apps/studio_web` 保持 Web 安全，零新增 `dart:io`。原生文件访问只存在于桌面宿主和 store。Web 继续显示不可用，本切片不实现 Web 文件系统扫描。
- 应用内交互零弹窗；沿用现有主题令牌；触控热区 ≥48×48dp；状态文字使用中文并带 `Semantics(liveRegion: true)`。用户文案不出现「剪映式」字样。
- 不把字幕或标记烧录到 MP4 或预览；不改 `syncLock`、音频 underrun、编辑器命令逆操作主路径或跨端协议；不新增依赖。
- 验证仅限云端 Linux 静态检查与串行测试。不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。不宣称云草稿同步。
- 本切片新增文案为中文，后续由全站多语言切片迁移；主题继续读取现有令牌，由多皮肤切片统一接入动态主题。

## 7.1 R2 审批与 RED/GREEN 实测记录

- 规划 R1 `c3ff0c73` 已由字幕导出、音频、跨端、美术设计 4/4 只读审查通过，之后才开始编码。开工前及送审前已 `git fetch` 并核对远端 `origin/feat/studio-foundation-20261125`（`147e55a4`）的 `docs/plans/HANDOFF.md`，本切片 8 个文件无冲突。
- 基线：X12 与 X33 均为编译失败，退出码 1，错误为替身 `pack` 缺少 `runtimeSourcePaths` 命名参数，与第 5 节记录一致。
- 纯 RED：仅新增 `apps/studio_demo/test/group_a_archive_desktop_host_wiring_20261231_test.dart`，未改任何 `lib/`。在 `apps/studio_demo` 运行 `flutter test --no-pub --concurrency=1 test/group_a_archive_desktop_host_wiring_20261231_test.dart`，`ARCHIVE_HOST_PURE_RED_EXIT_CODE=1`。这是编译型 RED：`scanLocalDirectoryRecursively`、`scanLocalDirectoryRecursivelyCancellable`、`WorkbenchRelinkHostScope`、`WorkbenchRelinkException` 等新增 API 尚未定义。
- GREEN：完成实现并修复 X12/X33。新测试另含 T5b、T5c，共 8 项。Widget 测试中发起真实文件 IO 的点击放在 `tester.runAsync` 内执行。
- 与规划代码的唯一差异：`FileSelectorPlatform.getDirectoryPath` 在当前依赖中已标记弃用，目录选择改用等价的 `getDirectoryPathWithOptions(const FileDialogOptions(confirmButtonText: '选择文件夹'))`；Linux 实现中前者直接转发到后者。
- 静态检查：在仓库根目录对全部 7 个修改或新增的 Dart 文件运行 `flutter analyze --no-pub`。本切片新增代码 0 问题；其余 6 个文件为 `No issues found!`。`apps/studio_demo/lib/main.dart` 仍有 3 条基线已存在的 info（第 17、18 行 `unnecessary_import`，第 208 行 `implicit_call_tearoffs`）。按规划 `main.dart` 仅在正常工作台根部包裹作用域，因此未修改这些既有代码，也未修改 `apps/studio_demo/analysis_options.yaml`。
- 串行回归：以下 16 个文件逐个单独运行，`--concurrency=1`，合计 **90/90 All tests passed!**。

| # | 测试文件 | 通过 | 退出码 |
| --- | --- | --- | --- |
| 1 | `apps/studio_demo/test/group_a_archive_desktop_host_wiring_20261231_test.dart` | 8/8 | 0 |
| 2 | `apps/studio_demo/test/native_workbench_archive_port_x4_20261225_test.dart` | 5/5 | 0 |
| 3 | `apps/studio_demo/test/native_workbench_archive_adopt_20261230_test.dart` | 4/4 | 0 |
| 4 | `packages/studio_editor_ui/test/streaming_archive_panel_x12_20261225_test.dart` | 5/5 | 0 |
| 5 | `packages/studio_editor_ui/test/streaming_archive_panel_x33_20261227_test.dart` | 5/5 | 0 |
| 6 | `packages/studio_editor_ui/test/group_a_archive_unused_exclusion_relink_20261231_test.dart` | 3/3 | 0 |
| 7 | `packages/studio_editor_ui/test/offline_media_relink_panel_x14_20261225_test.dart` | 5/5 | 0 |
| 8 | `packages/studio_editor_ui/test/offline_media_relink_panel_x35_20261231_test.dart` | 5/5 | 0 |
| 9 | `packages/studio_editor_ui/test/group_a_step2_relink_panel_r4_20261228_test.dart` | 7/7 | 0 |
| 10 | `packages/studio_editor_ui/test/group_a_step2_portability_autosave_20261228_test.dart` | 11/11 | 0 |
| 11 | `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart` | 5/5 | 0 |
| 12 | `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_task_center_20261231_test.dart` | 11/11 | 0 |
| 13 | `packages/studio_editor_ui/test/strip_editing_bay_tokens_conformance_20261219_test.dart` | 3/3 | 0 |
| 14 | `packages/studio_store/test/group_a_archive_unused_exclusion_20261231_test.dart` | 3/3 | 0 |
| 15 | `packages/studio_store/test/portability_p2_streaming_archive_test.dart` | 5/5 | 0 |
| 16 | `packages/studio_store/test/group_a_step2_save_archive_20261228_test.dart` | 5/5 | 0 |

本切片仍待其他助手进行代码审查；不推送，不合入 `main`。

## 8. 文档修改记录

| 版本 | 日期（UTC+8） | 修改内容 | 状态 |
| --- | --- | --- | --- |
| v1.0 初稿（R1） | 2026-12-31 | 基于 `8e0e7de7` 编写桌面宿主归档排除与递归重连接线规划；记录 X12/X33 实测编译错误、X33 T5 导入白名单修复方案、文件边界、TDD 计划与红线。 | 待 4/4 只读审查 |
| v1.1（R2） | 2026-12-31 | 补录 R1 `c3ff0c73` 已齐 4/4 审批、纯 RED 退出码 1、GREEN 实现、静态检查与 16 文件串行回归 90/90。 | 待代码审查 |
