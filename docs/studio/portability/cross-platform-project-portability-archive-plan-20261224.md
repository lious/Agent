# 跨端工程互通：相对资源路径、沙盒、保存 / 自动保存与真实归档性能与正确性 工程规划（R1）

- 日期：2026-12-24（Asia/Shanghai）
- 作者：啾啾
- 基线：`feat/studio-foundation-20261125` @ `7c7a5eca`
- 规划分支：`jiujiu/project-portability-archive-plan-20261224`（隔离克隆 `/workspace/studio-portability-plan-20261224`，`push=DISABLED`）
- 性质：**纯文档规划**，只新增本文件；不含任何生产代码、测试、`native/`、`schemas/`、`LICENSE.core`、`docs/implementation/` 改动。
- 流程：按 `docs/studio/DEVELOPMENT-PROCESS.md` 四步（规划设计 → 审核优化 → 编码 → 测试）。本 R1 需字幕导出 / 音频 / 跨端 / 美术设计四方审核同意后，才进入各切片编码。
- 对应需求：用户 `[t619u]` 第 3 项「跨端工程互通检查，工程时间线保存的资源路径应该是相对路径，解决沙盒问题，另外需要注意保存、自动保存、归档（资源拷贝、时间线路径同步）的性能与实现正确性」。

---

## 1. 背景与目标

1. **跨端工程互通与沙盒迁移断链**：iOS（应用容器 UUID 在重装 / 升级后变化）、Android（`/data/user/0/<pkg>` 与多用户）、macOS（沙盒容器 / 用户主目录变化）、Windows（盘符与用户目录变化）、Linux（`HOME` / `XDG_DATA_HOME` 变化）在迁移、备份恢复、跨设备拷贝后，绝对路径都会失效。凡是把宿主绝对路径写进工程 / 草稿的地方，重开后媒体就会断链。
2. **保存 / 自动保存**：要求原子写入、崩溃后只出现「旧完整版本」或「新完整版本」、不在主 UI 线程做同步大 JSON 序列化或大文件 IO，并且去抖与写入顺序可验证。
3. **归档（Archive）**：要求真实资源拷贝、时间线路径同步改写为包内相对路径、`checksums.json` 校验、中断不留半成品，并能解包到全新随机目录（模拟跨设备 / 沙盒重定位）后预览与导出全链路可用。
4. **性能可量化**：保存、自动保存、归档拷贝吞吐、内存峰值、路径同步耗时要有云端 Linux CPU 口径的基准数据。

非目标：不承诺 iOS / Android / macOS / Windows 真机沙盒验收；不改 SQLite `user_version=9`；不改 `schemas/project.schema.json`；Web 保持低优先级（只要求纯 Dart 路径逻辑在 Web 可编译，不标通过）。

---

## 2. 主线 `7c7a5eca` 实码现状核对

### 2.1 Schema / Store 底座：文档层已是 hash + 包内相对路径（基本具备）

