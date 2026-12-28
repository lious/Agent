# 组 B 规划：D8 命名布局在桌面与 Web 宿主中的持久化（R1）

- **日期**：2026-12-29（Asia/Shanghai，UTC+8）
- **负责助手**：啾啾起草（R1，待字幕导出、音频、跨端、美术设计 4/4 审核）
- **基线**：`origin/feat/studio-foundation-20261125` = `c8312fbc0bc76af034c034ba1e515dabee50b967`（仅更新 `docs/plans/HANDOFF.md`；产品代码与父提交 `04fef901117151a6ae7e42a0d0781b6e1be01980` 一致；`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`，不合入 `main`）
- **状态**：**待 4/4 审核**。纯文档候选草稿，未改动产品代码，未提交，未推送，未联系审核方。齐 4/4 同意之前不编码。
- **前置依据**：`docs/plans/HANDOFF.md`（组 B 实施顺序第 5 项、已知遗留缺口第 2 条）、`docs/plans/capability-d8-workspace-interaction-20261228-r3.md`（P-030）、`docs/studio/DEVELOPMENT-PROCESS.md`。
- **产品目标**：对齐剪映 / CapCut 的专业工作区管理体验，打通桌面宿主（`apps/studio_demo`）与 Web 宿主（`apps/studio_web`）的本机命名布局持久化，使重开应用、刷新页面或切换路由/工程后都能恢复用户的命名布局与分隔位置。

---

## 一、现状核对（对照远端 `c8312fbc` / 产品代码 `04fef901` 源码）

### 1.1 `studio_editor_ui` 已有契约与页内管理逻辑

- `packages/studio_editor_ui/lib/studio_workbench_models.dart:1607-1655` 已定义常量与同步存储端口（该库不含 `dart:io`，`1-21` 行明确可供 Linux 与 Web 共用）：
  - `kWorkspaceLayoutsSchemaVersion = 1`（`1607` 行）
  - `kNativeWorkspaceLayoutsFileName = 'workspace_layouts.json'`（`1608` 行）
  - `kWebWorkspaceLayoutsStorageKey = 'studio.workspaceLayouts.v1'`（`1609` 行）
  - `WorkspaceLayoutStorageMode`：`nativeConfigFile`、`webLocalStorage`、`memoryOnly`（`1614-1625` 行）
  - `WorkspaceLayoutStoragePort`：同步接口 `storageMode`、`String? readRawJson()`、`void writeRawJson(String jsonText)`（`1629-1633` 行）
- `packages/studio_editor_ui/lib/studio_workbench_models.dart:1658-2205` 已实现 `SavedWorkspaceLayout`、`WorkspaceLayoutStoreDocument`（含损坏 JSON / 不兼容 `schemaVersion` / 缺失 `lastActiveLayoutId` 回退到内置 `edit` 预设与状态提示，见 `1784-1852` 行）以及 `WorkspaceLayoutController`（构造时立即调用 `restoreFromStorage()`，见 `1857-1864` 行；`storageNotice` 按模式展示对应诚实文案，见 `1883-1889` 行）。
- `packages/studio_editor_ui/lib/desktop_workbench_shell.dart:123-174` 已接收可选参数 `workspaceLayoutStorage` 与 `workspaceLayouts`，在 `initState()` 中构造 `_ownedLayouts = WorkspaceLayoutController(storage: widget.workspaceLayoutStorage)`（`143-147` 行），在 `LayoutBuilder` 首次宽屏布局时把恢复的栏宽与折叠态同步到 `session`（`292-308` 行），并在切换草稿时通过 `_onDraftsChanged()` 调用 `_layouts.onProjectSwitched(current)` 保持本机布局不被工程覆写（`184-191` 行）。页内管理栏 `_WorkspaceLayoutInlineBar` 已在 `399-432` 行与 `1960-2155` 行落地。

### 1.2 入口壳断链：`StudioDesktopShellApp` 未透传布局存储端口