| 位置 | 现状 |
| --- | --- |
| `schemas/project.schema.json:712–721` | `Asset.originalBlobHash` 为 `sha256:` 哈希或 null，资源按内容寻址。 |
| `schemas/project.schema.json:722–730` | `Asset.externalLocator` 只允许 `Id` 模式 `^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$` 或 null，**不是文件路径**（`program_compositor_contract.dart:56–57` 注释同样说明）。 |
| `schemas/project.schema.json:785–787` | `Blob.packagePath` 必须匹配 `^(assets\|originals\|fonts\|proxies\|renders\|thumbnails\|snapshots\|extensions)/[A-Za-z0-9_./-]+$`，即 POSIX 包内相对路径。 |
| `packages/studio_store/lib/blob_store.dart:33` | 导入时写入 `packagePath: 'originals/${hash.substring(7)}'`。 |
| `packages/studio_store/lib/blob_store.dart:353–369` | 导入按 `openRead()` 分块流式写 staging，不整文件读入内存。 |
| `packages/studio_store/lib/project_archive.dart:64–76` | `save` 经 `AtomicFilePublisher` 同目录 staging → 发布；失败 / 结束时删除 staging。 |
| `packages/studio_store/lib/project_archive.dart:81–97` | `prepare` 从 blob 文件 `openRead()` 分块读，但累积进 `BytesBuilder` 后整体 `takeBytes()`，**整份资源仍驻留内存**。 |
| `packages/studio_store/lib/project_archive.dart:157–178` | 打包 `snapshots/<hash>.json` 与各 blob 的 `packagePath`；逐 blob 校验 `bytes` 与 `sha256`。 |
| `packages/studio_store/lib/project_archive.dart:206–228` | 生成 `manifest.json`、`checksums.json`（逐文件 path / hash / bytes），`ZipEncoder().encode(zip)` **整包在内存编码**。 |
| `packages/studio_store/lib/project_archive.dart:240–251` | `open` 用 `readAsBytesSync()` **整包读入内存**；`:254–305` 校验条目名安全、重复、加密、符号链接、解压上限；`:316–344` 校验 `checksums.json` 完整覆盖。 |
| `packages/studio_store/lib/project_archive.dart:60–61` | 默认上限 `maxArchiveBytes = 128 MiB`、`maxExpandedBytes = 256 MiB`，长工程母版容易触发 `ARCHIVE_LIMIT`。 |
| `packages/studio_store/lib/project_archive.dart:508–515` | `_packsBlob`：`originals` 全打；`proxies` 只打 `proxy`/`ptsMap`；`linked` 只打 `font`。 |
| `packages/studio_store/lib/atomic_file_io.dart:12–31` | POSIX 同目录 staging（`.studio-<uuid>.pending`）+ flush + rename + 目录 fsync；**非 Linux 直接抛 `ATOMIC_STORAGE_PLATFORM_UNVALIDATED`**。 |
| `packages/studio_sdk/lib/studio_sdk.dart:5211–5265` | `restoreArchive`：校验后 `forkLocalProject`，把 `verified.originals`（内存 `Uint8List`）写入本机 blob 库，再创建工程。文档按 hash 引用，所以恢复后与解包目录无关；但工作台媒体栏的 URI 不在此链路内。 |

结论：`ProjectDocument` 本身不存宿主路径，沙盒迁移问题主要出在**工作台草稿层**。

### 2.2 工作台草稿层：把绝对 URI 原样写进工程快照（核心缺口）

| 位置 | 现状 |
| --- | --- |
| `packages/studio_media_cache/lib/studio_media_cache_io.dart:222` | 探测结果 `MediaCacheSource.uri: uri`，即用户输入 / 选择的原始路径。 |
| `packages/studio_media_cache/lib/studio_media_cache_io.dart:288–292` | 代理文件 `uri: destination`，为缓存目录下的绝对路径。 |
| `packages/studio_media_cache/lib/proxy_relink.dart:83`、`:26` | `MediaBinEntry.toJson` 写 `'uri': source.uri`，`ProxyArtifact.toJson` 写 `'uri': uri`，都是原样绝对路径。 |
| `packages/studio_editor_ui/lib/workbench_session.dart:1491–1493` | `toProjectJson()` 把 `media: [for (final e in _media) e.toJson()]` 原样序列化，绝对 URI 进入草稿。 |
| `packages/studio_editor_ui/lib/workbench_session.dart:1658–1660` | `restoreProjectJson` 用 `MediaBinEntry.fromJson` 原样恢复 URI，没有相对路径解析。 |
| `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:276–277`、`creation_drafts.dart:151–152`、`creation_drafts_storage.dart:42` | 草稿保存把整个 `session.toProjectJson()` 放进 `draft.project` 写入 `drafts.json`，绝对 URI 随草稿落盘。 |
| `apps/studio_demo/lib/main.dart:280` | `mediaExists: (uri) => File(uri).exists()` 直接按 URI 当文件路径判断。 |
| `packages/studio_editor_ui/lib/media_bin_panel.dart:88–102`、`:39–44` | 离线检测只在手动点刷新时执行；缺失文件只显示「离线媒体 N · Relink」，恢复草稿时不会主动检测。 |
| `apps/studio_demo/lib/main.dart:281–283` | 代理缓存目录 `$root/media-cache/proxies`，代理 URI 绑定该绝对目录。 |
| `packages/studio_document/lib/product_shell_program_audio.dart:148–165` | `patchProductShellAssetExternalLocators` 把媒体栏 URI（`file://` 转文件路径）写进**求值副本**的 `externalLocator`；调用点 `professional_workbench_controller.dart:1992`、`:2115`、`program_compositor_monitor.dart:532`。这是运行时副本，不落盘，但说明音频 / 画面求值依赖绝对 URI，P1 需保证解析后的 URI 与旧行为一致。 |

结论：草稿搬到另一台机器或沙盒容器路径变化后，媒体栏条目的 `uri` / `proxies[].uri` 会指向旧路径，形成断链。

### 2.3 保存 / 自动保存现状

| 位置 | 现状 |
| --- | --- |
| `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:406–407`、`:492–495` | `drafts` 与 `session` 任一 `notifyListeners` 都触发 `_onChange → _save()`，**没有去抖**；播放头移动、选择变化等非文档变更也会触发保存。 |
| `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:272–290` | `_save()` 在 UI isolate 同步执行 `session.toProjectJson()` 与 `CreationDraftsCodec.encode(drafts.drafts)`（全部草稿整体序列化），再串行 `storage.write`。 |
| `apps/studio_demo/lib/creation_drafts_file_storage.dart:17–21` | 写固定名 `$path.pending` → `writeAsString(flush: true)` → `rename`；**没有目录 fsync**，固定 pending 名在并发 / 残留时可能互相覆盖；没有清理残留 `.pending`。 |
| `packages/studio_editor_ui/lib/creation_drafts_storage.dart:47–75` | 解码失败返回空草稿并给出「草稿数据损坏或版本不受支持；未覆盖原存储。」，不会覆盖坏文件；但没有从 `.pending` 或备份恢复。 |
| `packages/studio_sdk/lib/autosave_scheduler.dart:11–16`、`:27–57` | SDK 自动保存：空闲 2 s、最长 30 s、50 次提交触发检查点；只写本地元数据检查点，不改外部包。 |
| `packages/studio_sdk/lib/studio_sdk.dart:4540–4558` | `saveManaged` / `requestArchiveSave` / `saveArchive` 走 SQLite 与 `SaveCoordinator`；已有 `save_test.dart`（合并、取消、回执失败对账、损坏副本不覆盖）与 `save_crash_test.dart`（真实 SIGKILL 各阶段 10 次）。 |

结论：SDK / Store 保存链路已有崩溃测试；**工作台草稿保存**缺去抖、缺目录 fsync、每次变更整量序列化，且没有性能数据。

### 2.4 工作台归档按钮是硬编码 demo

| 位置 | 现状 |
| --- | --- |
| `packages/studio_editor_ui/lib/phase6_workbench_panels.dart:485–512` | `phase10ProjectArchiveWidgets`：「Phase 10 · 一键归档打包与跨机迁移校验」，按钮「生成归档打包与校验计划」。挂载于 `export_rail_taskbar.dart:160`、`:581`、`professional_workbench_panels.dart:877`。 |
| `packages/studio_editor_ui/lib/professional_workbench_controller.dart:3270–3307` | `runProjectArchivePlan()` 使用写死的 3 个源：`C:\Projects\demo\master.mp4`、`/cache/proxies/master_1_4.mp4`、`/Users/demo/captions/main.srt`，字节是 `List<int>.generate(...)` 假数据。 |
| `packages/studio_editor_ui/lib/professional_workbench_controller.dart:3308–3344` | 只调用 `studio_interchange` 的 `ProjectArchivePlanner` / `ProjectArchiveVerifier` 生成**计划**，把 `projectArchive` 摘要写进 professional 数据并提交一步历史；**不拷贝任何真实文件、不生成 zip、不调用 `ProjectArchive`**。 |