- `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:85-289` 的 `StudioDesktopShellApp` 构造函数和字段列表中**没有** `workspaceLayoutStorage` 或 `workspaceLayouts`（同文件 `150` 行、`267` 行已有 `renderQueueStorage` 参考模式）。
- `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:1191-1229` 在 `case StudioDesktopRoute.workbench:` 构造 `DesktopWorkbenchShell(...)` 时未传入 `workspaceLayoutStorage` 或 `workspaceLayouts`。
- 结果：凡通过 `StudioDesktopShellApp` 启动的宿主（桌面与 Web），`DesktopWorkbenchShell` 一律收到 `workspaceLayoutStorage == null`，退回 `WorkspaceLayoutStorageMode.memoryOnly` 并提示「未配置本机布局存储，重开后不保留」。且由于切离 `StudioDesktopRoute.workbench`（如进入设置或创作中心）会卸载 `DesktopWorkbenchShell`，连同一进程内切路由返回都会丢失未持久化的命名布局。

### 1.3 桌面宿主缺口（`apps/studio_demo`）

- `apps/studio_demo/lib/main.dart:249-390` 构造 `StudioDesktopShellApp(...)` 时已注入 `storage: FileCreationDraftsStorage(...)`（`384-386` 行，实现在 `apps/studio_demo/lib/creation_drafts_file_storage.dart:10-101`）与 `renderQueueStorage: _FileRenderQueueStoragePort(...)`（`324` 行，实现在 `488-555` 行），但没有任何 `WorkspaceLayoutStoragePort` 实现或接线。
- 重开桌面应用后，所有自定义命名布局与 `lastActiveLayoutId` 全部丢失。

### 1.4 Web 宿主缺口（`apps/studio_web`）

- `apps/studio_web/lib/main.dart:136-175` 构造 `StudioDesktopShellApp(...)` 时已注入 `storage: WebCreationDraftsStorage(...)`（`156-159` 行）与 `renderQueueStorage: WebLocalStorageRenderQueuePort(...)`（`160-163` 行，实现在 `apps/studio_web/lib/web_sidecars.dart:81-116`），但没有任何 `WorkspaceLayoutStoragePort` 实现或接线。
- 刷新浏览器或重开标签页后，所有自定义命名布局与 `lastActiveLayoutId` 全部丢失。
- **Web 导入约束（已核实）**：`packages/studio_editor_ui/lib/studio_editor_ui.dart:56` 导入了 `dart:io`，Web 端严禁导入该 barrel；必须直接导入不含 `dart:io` 的 `package:studio_editor_ui/studio_workbench_models.dart`（与 `apps/studio_web/lib/web_sidecars.dart:5` 直接导入 `professional_workbench_controller.dart` 一致）。

### 1.5 控制器 I/O 异常兜底缺口

- `packages/studio_editor_ui/lib/studio_workbench_models.dart:1979` 在 `restoreFromStorage()` 中直接调用 `port.readRawJson()`，`1957` 行在 `_persist()` 中直接调用 `port.writeRawJson(doc.encodeJson())`，两处均无 `try/catch`。
- 接入真实文件 I/O（只读目录、权限不足、磁盘满抛出 `FileSystemException`）或浏览器 `localStorage`（隐私模式/沙箱禁用抛出 `SecurityError`、配额满抛出 `QuotaExceededError`）后，若无捕获，启动或保存布局会直接抛未捕获异常。

---

## 二、方案设计

### 2.1 `WorkspaceLayoutController` 读写异常兜底（`studio_workbench_models.dart`）

- 保持 `WorkspaceLayoutStoragePort` 同步接口不变（`readRawJson` / `writeRawJson`），避免破坏既有 `InMemoryWorkspaceLayoutStoragePort` 与 D8 单测。
- **`restoreFromStorage()`（`studio_workbench_models.dart:1963-2007`）**：用 `try / catch (_)` 包裹 `port.readRawJson()`。捕获异常时清空 `_customLayouts`，回退到默认内置 `edit` 预设，设置 `_statusMessage = '读取本机布局配置失败，已回退默认 Edit 布局'`，调用 `notifyListeners()` 后返回，不崩溃。
- **`_persist()`（`studio_workbench_models.dart:1949-1958`）**：用 `try / catch (_)` 包裹 `port.writeRawJson(doc.encodeJson())`。捕获异常时保留当前会话内存态，将 `_statusMessage` 覆写为 `'写入本机布局配置失败，当前改动仅在本次会话内生效'`（因各写方法在调用 `_persist()` 之前写入成功提示，此处覆写可确保 UI 不谎报已保存）。