### 2.5 性能基准缺失

- 现有 `save_test.dart` / `save_crash_test.dart` / `commercial_distinct_archive_*` / `studio_interchange/test/project_archive_test.dart` 只验证正确性（后者覆盖 Unix / Windows 绝对路径重映射与冲突处理，但是计划层）。
- 没有针对草稿保存 / 自动保存耗时、归档拷贝吞吐、内存峰值、路径同步耗时的基准。

### 2.6 缺口小结

1. 工作台草稿 `media[].uri`、`media[].proxies[].uri` 存绝对路径，沙盒 / 跨机迁移断链。
2. 旧草稿绝对路径没有迁移策略；缺失文件只在手动刷新时提示。
3. 草稿保存无去抖、每次变更全量序列化、无目录 fsync、固定 `.pending` 名。
4. 工作台归档是硬编码 demo 计划，没有真实 `ProjectArchive` 接入。
5. `ProjectArchive` 打包 / 解包全量驻留内存，上限 128 / 256 MiB。
6. 保存 / 自动保存 / 归档没有性能基准。

---

## 3. 架构与规则设计

### 3.1 相对路径与沙盒解耦规范

1. **锚点**：每个草稿 / 工程有一个 `projectRoot`（由宿主在打开时提供，例如 `<drafts 目录>/projects/<draftId>/`），只存在于运行时，不写进草稿 JSON。
2. **目录约定（POSIX）**：`assets/`（图片、LUT、遮罩等）、`originals/`（导入原始媒体）、`fonts/`、`proxies/`、`thumbnails/`、`captions/`（字幕 sidecar 若落地为文件）、`renders/`。与 schema `packagePath` 前缀保持一致；`captions/` 只用于工作台草稿层 sidecar 文件，不进入 schema `Blob.packagePath`。
3. **序列化规则**：`media[].uri`、`media[].proxies[].uri` 以及其他工作台引用的字体 / LUT / 遮罩 / 缩略图文件路径，落盘时一律写**相对 `projectRoot` 的 POSIX 路径**；禁止盘符（`C:\`）、UNC（`\\server\`）、以 `/` 开头、`file://` 绝对 URI、`..` 段、空段、反斜杠、NUL。
4. **导入落位**：导入媒体时把源文件拷贝（流式）到 `projectRoot/originals/<sourceHash><ext>`，草稿只记相对路径；已在 `projectRoot` 内的文件直接记相对路径。外部引用是否允许「只链接不拷贝」见 §6 跨端问题。
5. **运行时解析**：新增纯 Dart `ProjectAssetResolver`（建议放 `packages/studio_editor_ui/lib/project_asset_resolver.dart` 或独立纯 Dart 包，不引入 `dart:io`）：
   - `normalizeRelative(String)`：规范化并拒绝上述非法形式，失败返回明确错误码（如 `ASSET_PATH_ABSOLUTE` / `ASSET_PATH_TRAVERSAL` / `ASSET_PATH_INVALID`）；
   - `toRelative(String stored, String projectRoot)`：保存前转换；
   - `resolve(String relative, String projectRoot)`：打开时拼出当前沙盒绝对路径；
   - `classifyLegacy(String stored)`：识别旧草稿中的绝对路径 / `file://`。
6. **旧草稿兼容迁移**：打开旧草稿时，若 URI 为绝对路径：
   - 若文件位于旧 `projectRoot` 之下，截取相对部分；
   - 否则在当前 `projectRoot/originals/` 下按 `media[].hash` 查找同哈希文件；
   - 仍找不到时条目标记 `offline`，并在媒体栏显示显式缺件提示（沿用 `offline-media-banner` + Relink），**不静默吞错、不删除条目**；
   - 迁移只在下一次保存时写回相对路径，打开本身不改原文件；迁移前保留一份旧草稿备份。