### 2.2 `StudioDesktopShellApp` 透传布局端口（`studio_desktop_shell_app.dart`）

- 在 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart` 仅按需导入 `package:studio_editor_ui/studio_workbench_models.dart` 的 `WorkspaceLayoutController` 与 `WorkspaceLayoutStoragePort`（无 `dart:io`，Web 安全）。
- 为 `StudioDesktopShellApp` 增加两个可选参数与字段：
  - `final WorkspaceLayoutStoragePort? workspaceLayoutStorage;`
  - `final WorkspaceLayoutController? workspaceLayouts;`
- 在 `case StudioDesktopRoute.workbench:`（`1192-1229` 行）构造 `DesktopWorkbenchShell` 时原样透传：
  - `workspaceLayoutStorage: widget.workspaceLayoutStorage,`
  - `workspaceLayouts: widget.workspaceLayouts,`
- 未传入时行为与现网完全一致（`memoryOnly` + 原有诚实文案），不破坏任何现有调用方和测试。
- **路由往返行为**：切离 `workbench` 再返回时，`DesktopWorkbenchShell` 重新挂载并调用 `restoreFromStorage()`，只要宿主注入了 `workspaceLayoutStorage`，已保存的自定义布局与 `lastActiveLayoutId` 会立即恢复。

### 2.3 桌面宿主文件存储与接线（`apps/studio_demo`）

- **新增文件**：`apps/studio_demo/lib/workspace_layouts_file_storage.dart`（仅桌面宿主导入 `dart:io`，`studio_editor_ui` 仍零 `dart:io`）。
- **配置路径解析纯函数**：
  ```dart
  String resolveWorkspaceLayoutsFilePath({
    required String fallbackRoot,
    Map<String, String>? environment,
    bool? isMacOS,
    bool? isWindows,
  })
  ```
  按优先级解析本机应用配置目录，末段固定拼接 `studio/$kNativeWorkspaceLayoutsFileName`（即 `studio/workspace_layouts.json`），解析前去除目录末尾多余的 `/` 或 `\`：
  1. `STUDIO_CONFIG_DIR`（非空且去空白后非空）→ `<dir>/studio/workspace_layouts.json`（便于测试与自定义启动隔离，不污染用户真实配置目录）。
  2. Windows（`isWindows ?? Platform.isWindows`）：`APPDATA` → `USERPROFILE/AppData/Roaming` → `fallbackRoot`。
  3. macOS（`isMacOS ?? Platform.isMacOS`）：`HOME/Library/Application Support` → `fallbackRoot`。
  4. Linux 及其他 POSIX：`XDG_CONFIG_HOME` → `HOME/.config` → `fallbackRoot`。
- **实现 `FileWorkspaceLayoutStoragePort implements WorkspaceLayoutStoragePort`**：
  - `storageMode` 返回 `WorkspaceLayoutStorageMode.nativeConfigFile`。
  - 构造与 `readRawJson()` 前清理目标父目录下残留的 `.studio-layouts-*.pending` 孤儿暂存文件（参照 `FileCreationDraftsStorage._cleanupOrphanedStaging`，`creation_drafts_file_storage.dart:21-35`，清理异常忽略不阻断读取）。
  - `readRawJson()`：目标文件不存在时返回 `null`；存在时同步调用 `readAsStringSync()` 返回原文，不做静默吞错或 `.bak` 覆盖，使损坏 JSON 与不兼容 schema 统一交由 `WorkspaceLayoutStoreDocument.decodeJson` 触发回退与状态提示，I/O 异常交由 `WorkspaceLayoutController.restoreFromStorage()` 兜底。
  - `writeRawJson(String jsonText)`：递归创建父目录 `parent.createSync(recursive: true)`，写入同目录唯一暂存文件 `.studio-layouts-<microseconds>-<nonce>.pending`（`writeAsStringSync(jsonText, flush: true)`），再同步 `renameSync(primary.path)` 原子替换；`finally` 中若暂存文件仍存在则删除。写入/重命名失败向上抛出，由 `WorkspaceLayoutController._persist()` 捕获并展示失败提示。
- **桌面入口接线**：在 `apps/studio_demo/lib/main.dart` 导入 `workspace_layouts_file_storage.dart`，在 `StudioDesktopShellApp(...)`（`249` 行）传入：
  ```dart
  workspaceLayoutStorage: FileWorkspaceLayoutStoragePort(
    resolveWorkspaceLayoutsFilePath(fallbackRoot: root),
  ),
  ```

### 2.4 Web 宿主 `localStorage` 存储与接线（`apps/studio_web`）

- **扩展 `apps/studio_web/lib/web_sidecars.dart`**：
  - 仅导入 `package:studio_editor_ui/studio_workbench_models.dart`（与同文件 `5` 行导入 `professional_workbench_controller.dart` 一致，不含 `dart:io` 与 `package:web`，支持纯 Dart VM 单测）。
  - 新增 `WebLocalStorageWorkspaceLayoutStoragePort implements WorkspaceLayoutStoragePort`：
    - 构造参数：`required this.getItem`（`WebStorageGet`）、`required this.setItem`（`WebStorageSet`）、`this.key = kWebWorkspaceLayoutsStorageKey`（默认 `'studio.workspaceLayouts.v1'`）。
    - `storageMode` 返回 `WorkspaceLayoutStorageMode.webLocalStorage`。
    - `readRawJson()` 调用 `getItem(key)`；`writeRawJson(String jsonText)` 调用 `setItem(key, jsonText)`。
- **Web 入口接线**：在 `apps/studio_web/lib/main.dart` 的 `StudioDesktopShellApp(...)`（`136` 行，紧邻 `renderQueueStorage` 处 `160-163` 行）传入：
  ```dart
  workspaceLayoutStorage: WebLocalStorageWorkspaceLayoutStoragePort(
    getItem: (key) => web.window.localStorage.getItem(key),
    setItem: (key, value) => web.window.localStorage.setItem(key, value),
  ),
  ```
  若浏览器因隐私策略或配额限制在访问 `localStorage` 时抛出异常，均在 `readRawJson()` / `writeRawJson()` 调用点触发，并由 `WorkspaceLayoutController` 兜底降级与提示，不阻断 `runApp`。

---

## 三、撤销 / 重做（Undo / Redo）与工程数据边界

- **明确结论：命名工作区布局不是时间线或工程文档数据，不接入 Undo / Redo。**
- 具体边界（已对照 `studio_workbench_models.dart:1607-2205` 与 `desktop_workbench_shell.dart:148-191` 核实）：
  1. 布局记录只保存在本机偏好存储（桌面 `workspace_layouts.json` / Web `localStorage['studio.workspaceLayouts.v1']`），不写入 `ProjectDocument`，也不写入草稿 JSON（`drafts.json` / `studio.creation-drafts.v1`）。
  2. 保存、覆盖、切换、删除、重置命名布局或拖动左右分隔条，**不产生** `EditOperation`，不调用 `ProjectCommandPort.edit / undo / redo`，不递增 `ProjectDocument.revision`，也不把当前工程/草稿标为脏状态。
  3. 时间线的 `Ctrl/Cmd+Z`（撤销）与重做不会撤销或恢复布局切换；用户如需回退布局，通过页内布局选择器切回目标布局或点击「恢复默认布局」完成。
  4. 切换工程/草稿时保持当前本机 `lastActiveLayoutId`（`desktop_workbench_shell.dart:184-191`），跨端打开同一工程不互相覆盖本机栏宽。

---

## 四、平台差异（按端分别列明）

| 平台 | 存储载体与键/路径 | 状态文案（`storageNotice`） | 本轮验证边界 |
| --- | --- | --- | --- |
| 原生桌面·云端 Linux | 本机应用配置目录 `studio/workspace_layouts.json`（`STUDIO_CONFIG_DIR` > `XDG_CONFIG_HOME` > `HOME/.config` > `root`），暂存文件原子替换 | `本机布局保存在应用配置目录 workspace_layouts.json（不随工程文件保存）` | 云端 Linux 实测真实文件系统读写、重开恢复、损坏回退与权限异常兜底 |
| 原生桌面·macOS / Windows | 同 `FileWorkspaceLayoutStoragePort`；路径分别为 `HOME/Library/Application Support/studio/workspace_layouts.json` 与 `APPDATA/studio/workspace_layouts.json` | 同上 | 仅用注入环境变量的纯函数单测核对路径拼接；**未在 macOS / Windows 真机实测** |
| Web（`apps/studio_web`） | 浏览器 `window.localStorage`，键 `studio.workspaceLayouts.v1` | `Web 布局保存在浏览器 localStorage（studio.workspaceLayouts.v1），可能被浏览器清理、不跨设备同步` | 用可注入 `getItem/setItem` Map 与异常桩测端到端接线和重开恢复；不把单测写成浏览器真机配额/清理验收 |
| iOS / Android（移动端） | 不在本轮宿主接入范围（`apps/studio_android_harness` 仅为同机回环测试壳，不挂载 `StudioDesktopShellApp`）；未来移动宿主接入时沿用同一 `WorkspaceLayoutStoragePort` | 未注入时显示 `未配置本机布局存储，重开后不保留` | 无真机证据，不宣称移动端已接入持久化 |

---

## 五、文件边界与修改顺序（4/4 审核通过后才改）

### 产品代码（6 个文件：1 新增 + 5 修改）

1. `packages/studio_editor_ui/lib/studio_workbench_models.dart`（为 `restoreFromStorage` 与 `_persist` 补 `try/catch` 异常兜底与诚实状态提示）
2. `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`（新增 `workspaceLayoutStorage`、`workspaceLayouts` 可选参数并透传到 `DesktopWorkbenchShell`）
3. `apps/studio_demo/lib/workspace_layouts_file_storage.dart`（新增：跨桌面路径解析纯函数与原子文件存储实现 `FileWorkspaceLayoutStoragePort`）
4. `apps/studio_demo/lib/main.dart`（向 `StudioDesktopShellApp` 注入 `FileWorkspaceLayoutStoragePort`）
5. `apps/studio_web/lib/web_sidecars.dart`（新增 `WebLocalStorageWorkspaceLayoutStoragePort`，仅导入 `studio_workbench_models.dart`）
6. `apps/studio_web/lib/main.dart`（向 `StudioDesktopShellApp` 注入 `WebLocalStorageWorkspaceLayoutStoragePort`）

### 定向测试（3 个文件：1 新增 + 2 修改）

7. `packages/studio_editor_ui/test/capability_d8_workspace_interaction_20261228_test.dart`（补充 `WorkspaceLayoutController` 读/写抛异常兜底、以及 `StudioDesktopShellApp` 透传 `workspaceLayoutStorage` 的重开/切路由恢复测试）
8. `apps/studio_demo/test/workspace_layouts_file_storage_test.dart`（新增：文件存储与路径解析单测、原子写与孤儿 `.pending` 清理、损坏 JSON 回退、只读目录异常兜底、以及通过 `StudioDesktopShellApp` 挂载并重建实例的端到端恢复测试）
9. `apps/studio_web/test/web_sidecars_test.dart`（补充 `WebLocalStorageWorkspaceLayoutStoragePort` 读写、默认键、异常兜底，以及 `StudioDesktopShellApp(pairingIsWeb: true)` 重建实例恢复命名布局的端到端测试）

### 明确不改的文件

- 不改 `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`（现有 `123-174`、`292-308`、`399-432` 行已完整支持接收与同步 `workspaceLayoutStorage`）。
- 不改 `apps/studio_demo/analysis_options.yaml`（本地分析排除项，不推送）。
- 不改 `packages/studio_interchange`（D7 切换工程清除渲染队列留待组 B 第 6 项专项规划）。
- 不改 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`。

---

## 六、定向测试矩阵（4/4 通过并编码后实跑）

- **T1（控制器 I/O 异常兜底）**：构造 `readRawJson()` 抛异常与 `writeRawJson()` 抛异常的测试桩，验证 `WorkspaceLayoutController` 不崩溃、读失败回退默认 `edit` 预设并显示读取失败提示、写失败保留内存态并把状态提示覆写为写入失败（不谎报已保存）。
- **T2（桌面路径解析与文件原子存储）**：在临时目录验证 `resolveWorkspaceLayoutsFilePath` 的 `STUDIO_CONFIG_DIR`、Linux（`XDG_CONFIG_HOME` / `HOME/.config`）、macOS（`HOME/Library/Application Support`）、Windows（`APPDATA` / `USERPROFILE/AppData/Roaming`）与 `fallbackRoot` 优先级；验证 `FileWorkspaceLayoutStoragePort` 首次读 `null`、写入生成 `workspace_layouts.json` 且无残留 `.pending`、启动/读取前清理历史孤儿 `.pending`、损坏 JSON 交回解码器触发回退默认 `edit` 预设。
- **T3（桌面宿主端到端重开恢复）**：用 `FileWorkspaceLayoutStoragePort` 指向临时目录挂载 `StudioDesktopShellApp`，进入工作台保存自定义布局（修改左右栏宽、折叠态与 `basePreset`），销毁并重建全新的 `StudioDesktopShellApp`（模拟应用重开）以及切到创作中心再返回工作台，断言自定义布局列表、`lastActiveLayoutId`、栏宽、折叠态与检查器页签均恢复，且 `storageNotice` 显示 `workspace_layouts.json`。
- **T4（Web `localStorage` 端口与端到端刷新恢复）**：验证 `WebLocalStorageWorkspaceLayoutStoragePort` 默认键为 `studio.workspaceLayouts.v1`、`storageMode == webLocalStorage`；挂载 `StudioDesktopShellApp(pairingIsWeb: true, workspaceLayoutStorage: ...)` 保存命名布局后重建全新实例（模拟页面刷新），断言布局恢复且 `storageNotice` 显示 `localStorage` 与 `studio.workspaceLayouts.v1`；注入抛出 `StateError` 的 `getItem`/`setItem` 验证启动与保存均不崩溃并给出诚实失败提示。
- **T5（Undo / 工程数据隔离验证）**：保存、切换、删除、重置命名布局前后，断言工程文档 `revision` 未变化、时间线 `canUndo` 未因布局操作变为 `true`，切换草稿后仍保持本机布局。
- **T6（Web 零 `dart:io` 静态检查）**：在 `packages/studio_editor_ui`、`apps/studio_demo`、`apps/studio_web` 上运行定向 `dart analyze` / `flutter test`，确认 Web 路径不引入 `dart:io`。