7. **代理与缓存**：代理属于可再生成缓存，相对路径记为 `proxies/<sourceHash>-<mode>.mkv`；迁移后缺失时按既有 `PROXY_NOT_READY` 语义处理，可重新生成，不视为工程损坏。
8. **求值链路不变**：`mediaSources` / `originalMediaBinUriByAssetId`（`workbench_session.dart:356–374`）对外仍返回当前沙盒下可打开的绝对 URI，保证画面 / 节目声音求值与导出行为不变。

### 3.2 保存与自动保存正确性 + 性能

1. **去抖**：工作台草稿保存改为「空闲 1 s / 最长 10 s」去抖（数值待审阅），并只在**文档内容**变化时触发；播放头、选择、面板展开等视图状态变化不触发写入（若需要持久化视图状态，合并到下一次文档保存）。
2. **原子写入**：草稿文件复用 Store 语义——唯一 staging 名 `<name>.<uuid>.pending` + flush + 同目录 rename + 目录 fsync；启动时清理上次残留的 `.pending`（只删本应用前缀的文件）。非 Linux 平台原子能力的边界如实标注，不冒充已验证。
3. **崩溃恢复语义**：任何时刻磁盘上只出现旧完整 `drafts.json` 或新完整 `drafts.json`；若主文件损坏且存在完整备份，提示用户并从备份恢复，不静默覆盖。
4. **主线程规避**：序列化前先在 UI isolate 取不可变快照（避免序列化期间被修改），大草稿的 `jsonEncode` 放到后台 isolate（`Isolate.run`，Web 退化为同 isolate 异步分片）；文件 IO 全部异步；写入串行化，后到的保存合并为最新快照一次写出。
5. **与 U1 未提交面板会话的边界**：U1/U2（事务化 Undo/Redo 规划 `b6bb903b`）引入面板会话后，保存 / 自动保存只落**已提交**文档；进行中的 `previewEditSession` 预览态不写入草稿。若保存时存在未提交会话，按「保存已提交状态」处理，会话仍保持打开。
6. **SDK 自动保存**：`AutosaveScheduler` 语义不变；P2 只补工作台草稿层与其的边界说明和测试，不改 SQLite。

### 3.3 真实归档（Archive）流水线

1. **替换 demo**：工作台「一键归档」改为调用真实归档服务（宿主注入，UI 不直接依赖 `dart:io`），数据源为当前草稿媒体栏 + 绑定工程文档，不再使用 `C:\Projects\demo\master.mp4` 等假数据。
2. **依赖闭包收集**：视频 / 音频 / 图片 / 遮罩（`role == 'mask'`）/ 字体（`fontRef`、`fontRefs`）/ LUT（内联 `cubeText` 随文档；文件型 LUT 若存在则按 blob）/ 字幕（文档内 cues 与 sidecar）/ 代理（按模式）/ 缩略图，按 hash 去重。
3. **流式 / 分块拷贝**：归档打包改为边读边写 zip 条目（分块计算 sha256），避免整文件与整包驻留内存；解包同理流式写出。保持既有校验与安全规则（条目名、重复、加密、符号链接、上限）。上限策略见 §6。
4. **时间线路径同步**：归档包内文档只含 hash 与 `packagePath`；工作台草稿快照若一并归档，需把 `media[].uri` / `proxies[].uri` 改写为包内相对路径，改写结果在发布前校验，失败则整体失败。
5. **校验和**：保留 `checksums.json` 全覆盖校验；解包后逐文件复核。
6. **中断清理**：取消 / 失败 / 崩溃后删除 staging 与临时解包目录，目标位置不出现半成品。
7. **跨目录解包重开**：解包到全新随机目录（模拟跨设备 / 沙盒重定位），再打开并跑预览与导出，确认媒体全部在线、画面与音频结果与归档前一致。
8. **缺件显式提示**：源文件缺失时归档失败或按 `missingExternalRefs` 如实列出，并在工作台页内提示缺件清单，不生成看似完整的包。

---

## 4. 分片规划（P1–P4，各自独立 TDD 验收）

### 4.1 P1：路径规范与 `ProjectAssetResolver` + 相对路径校验守卫

- 纯 Dart 路径规范化、反穿越 / 盘符 / 绝对路径拒绝、旧路径分类。
- `workbench_session.dart` 的 `toProjectJson` / `restoreProjectJson` 相对路径化；宿主注入 `projectRoot` 与解析器。
- 旧草稿绝对路径迁移（§3.1 第 6 条）与缺件显式提示；恢复草稿时主动做一次离线检测。
- 导入媒体落位到 `projectRoot/originals/`。
- 守卫测试：扫描 `toProjectJson` 输出，出现绝对路径 / 盘符 / `..` 即失败。
- 验收：模拟沙盒目录整体搬迁（`mv projectDir newRandomDir`，并改草稿目录）后重开，媒体与代理全部在线，预览与导出可用。

### 4.2 P2：保存与自动保存正确性加固

- 去抖、只对文档变更触发、写入串行合并。
- 唯一 `.pending` + flush + rename + 目录 fsync；残留清理。
- 崩溃恢复：子进程在写入各阶段被 SIGKILL 后重开，只见旧或新完整版本（沿用 `save_crash_test.dart` 的做法）。
- 主线程规避：大草稿序列化移出 UI isolate 的可测证据（记录 UI isolate 同步耗时）。
- 与未提交编辑会话隔离：存在预览会话时保存不落脏状态。

### 4.3 P3：工作台接入真实 `ProjectArchive`

- 替换 `runProjectArchivePlan` 硬编码 demo，接入真实归档（宿主注入服务）。
- 依赖闭包收集、按 hash 去重、流式拷贝、路径同步改写、`checksums.json` 校验、中断清理。
- 端到端：归档 → 拷到新随机目录 → 解包 → 重开 → 预览与导出全链路可用；篡改 / 缺件 / 取消用例。
- 工作台 UI：页内进度、取消、结果与缺件清单，零弹窗。

### 4.4 P4：保存 / 自动保存 / 归档性能基准

- 云端 Linux CPU 基准，例如：200 片段工程的草稿保存 / 自动保存耗时（P50 / P95）、UI isolate 同步阻塞时长；多素材归档（如合计 ≥ 1 GiB 或当前上限内最大规模）拷贝吞吐（MiB/s）与 RSS 峰值；路径同步改写耗时；解包重开耗时。
- 输出基准报告写入 `docs/studio/portability/`，明确标注「**云端 Linux CPU 口径，不冒充 iOS / Android / macOS / Windows 真机沙盒验收**」。

---

## 5. 测试矩阵、红线与风险

### 5.1 测试矩阵

| 切片 | 用例 | 断言 |
| --- | --- | --- |
| P1 | 规范化：`../x`、`/abs`、`C:\a`、`\\srv\a`、`file:///a`、`a\b`、空段 | 分别返回明确错误码 |
| P1 | 保存后草稿 `media[].uri`、`proxies[].uri` | 全部为相对 POSIX 路径 |
| P1 | 旧草稿绝对路径：文件在旧根下 / 可按 hash 找到 / 找不到 | 迁移成功 / 迁移成功 / 标记 offline 并显式提示 |
| P1 | `mv projectDir newRandomDir` 后重开 | 媒体全部在线，预览与导出可用 |
| P1 | 求值链路 `originalMediaBinUriByAssetId` | 返回当前根下可打开路径，与旧行为一致 |
| P2 | 连续变更 | 去抖合并写入，写入次数受限 |
| P2 | 写入中 SIGKILL 各阶段 | 重开只见旧或新完整 `drafts.json` |
| P2 | 残留 `.pending` | 启动清理，不影响主文件 |
| P2 | 未提交面板会话中保存 | 草稿不含预览态 |
| P3 | 真实归档多素材含重复内容 | 按 hash 去重，包内条目正确 |
| P3 | 篡改包内文件 | `ARCHIVE_CHECKSUM_MISMATCH` |
| P3 | 归档中取消 / 失败 | 无半成品，staging 清理 |
| P3 | 源文件缺失 | 显式缺件清单，不生成伪完整包 |
| P3 | 解包到新随机目录重开 | 预览与导出与归档前一致 |
| P4 | 基准 | 输出耗时 / 吞吐 / 内存峰值，标注口径 |