---

## 七、明确不做与共同约束

- 不做云端同步或跨设备布局同步，不引入后端接口。
- 不把布局数据写入工程文件或草稿 JSON，不接入时间线 Undo / Redo。
- 不新增弹窗；所有布局操作继续留在现有页内 `_WorkspaceLayoutInlineBar`。
- 不接线 `timeline.audio.appendAsset`（以及 `timeline.clip.paste`、`timeline.nest.commitWriteback`）。
- 不启动已暂停的组 A 第 5 项全量测试和组 B 第 4 项六端全量可视化交互测试。
- 不合入 `main`；审核通过并实现验证后仅推到 `feat/studio-foundation-20261125`。

---

## 八、诚实边界

- 本文件仅基于远端 `origin/feat/studio-foundation-20261125`（`c8312fbc0bc76af034c034ba1e515dabee50b967`，产品代码同 `04fef901117151a6ae7e42a0d0781b6e1be01980`）的静态源码核对起草，属于待审规划，不是已实现能力。
- macOS 与 Windows 的配置目录路径分支只能通过纯函数单测验证，无 macOS / Windows 真机运行证据。
- Web `localStorage` 持久化单测使用可注入回调验证逻辑与接线，不宣称已完成真实浏览器的存储清理、隐私模式或跨标签页竞争验收。
- iOS / Android 移动端无真机证据，也不在本轮宿主接入范围内。