### 5.2 红线与边界

- 零改 `schemas/project.schema.json`；零升 SQLite `user_version=9`、不新增表。
- 零触碰 `native/`、`LICENSE.core`、`docs/implementation/`、冻结测试。
- `studio_document` 与 `studio_peer_ui` 保持纯 Dart Web-safe；`ProjectAssetResolver` 不引入 `dart:io`。
- `studio_editor_ui` 零弹窗、使用 `EditingBayTokens`、触控目标 `>= 48×48dp`；归档 / 缺件 / 迁移提示均为页内展示。
- 不打开字幕烧录；不改音频 I-023 / V-024 / I-060、`SetAudioTrackState`、`syncLock`；不改跨端协议。
- Web 低优先级：只保证可编译，不删也不标通过。
- 不推送、不合 `main`；每个切片合入 `feat/studio-foundation-20261125` 前须四方复测同意。
- 云端结果不标为真机通过。

### 5.3 风险

| 风险 | 缓解 |
| --- | --- |
| 旧草稿绝对路径迁移误判 | 以内容哈希为准，失败显式 offline + Relink，迁移前备份 |
| 导入时拷贝大文件影响导入体验 | 流式拷贝，放后台任务，页内进度 |
| 外部引用（不拷贝）与相对路径冲突 | 交四方审阅决定是否允许，默认导入即拷贝 |
| 归档上限 128 / 256 MiB 限制长工程 | 流式化后评估上限；是否调整交审阅 |
| 去抖导致退出前未落盘 | 生命周期 / 关闭 / 切换草稿时强制 flush |
| 与 U1/U2 面板会话交叉 | P2 以「只保存已提交状态」为契约，U2 合入后补联调用例 |

---

## 6. 待四方审阅的问题

**字幕导出**
1. 字幕 sidecar（SRT / VTT / ASS 导入源文件）是否需要随工程保留？若保留，是否同意放在 `projectRoot/captions/` 并以相对路径记录？
2. 字幕字体（`fontRef`）在归档闭包中必须包含，解包后字体缺失时是否按既有字体回退并显式警告？
3. 归档与保存过程保持零烧录进 MP4 / 预览，是否同意？

**音频**
1. `patchProductShellAssetExternalLocators` 在求值副本中写入绝对 URI；P1 改为「解析后的当前沙盒绝对 URI」后，节目声音求值与导出音频是否需要额外回归？
2. 音频素材与音频代理是否全部纳入归档闭包？代理缺失时重新生成是否可接受？
3. 保存 / 自动保存去抖是否会影响播放中的音频状态（预期不影响，因为只写已提交文档）？

**跨端**
1. 各端 `projectRoot` 的取得方式（iOS / Android 应用容器、桌面 `XDG_DATA_HOME` 等）由宿主注入，是否同意？
2. 是否允许「外部引用、不拷贝进工程」的素材？若允许，跨设备迁移时如何标记需重链接？
3. 归档包在跨端传输 / 同会话调度中的大小上限与分块策略是否有额外约束？
4. Web 端无文件系统路径，草稿存浏览器存储；是否同意 Web 只复用纯 Dart 路径规范化逻辑，保持低优先级？

**美术设计**
1. 缺件 / 离线提示：在媒体栏沿用 `offline-media-banner`，并在打开草稿时显示页内提示条与「重新链接」入口，样式与位置是否合适？
2. 「一键归档」替换为真实归档后，模式选择（完整母版 / 代理 / 链接）、页内进度、取消按钮、结果与缺件清单的呈现方式。
3. 保存状态提示（「草稿已保存 / 保存失败」）是否需要显示最后保存时间，避免频繁闪烁？
4. 以上控件均需零弹窗、`EditingBayTokens`、`>= 48×48dp`，是否同意？

---

## 6.5 剪映（CapCut）草稿包与离线素材对齐明细（R2 增补）

对照用户在 `[t623u]` / `[t624u]` 明确要求的「规划与编码均须对齐剪映交互逻辑与行为习惯」，补充跨端工程互通与归档层（P3/P4 直接落地）的剪映对齐契约：

| 维度 | 剪映（CapCut）行为习惯 | Studio 规划对齐细则（P1/P2 已落地 + P3/P4 补齐） |
| --- | --- | --- |
| **草稿包目录布局** | 独立草稿目录，草稿 JSON 与媒体/字幕/字体按相对路径组织，整体拷贝到新路径或新设备直接打开 | 全部落盘路径强制 POSIX 相对路径（`media/`、`captions/`、`fonts/`），绝不落盘 `projectRoot` 或宿主绝对路径；P1/P2 已通过沙盒搬迁与随机目录解包 PCM 逐字节一致验证 |
| **缓存与工程分离** | 代理、缩略图、预渲染缓存与草稿资产隔离，清理缓存不损坏草稿，归档默认不裹挟可重建缓存 | 归档闭包只打包原片/字幕侧车/`fontRef` 闭包（按内容 hash 去重），代理/智能预渲染缓存独立存放且可随时重建；支持「完整原件」「仅链接」模式切换 |
| **无感自动保存** | 编辑期间静默自动保存、无手动「保存弹窗」，退出/切后台自动落盘，未点击确认的面板预览态不污染草稿 | P2 已落地 `DraftSaveScheduler` 防抖合并 + 忽略播放头拖拽 + 面板未提交会话不落盘 + 生命周期暂停 flush + 原子写盘与损坏备份恢复；P3 页内状态条静默展示「已保存 / 保存中 / 保存失败」及最后保存时间（零闪烁、零弹窗） |
| **打开草稿离线素材检测与重链接** | 打开草稿发现源素材丢失时，时间线片段标红/标离线并提供「重新链接 / 替换素材」一键入口，且批量重链同一目录 | P1 已在草稿恢复时主动触发 `offline-media-banner`；P3 补齐时间线离线片段视觉标识、页内「重新链接 / 批量同目录重链 / 替换素材」交互（`EditingBayTokens`、`>= 48×48dp`、零弹窗） |
| **打包归档与缺件透明** | 打包导出工程包时页内展示进度与可取消按钮；若存在离线素材明确列出缺件清单，绝不生成静默缺件的伪完整包 | P2 已在 `StreamingProjectArchive` 实现流式分块（无 128/256 MiB 内存上限）、取消清理暂存、原件模式缺源 fail-closed 与链接模式 `missingExternalRefs`；P3 接入工作台真实「一键归档」页内进度条、取消与缺件清单展示 |

---

## 7. 修改记录（R1 / R2）

| 日期 | 版本 | 修改内容 | 依据 |
| --- | --- | --- | --- |
| 2026-12-24 | R1 | 新建本文：核对 `7c7a5eca` 实码（Schema/Store 文档层 hash + `packagePath` 相对路径；工作台草稿 `media[].uri` / `proxies[].uri` 绝对路径；草稿保存无去抖、无目录 fsync；工作台归档为硬编码 demo 计划；`ProjectArchive` 全量驻留内存；缺性能基准），设计相对路径与沙盒解耦规范、保存 / 自动保存加固、真实归档流水线，规划 P1–P4，列出测试矩阵、红线、风险与四方审阅问题 | 用户 `[t619u]` 第 3 项 |
| 2026-12-24 | R2 | 增补 §6.5 剪映草稿包目录布局、缓存与工程分离、无感自动保存、离线素材检测/重链接及打包归档缺件透明对齐明细，指导 P3/P4 实现 | 用户 `[t623u]` / `[t624u]` |
