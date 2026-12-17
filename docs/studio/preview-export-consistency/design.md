# 时间线播放器预览 ↔ 导出效果完全一致 · 规划设计 v6

- 状态：**v6，四份审核都同意（字幕导出、美术设计、跨端、音频）。按用户 t484u，进入编码。** 不合入 main。产品预览与导出仍不一致。 四份 v5 审核结论（v5 正文提交 `be879f04`，其后 `fb6319e9` 记入 v5 送审、`df2d11e8` 与 `dd6a662b` 只记入 v5 审核，未再改 v5 正文）：字幕导出**同意** v5 的设计，附不阻止同意的建议（1.1 和 3.9 第 5 条第一小点的旧说法建议改字；3.9 第 5 条锚定字幕「保留导出开始时的 `timelineRange`」建议说准为这次删除之前、导出克隆上这条字幕当时的 `timelineRange`）；美术设计**同意** v5 的设计，附不阻止同意的意见（同样建议改掉这两处旧说法；单独编辑导出克隆的界面如果碰上正在进行的导出，没写怎么让用户知道这一次成片用的是任务开始时固定的那一版；另写 v5 正文开头仍写「尚未送审」，这针对的是送审记录之前的提交 `be879f04`）；跨端**不同意** v5 按现状结束审核（任务内固定这一设计点同意；1.1 和 3.9 第 5 条的旧说法还要改字）；音频**不同意** v5 按现在的文字进入编码（内嵌声音规则可以同意；同样要改这两处旧说法）。用户 t483u 说「继续」。v6 按这四份 v5 审核改字并补写上述意见；不把四个其他 bot 写成都同意了 v5。v5 在此之前已按用户 t482u 送审（`fb6319e9`）。四份 v4 审核结论（正文基线提交 `28f2efbc`，其后只记入审核、未改 v4 正文）：字幕导出**同意** v4，附不阻止同意的实现注意（导出克隆上删除指定付费片段时不要直接走 `applyCaptionIntervalEdit`；3.5 第 13 条「负值只可能来自取整」不准确；同意 `localTimeUs` 按有理数差只做一次 `tiesToEven`；建议把「条目时长同理」展开成式子）；美术设计**同意** v4，附不阻止同意的注意（没写从哪里打开导出克隆、编辑克隆时怎么标明这是导出克隆）；跨端**不同意** v4 按现状结束审核（一次导出任务开始使用克隆后，这次任务所用的克隆内容要固定）；音频**不同意** v4 按现在的文字进入编码（导出界面只作用于这一次导出的内嵌音频选项未写入，可能成片有、预览无）。用户 t481u 说已经审核完了。v5 按这四份 v4 审核补写上述设计点；不把四个其他 bot 写成都同意了 v4。已同意的架构不变：一份状态、一个节目合成器、两个出口；导出克隆是独立的时间线数据副本，可以单独编辑，两边编辑互不影响；删除指定付费资源只是单独编辑的一种；留空、不前移已由四份 v3 审核确认；一次导出任务开始使用导出克隆时固定这一次所用内容。阶段 1 提交 `76da0a2e` 和其后未提交的阶段 2 改动先核对是否符合 v6，不直接合入，也不标成完成。**产品预览与导出仍不一致。** 不跑全量跨平台用例目录。
- 用户要求：2026-12-08 17:52 Asia/Shanghai（t469u）「时间线的播放器预览和导出在效果上需要完全一致，这个是基础能力，需要达成，你来做」。此前 17:23 / 17:24 已明确：这是时间线编辑的基础能力，不只是字幕。2026-12-08 18:02 之后（t472u）：当前不是同一条渲染管线，仍可能有问题；啾啾自己的方案也需要其他 bot 审核同意。2026-12-08 18:13（t474u）：「导出可以通过clone时间线，这样就可以后台导出了，同时假如有需要付费的时间线资源也可以在导出时间线删除而不会到编辑工程」（见 3.9）。2026-12-10 11:33（t476u）：「核心在于clone时间线的数据独立性，需要可以单独编辑」（见 1.1、3.9）。2026-12-10（t478u）：「你用skill重写规划」——用已安装的 Superpowers 套件里规划设计阶段的 skill 重写本规划：按 `brainstorming` 的设计文档要求整理的设计稿在 `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md`，按 `writing-plans` 格式写的实施计划在 `docs/superpowers/plans/2026-12-10-preview-export-consistency.md`。2026-12-10（t481u）：「已经审核完了」——四份 v4 审核已到，写入本 v5。用户 t482u 要求送审，v5 已送审。用户 t483u：「继续」——按四份 v5 审核把规划设计修订为 v6。用户 t484u：「写完送审，同意就直接进入开发，不同意继续修改送审，一直可以推进开发」——v6 正文提交 `69cb11a0` 已推送后，已在 Studio开发 群请跨端、字幕导出、音频、美术设计再审。两份 skill 文档都以本 v6 为准。四份 v6 审核都同意后，按用户 t484u 进入编码。不合入 main。
- 流程：`docs/studio/DEVELOPMENT-PROCESS.md` —— 规划设计 → 审核优化 → 编码 → 测试。四份 v6 审核都同意后，按用户 t484u 从「审核优化」进入「编码」。v5 已按用户 t482u 送审；四份 v5 审核到齐后，用户 t483u 要求继续，本稿修订为 v6。
- 基线：第 2 节的现状核对沿用 v1，基线为共享检出 `/workspace/agent-foundation-20261125`、分支 `feat/studio-foundation-20261125` 的 `73af3ce4`。v2 另核对了 `c3bf3bab`（只读，2026-12-08 18:10 Asia/Shanghai）上的 `packages/studio_document/lib/timeline_graph.dart`、`packages/studio_sdk/lib/studio_sdk.dart`、`native/studio_media/src/studio_media.cpp`，结论见 2.7。v3 另只读核对了共享检出 `186f68c8`（2026-12-08 18:28 Asia/Shanghai）上的 `packages/studio_sdk/lib/studio_sdk.dart`（`playTimeline` 与导出的 `prepareAudioAsync` 调用）、`packages/studio_media/lib/audio_pipeline.dart`（`_prepareAudio`、`AudioBusGraph`、`mix48k`）、`packages/studio_document/lib/audio_bus.dart`、`native/studio_media/src/pulse_playback.inc`、`native/studio_media/README.md`（同一引擎并发返回 `RESOURCE_BUSY`）、`packages/studio_document/lib/time.dart`（`FrameRate.frameTime`），以及独立克隆 `/workspace/studio-caption-motion-impl` 的 `caption_motion.dart`（`CaptionMotionSampler`、`CaptionCanvas`），结论见 2.7、2.8。
- v5 审核意见（v6 的依据）：
  - 字幕导出（同意 v5 的设计；建议改掉 1.1 和 3.9 第 5 条第一小点的旧说法；建议把锚定字幕「保留导出开始时的 `timelineRange`」说准）：`docs/studio/preview-export-consistency/review-字幕导出-v5-20261210.md`
  - 美术设计（同意 v5 的设计；同样建议改掉这两处旧说法；注意：有进行中的导出任务时，单独编辑导出克隆的界面要让用户知道这一次成片用的是任务开始时固定的那一版；写 v5 正文开头仍是「尚未送审」，针对送审记录之前的 `be879f04`）：`docs/studio/preview-export-consistency/review-art-design-v5-20261210.md`
  - 跨端（不同意 v5 按现状结束审核；任务内固定这一设计点同意；两处旧说法还要改字）：`docs/studio/preview-export-consistency/review-kuaduan-v5-20261210.md`
  - 音频（不同意 v5 按现在的文字进入编码；内嵌声音规则可以同意；两处旧说法还要改字）：`docs/studio/preview-export-consistency/review-audio-v5.md`
- v3 审核意见（v4 的依据）：
  - 美术设计（同意 v3 的设计；确认留空、不前移）：`docs/studio/preview-export-consistency/review-art-design-v3.md`
  - 跨端（同意 v3 的设计；同意留空、不前移）：`docs/studio/preview-export-consistency/review-kuaduan-v3-20261208.md`
  - 音频（不同意 v3 按现状进入编码；从声音看同意留空、不前移）：`docs/studio/preview-export-consistency/review-audio-v3.md`
  - 字幕导出（同意 v3 的设计，附两条不阻止同意的说明；确认留空、不前移）：`docs/studio/preview-export-consistency/review-字幕导出-v3-20261208.md`
- v2 审核意见（v3 的依据）：
  - 美术设计（同意，附一处不阻止同意的建议）：`docs/studio/preview-export-consistency/review-art-design-v2.md`
  - 跨端（不同意按现状进入编码）：`docs/studio/preview-export-consistency/review-kuaduan-v2-20261208.md`
  - 音频（不同意按现状进入编码）：`docs/studio/preview-export-consistency/review-audio-v2.md`
  - 字幕导出（不同意按现状进入编码）：`docs/studio/preview-export-consistency/review-字幕导出-v2-20261208.md`
- v1 审核意见（v2 的依据）：
  - 跨端：`docs/studio/preview-export-consistency/review-kuaduan-20261208.md`
  - 字幕导出：`docs/studio/preview-export-consistency/review-字幕导出-20261208.md`
  - 音频：`docs/studio/preview-export-consistency/review-audio.md`
  - 美术设计：`docs/studio/preview-export-consistency/review-art-design.md`
- 前序差距清单：同目录 `inventory.md`（当时基线 `a48eea1a`）。
- v1 备份：`/workspace/studio-preview-export-consistency/design.v1-before-single-compositor.bak`（与 v1 逐字节相同）。
- v2 备份：`/workspace/studio-preview-export-consistency/design.v2-before-v3.bak`（与 v2 逐字节相同）。
- v3 备份：`/workspace/studio-preview-export-consistency/design.v3-before-v4.bak`（与 v3 逐字节相同）。
- 已通过设计审核的字幕子方案：`/workspace/studio-caption-motion-jianying-plan/design.md` **v6**。本方案沿用其条目、采样语义、成片字幕裁定和入口语义。字幕导出在 v2 再审（意见 3）中**确认**：字幕从「监视器界面叠加」收紧到「在合成器内绘制」，与其对 v1 的意见一致。继续有效的 v6 裁定：成片带上按播放头所在交付帧命中的工程字幕条目，包括静态字幕和带动效的字幕；采样只用同一个 `CaptionMotionSampler`，`localTimeUs = t - caption.startUs`（t 只由交付帧决定，见 3.5 第 2 条）；「Studio Title」和样式预设名不是工程字幕，不能画进节目帧；默认关闭的「字幕烧录」开关不能决定成片里有没有字幕；SRT / VTT / ASS 侧车不能代替成片内字幕；诚实失败不是完成。被取代的只有 v6 写绘制位置的几句：第 3.6、4.1 节「预览里的动画是节目监视器上的界面叠加，不是把字幕烧进预览帧」，第 5.3 节监视器动画「是 Flutter 叠加」，第 4.3 节导出「生成烧录用 ASS（或该平台等价的画字路径）」。改为：合成器按同一采样把字幕字形画进节目帧，监视器显示这张已带字幕的节目帧，导出编码同一批节目帧。收紧不新增预览烧录开关。**字幕 v6 正文尚未改写**，仍写着界面叠加和烧录用 ASS；改写之前，以本一致性方案的合成器内绘制为准。本稿没有改字幕 v6 正文。
- 本稿只改设计文档和进度文档，不改产品代码，不碰实现工作区 `/workspace/studio-preview-export-consistency-impl` 里未提交的阶段 2 改动，不推送实现分支，不合入 `main`。

---

## 1. 用户要求与完成标准

### 1.1 用户要求

用户要的是：**时间线上播放器预览看到的效果，导出成片必须同样带上。** 这是基础能力，不是可选项，不只覆盖字幕。

范围是**整条时间线**上用户能在节目监视器（播放器预览）里感知到的画面与声音效果，包括但不限于：剪辑落点画面、变速、变换、透明度与关键帧、转场、滤镜/调色、多轨叠加、音频增益/淡入淡出/限幅、静态字幕、字幕动效。

用户 t472u 补充：两边不是同一条渲染管线就仍可能有问题；方案要经其他 bot 审核同意。

用户 t474u（2026-12-08 18:13）补充：「导出可以通过clone时间线，这样就可以后台导出了，同时假如有需要付费的时间线资源也可以在导出时间线删除而不会到编辑工程」。写入如下（详见 3.9）：

- 导出开始时克隆一份时间线。后台导出的数据取自这份克隆，不取自正在继续编辑的工程（v3 写「后台导出只读这份克隆」，v4 按 t476u 改清楚：这只说明导出任务的取数来源，不表示克隆不能被编辑），因此导出期间编辑工程不会改变这次导出，对导出克隆的编辑也不会写回编辑工程。
- 克隆生成时是导出开始时编辑时间线的快照。克隆没有被单独编辑时，克隆上的效果必须与该快照在节目监视器上的效果一致，并且仍由同一个节目合成器出帧。克隆不是第二条合成路径。
- 需要去掉付费的时间线资源时，只在导出用的克隆上删除，不删除、不改动编辑工程。
- 这种删除是用户允许的、只发生在导出克隆上的差异（v4 按 t476u：删除是对导出克隆单独编辑的一种，不是唯一一种），不能被扩大成其他效果不一致的理由。删除了哪些资源要能说明，不能静默删掉别的内容。
- 删除范围以用户或既有规则指定的付费资源为限；具体判定不在本次擅自补全；未指定时不删除。

用户 t476u（2026-12-10 11:33）补充：「核心在于clone时间线的数据独立性，需要可以单独编辑」。写入如下（详见 3.9）：

- **核心是导出克隆时间线的数据独立性。** 导出克隆是一份独立的时间线数据副本，不是编辑工程时间线的引用、视图或共享可变存储。
- **导出克隆可以单独编辑。** 对导出克隆的编辑只改这份克隆，不改编辑工程。导出克隆生成之后，对编辑工程的编辑也不改这份克隆。
- v3 写的「后台导出只读这份克隆」，只表示导出任务从导出克隆取数据，不从正在编辑的工程取数据；它不表示导出克隆不能被编辑。v4 把这句改清楚。
- 在导出克隆上删除指定的付费资源，是对导出克隆单独编辑的一种，不是导出克隆上唯一允许的编辑。用户没有列出导出克隆上还能做哪些编辑，本稿不限定编辑种类，也不发明付费资源的判定规则。
- 一致的对照分开写：这一次导出的成片由同一个节目合成器根据这一次导出任务开始使用导出克隆时固定下来的那一版内容算出；编辑工程的节目监视器显示编辑工程。克隆被单独编辑过时，两者可以不同，这种差异要能列出、不写回编辑工程；克隆没有被单独编辑时，它仍是导出开始时的快照，成片必须与该快照在节目监视器上的效果一致。

用户 t538u 补充：「分辨率、帧率、码率等参数这一块对齐我们的竞品即可，播放器、时间线、导出、代理文件、工程」。写入 3.10。这是参数档对齐剪映和 Adobe，不缩小预览与导出效果一致的完成标准。本补充待其他 bot 审，不因 v6 已同意而视为已审。

### 1.2 完成标准（产品层面）

满足以下全部条件，才可宣称「预览与导出效果完全一致」：

1. **同一份时间线状态**：预览与导出读取同一份工程/草稿中的时间线语义（片段范围、速率、变换、透明度、转场、滤镜、音量/淡化、工程字幕条目与动效等），不得各读一套示意状态。同一份状态是必要条件，不是充分条件。按 t474u，导出读取的是导出开始时克隆的快照；按 t476u，这份导出克隆是一份独立的时间线数据副本，可以单独编辑。导出克隆没有被单独编辑时，它与导出开始时的快照是同一份状态；被单独编辑后，它与编辑工程是两份各自独立的数据（见 3.9）。
2. **同一个合成器出帧出声**：预览呈现的画面和声音，与成片在对应时刻解出的画面和声音，必须是**同一个合成器**在该时刻算出的节目帧和节目声音。预览显示这一帧，导出编码这一帧序列。不允许预览端或导出端在合成之后或之外再各自算一遍效果。
3. **合成之后才允许的差异**：允许的只有两类，而且都只能发生在合成完成之后：
   - 编码器量化：把同一张节目帧编码成 H.264 等格式时的损失；
   - 分辨率代理：把**同一张节目帧**等比缩小后显示。
   颜色空间、像素格式、透明度预乘在合成器内定一次，代理和编码只能沿用，不能另做一次颜色转换或另一套缩放解释。这个容差**不能**用来放过两条效果实现。不允许「预览有、成片无」或「成片有、预览无」的效果有无差异。
4. **入口不撒谎**：不能用默认关闭的开关，让预览里已经显示的效果从成片里消失（见第 5 节）。侧车字幕文件不能代替成片内字幕。limiter 按同一个用户选择决定，见 4.8。
5. **六端都是目标**：iOS、Android、Windows、Linux、macOS、Web。某端暂时不能运行同一个合成器时的诚实失败**只是尚未完成时的拒绝，不是完成**，也不能用另一套近似合成冒充一致。Linux 上的对照不能写成六端已经一致。
6. **验证要对比同一时刻**：编码后的验证必须比较同一播放头/同一时间码下的预览帧（取自合成器输出）与导出结果，不能只检查接口或枚举是否存在。
7. **明确失败 ≠ 完成**：尚未支持的组合必须拒绝导出或拒绝声称一致，不得静默产出与预览不同的成片；但拒绝本身不记作「已一致」。
8. **一致的对照按导出克隆是否被单独编辑分开写（t474u、t476u；v5 按跨端 v4 审核补任务内固定）**：
   - 导出开始时克隆一份时间线。这份导出克隆是一份独立的时间线数据副本，生成时是导出开始时的快照；快照固定导出开始时的时间线语义，以及各片段当时引用的媒体版本、工程字幕条目和字幕绘制所用的字体及字体替代策略、`officialClipGain` 的静态增益和音量关键帧包络、限幅选择（3.9 第 1、2 条）。
   - **一次导出任务内部固定克隆内容（v5，按跨端 v4 审核）**：一次导出任务开始使用导出克隆时，固定这一次任务所用的克隆内容。任务进行期间再对这份克隆做单独编辑，不改变这一次任务正在生成的成片；后来的单独编辑留给之后的导出。单独编辑清单列出的，是这一次任务固定下来的那一版克隆相对导出开始时快照的差异（3.9 第 1、5、6 条）。这不否定克隆可以单独编辑，也不要求克隆生成后永远不能再改。
   - **这一次导出的成片**，由同一个节目合成器根据**这一次任务开始使用导出克隆时固定下来的那一版内容**算出。
   - **编辑工程的节目监视器**显示**编辑工程**。
   - **导出克隆被单独编辑过时**：成片和编辑工程的监视器可以不同。这种差异是用户允许的、只发生在导出克隆上的差异，必须能列出，不能写回编辑工程，也不能扩大成预览和导出两边各自算效果的理由。
   - **导出克隆没有被单独编辑时**：它仍是导出开始时的快照，成片必须与该快照在节目监视器上的效果一致。
   - 导出克隆上的单独编辑包括删除用户或既有规则指定的付费资源，但不以删除为限；本稿不限定编辑种类。没有列出的差异仍算不一致（见 3.9）。
9. **同一个合成器指同一份合成实现，不是同一个可变引擎**：预览和后台导出使用同一份合成代码和同一套效果求值，但各自持有独立的执行状态和解码状态，互不占用（见 3.1、3.9 第 8 条）。

### 1.3 本步交付与非交付

| 本步做 | 本步不做 |
| --- | --- |
| 把规划设计从 v5 修订为 v6：按四份 v5 审核改掉 1.1 和 3.9 第 5 条的旧说法，说准锚定字幕保留的 `timelineRange` 时间基准，补写有进行中的导出任务时单独编辑导出克隆的界面要让用户知道这一次成片用的是任务开始时固定的那一版，供其他 bot 再审 | 改产品代码 / 共享检出产品代码；把 v6 送给其他 bot 或通知其他 bot |
| 选定一个合成器的设计，写清它要补的能力；同步更新按 `brainstorming` / `writing-plans` 整理的设计稿与实施计划 | 编码、合入、推送实现分支；执行实施计划里的编码任务 |
| 逐条记录修改：文档、章节、改前、改后、对应审核意见或用户 t483u | 碰实现工作区 `/workspace/studio-preview-export-consistency-impl` 与未提交的阶段 2 改动 |
| 沿用字幕 v6 的采样语义与成片字幕裁定；保留已同意的架构与导出克隆规则 | 推翻字幕数据层或 v6 裁定；改写字幕 v6 正文；发明界面控件名或接口名 |
| 标清仍为缺口的项；如实记录四份 v5 审核结论（两个同意、两个不同意按现状结束或进入编码） | 把设计写成产品已经一致，或写成四个其他 bot 都同意了 v4 / v5 |

---

## 2. 以当前共享 HEAD 重新只读核对

### 2.1 基线与未合入工作区

| 位置 | 提交 | 是否算共享已有 |
| --- | --- | --- |
| `/workspace/agent-foundation-20261125` | `73af3ce4` | **是**（本稿「共享已有」均指此） |
| `/workspace/studio-jiujiu-wiring` | `dc589c27` | 否 |
| `/workspace/studio-art-reachability-20261208` | 进度文档记 `f0a8f78d`（父 `212b4f0d`） | 否 |
| `/workspace/studio-caption-motion-impl` | HEAD `be7f725d`（其上有 `bcaefb49` 数据层） | 否 |
| `/workspace/studio-i060-limiter-20261208` | 进度文档记 `ac59b0ab` | 否 |
| `/workspace/studio-collab-logic` | `ec30b9e9` | 否；与像素路径无关 |

未合入内容不得当成共享分支已有。

相对 `inventory.md`（`a48eea1a`）：产品壳主预览仍是示意、主导出仍是 trim/concat ± finisher bake、`TimelineVideoGraph` 仍单轨且拒字幕、共享分支仍无 `caption_motion*.dart`。本轮未发现推翻「不一致」总结论的合入。

### 2.2 产品壳主预览是什么

**主预览面 A — 桌面工作台中心监视器（产品壳主路径）**

- 产品壳：`StudioDesktopShellApp` → 打开草稿后 `DesktopWorkbenchShell`（`studio_desktop_shell_app.dart` 约 365；`apps/studio_demo` / `apps/studio_web` 均启动该壳）。
- 中心预览：`DesktopWorkbenchShell` → `_Preview` → `DefaultWorkbenchLivePreview`（`desktop_workbench_shell.dart` 716–741）。
- **画什么**：按 `session.appliedPrefabs` 加载 LUT / 转场预设 / 字幕样式预设，用 `LiveFilterPreviewCanvas`、`LiveTransitionPreviewCanvas`、`LiveCaptionOverlay` 做 **CustomPaint / Flutter Opacity·Scale 示意**；文字用样式预设的 `caption.label`（`default_workbench_live_preview.dart` 114–158）。**不解码时间线真实媒体帧，不按 clip 的 source/timeline 范围采帧。**
- 同源示意：四区 `WorkbenchProgramMonitor` 同样叠 LUT/转场示意 + `LiveCaptionOverlay`，文字默认 `captionPreviewText = 'Studio Title'`（`studio_workbench_models.dart` 429；`studio_workbench_monitor.dart` 86–134）。只由手填 Preview text 改写，**不按播放头切换工程字幕条目**。
- 会话侧虽有真实 `clips` / `mediaSources` / `playheadUs`（`workbench_session.dart`），但主监视器组件**没有**把它们接到 `TimelineVideoGraph.sampleFrame` 或 `renderTimelineFromAudioClock`。

### 2.3 产品壳主导出是什么

**导出处 X — 工作台渲染队列（产品壳主路径）**

- 入口：`ProfessionalWorkbenchController.enqueue` → `runQueuedJob` → `_executeStarted` → `renderExecutor.execute`（约 1253–1387）。
- 实现：`FfmpegRenderExecutor.execute`（`studio_media_cache_io.dart` 307+）：真实媒体 **trim/concat**；可选 Phase 36/37 **finisher bake** 挂 `-filter_complex`；`rate != 1` 在 `resolveRenderInputs` **跳过**（约 1198–1200），execute 再拒非 1.0（约 438–441）。
- **默认不走** `TimelineFiltergraphCompiler.executePlan`。`compileFiltergraphPreview()`（约 2747–2799）只编译计划写状态文案，**不执行导出**。
- 花字：`planCaptionBurnin()` 明确「未运行 FFmpeg」（约 6560–6603）。默认 execute **无** `subtitlePath` / 字幕烧录。
- 因此主导出写出的是：裁切拼接 ± 精修 bake，**不是**监视器上那套 LUT/转场/叠字示意，也**不**烧工程字幕。

### 2.4 已存在的真实帧路径（非产品壳主路径）

**预览面 B — FoundationApp 时间线帧预览**

- `FoundationApp` → `_requestTimelineVideo` → `workspace.renderTimelineFromAudioClock()` → `RawImage`（`studio_editor_ui.dart` 约 261–321、2060）。
- 底层：`TimelineVideoGraph.sampleFrame` + 必要时 `previewAssetSource`（透明度 / 变换 / raster / dissolve·luma wipe）。
- 限制（`timeline_graph.dart`）：`captions` 非空 → `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`；`tracks.single` **单视频轨**；`timeMap.rate != 1` → `RETIME_RENDER_NOT_IMPLEMENTED`；文件头写明不是完整多轨 RenderGraph。

**导出处 Y — SDK `StudioWorkspace.exportVideo`**

- native `renderAsync` + graph 的 encoderSegment / dissolve 编译。
- 同样硬拒绝：有字幕、`rate != 1`。
- 在 **无字幕、rate=1、单视频轨、已准入的 opacity/transform/raster/dissolve·luma wipe、母线音频** 条件下，B↔Y **代码路径不同但结果可对齐**。这是命令工作台/测试路径，**不是**桌面壳中心监视器。

**侧车字幕**：SRT/VTT/ASS 导出存在；Foundation UI 写明 no MP4 text rendering。侧车 **≠** 成片内字幕。

### 2.5 分项核对摘要（主对照：预览 A ↔ 导出 X）

判定：一致 / 结果不同 / 双方未实现（相对用户期望为缺口）/ 限定路径可对齐（B↔Y，非主路径）。

| 效果项 | A 预览 | X 导出 | 判定 | 关键证据（`73af3ce4`） |
| --- | --- | --- | --- | --- |
| 剪辑落点画面 | 不播真实 clip 帧 | trim/concat 真实裁切 | **结果不同** | `_Preview`；`resolveRenderInputs`；`FfmpegRenderExecutor.execute` |
| 变速 | 不表现真实变速画面 | rate≠1 跳过/拒绝；filtergraph 编译器有 setpts 但默认未挂 | **结果不同** | controller 1198；cache_io 438；`timeline_filtergraph.dart` setpts |
| 变换 | Flutter Transform 打在示意画布 | 默认 trim 路径不写变换；B 有 transform2d | **结果不同** | `default_workbench_live_preview.dart` 123–124；execute 无 transform |
| 透明度/关键帧 | Opacity 打在示意上；曲线控件改 session | 默认导出不写 opacity 关键帧 | **结果不同** | 同上 previewValue；enqueue 未带 keyframe 图 |
| 转场 | LiveTransitionPreviewCanvas 示意 | 硬切拼接；compile 可造 xfade 但不执行 | **结果不同** | monitor/preview canvas；`compileFiltergraphPreview` 仅计划 |
| 滤镜/调色 | LiveFilterPreviewCanvas 参考 LUT | 空 bake 或另一套 finisher，≠ 监视器 LUT 示意 | **结果不同** | appliedPrefabs LUT；finisherBake* |
| 多轨叠加 | 未合成多视频轨 | 未实现多轨合成（concat 序列，非叠化多轨） | **双方未实现** | graph `tracks.single`；execute concat |
| 音频增益/淡化/限幅 | 主监视器无对时间线听感对齐的保证 | filtergraph 支持 volume/afade，默认 execute 未用；limiter 默认导出未接（未合入 I-060 亦 `defaultExportUsesLimiter=false`） | **结果不同** | `timeline_filtergraph` volume/afade；进度文档 limiter |
| 静态字幕 | 示意叠字（预设名或「Studio Title」） | MP4 不烧；有字幕时 Y 直接拒绝 | **结果不同** | LiveCaptionOverlay；CAPTION_RENDER_POLICY；planCaptionBurnin 未跑 FFmpeg |
| 字幕动效 | 监视器无 Sampler | 共享无动效 ASS→成片；独立克隆有生成器未接线 | **结果不同** | 共享无 `caption_motion*.dart`；impl `be7f725d` 头注释不接产品导出 |

**总结论（重核后）：仍然不一致。** 产品壳主路径上，预览是示意，导出是裁切拼接 ± 精修；二者不是同一合成器。

### 2.6 字幕阶段 C 提交核对（只读）

独立克隆 `/workspace/studio-caption-motion-impl`：

- 提交 **`be7f725d3fab1a1f5120aabf633453f95aed1c68`** 存在：`feat(studio_document): add caption-motion ASS text generator (phase C)`。
- 主要新增：`packages/studio_document/lib/caption_motion_ass.dart`（+ 导出 barrel）、单测、golden、独立 libass smoke 与 notes。
- 文件头写明：经 `CaptionMotionSampler` 采样；**不接线产品导出或 UI**；**不用预览占位文字**。
- 其上数据层仍为 `bcaefb49`。二者均**未合入**共享 `73af3ce4`。共享分支仍无这些文件。

---

### 2.7 v2 补充核对：两条现有路径为什么都不能原样定为完整管线

只读核对 `c3bf3bab`，2026-12-08 18:10 Asia/Shanghai。

**`TimelineVideoGraph`（`packages/studio_document/lib/timeline_graph.dart`）**

- 文件头原文：`Admitted single-video-track graph with scalar/keyframed opacity over black. Not the complete multi-track/all-parameters/GPU RenderGraph.`
- 工程 `captions` 非空 → `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`。
- `timeMap.rate != 1` → `RETIME_RENDER_NOT_IMPLEMENTED`。
- `backgroundRGBA` 不是不透明黑 → `TIMELINE_BACKGROUND_UNSUPPORTED`。
- `previewWidth` / `previewHeight` 把最长边限制在 128。
- 它输出的是采样点 `TimelineVideoPoint`（源时间、opacity、transform、secondary、mix、raster、luma wipe）和给 native 的配方（`compileDissolves`、`encoderSegment`），**本身不画像素**。

**native CPU 合成节点（`native/studio_media/src/studio_media.cpp`）**

- 注释原文（426–428 行）：`CPU reference: opaque Rec.709 YUV420 -> explicit full-range RGB -> linear Rec.709 premultiplied opacity over black -> SDR YUV420. Same node feeds timeline preview and the actual encoder frame.`
- 导出循环和 `preview()`（`sm_preview`）都调用同一组函数：`render_opacity_frame`、`render_dissolve_frame`（场景线性 cross dissolve，注释写明最多 2 个解码源）、`render_luma_wipe_frame`。
- SDK `previewTimelineAt` 注释：`Explicit still timeline preview uses the SAME full-size native CPU node and YUV420 buffer conversion as final export, then downsamples for display.`
- 预览出口 `preview_pixels` 在合成之后把帧等比缩到最长边不超过 128，并转成 RGBA。
- README：`This CPU-only Linux slice is NOT the full hardware MediaPort ... full RenderGraph/timeline playback/proxy, or release distribution.`
- native 里没有字幕或文字绘制。

**filtergraph（`packages/studio_media_cache/lib/timeline_filtergraph.dart`）**

- 编译出 `setpts`、`lut3d`、`xfade`、`subtitles=` 等 FFmpeg 滤镜；默认导出队列没有执行 `executePlan`。
- `subtitles=` 烧的是 `subtitlePath` 指向的字幕文件，不是按播放头命中的工程字幕条目。
- v1 第 9.2 节第 10 条（v2 9.3 第 8 条）：native 与 FFmpeg 对同一 dissolve/LUT 是否像素级一致，仍**无法判断**。

**音频（v3 按音频 v2 审核改正，并以源码只读核对 `186f68c8`）**

- v2 原文写「导出音频：native `prepareAudioAsync` 解码 PCM，由调用方按 1024 帧块跑 Dart `AudioBus`，再交 AAC 编码」「预览播放：native `pulse_playback.inc` 是 Linux PulseAudio 异步适配器」「没有核对到一条预览和导出共用的音频效果求值」。这一段把预览播放写成 Pulse 适配器，不完整。
- **播放也先调用 `prepareAudioAsync`。** Foundation 的 `playTimeline`（`packages/studio_sdk/lib/studio_sdk.dart` 2232 行起，文档注释为「Bounded pre-rendered audio timeline audition, NOT a video RenderGraph」）在第 2339 行 `await media.prepareAudioAsync({...})`；离线导出在第 2659 行 `audioPcm = await _media!.prepareAudioAsync({...})`。两处传入的配方都有 `sampleCount`、`segments`、`buses`、`masterId`，片段边界都用 `sampleIndex(..., 48000, Rounding.tiesToEven)` 换算成 48 kHz 采样位置。
- **混音在 Dart 里做。** `prepareAudioAsync`（`packages/studio_media/lib/studio_media.dart` 189 行）在 isolate 里运行 `_prepareAudio`（`packages/studio_media/lib/audio_pipeline.dart`）。`_prepareAudio` 用配方里的 `buses` / `masterId` 建 `AudioBusGraph`，对每个片段调用 native `sm_decode_audio` 解码出 `region.f32`，再按 1024 帧块调用 `mix48k(graph, [PcmInput(busId: ..., samples: raw, channels: 2)])`，写出 `mix.f32`。文件头注释：「Offline file execution, not a device AudioSink or presented-sample clock. One decoded region + final PCM file, <=120s stereo;1024-frame Dart DSP blocks.」
- **Pulse 只播放已经混好的 PCM。** `playTimeline` 准备完成后执行 `media.playback({'op': 'open', 'path': pcm['path'], ...})`；`pulse_playback.inc` 用只读方式打开这个路径对应的文件（「Local PulseAudio asynchronous service adapter」）。它是 Linux 播放出口，不解码时间线，也不做增益、淡化或混音，不是另一套效果求值。导出则把 `audioPcm['path']` 交给 `renderAsync` 编码进成片。
- **所以 Foundation 的播放准备和导出在混音这一步已经调用同一个准备函数和同一段 Dart 混音代码。** 这条混音现在不完整（见下），也不在产品壳主路径上：产品壳中心监视器是示意图，默认导出是裁切拼接（2.2、2.3）。

**这条 Dart 混音现在的缺口（源码核对）：**

- **片段增益和淡化没有进入这条混音。** 片段配方只有 `path`、`streamIndex`、`destStart`、`sampleCount`、`startSample`、`busId`。`_prepareAudio` 构造 `PcmInput` 时只传 `busId`、`samples`、`channels: 2`，不传片段增益或淡化。`mix48k` 施加的是输入和总线的 `gainDb`、`pan`、静音、solo，以及可选的总线自动化。共享分支另有 `packages/studio_document/lib/clip_gain.dart` 和 `audio_mix_recipe.dart`（`audio_mix_recipe.dart` 会把 `officialClipGain` 放进 `PcmInput`），但 `_prepareAudio` 没有调用它。**v4 按音频 v3 审核补写（源码核对见 2.9）**：已持久化的片段增益不只是静态值。`officialClipGain` 在片段没有音量关键帧时给出静态 `gainDb`，有音量关键帧时给出 `GainEnvelope`，包络各点的插值为 `hold` 或 `linear`。所以没有进入这条混音的，既有静态片段增益和淡化，也有音量关键帧包络。
- **重叠片段会被拒绝。** `_prepareAudio` 按片段顺序写入，若 `start < cursor`，抛出 `AUDIO_SEGMENT_RANGE`。所以它不能当作重叠音轨已经混在一起。
- **单次上限 120 秒、立体声。** `count < 1 || count > 120 * 48000` 时抛出 `AUDIO_EXPORT_DURATION_LIMIT`；片段数上限 128（`AUDIO_SEGMENT_LIMIT`，`audio_pipeline.dart` 第 22 行）。v4 按音频 v3 审核：这个片段数上限也列入补齐清单（3.2、3.3、4.8、6.6）。
- **没有 limiter。** `_prepareAudio` 只记录峰值，峰值大于 1 时给警告 `CLIPPING_RISK`，不做限幅。

**字幕绘制可用的现有能力**

- `studio_text_shaper`：Linux 原生后端用 FreeType / HarfBuzz / FriBidi 排字（`studio_ot_shape`），另有 GLES2 SDF/MSDF 绘制；Web 有同一 `studio_ot_shape` 契约的 wasm32 构建，README 写明 GLES2 路径不在该切片内。
- `CaptionMotionSampler` 只在独立克隆 `/workspace/studio-caption-motion-impl`（`caption_motion.dart`），未合入共享分支。
- 阶段 C（`be7f725d`）只生成动效 ASS 文本，不接产品导出，不接监视器。

**未提交阶段 2（`/workspace/studio-preview-export-consistency-impl`，只读）**

- 监视器 `timeline_program_monitor.dart`：对抽出的源帧 PNG 套 Flutter `Opacity` 和 `Transform.scale`（绕中心缩放，留在原显示框）。
- 导出 `professional_workbench_controller.dart`：对恒定透明度/缩放另写 FFmpeg `[0:v]scale=iw*$s:ih*$s,format=rgba,colorchannelmixer=aa=$a[vout]`，`scale` 会改变画面尺寸，没有放回原画布。
- 变化中的透明度/缩放关键帧：预览能显示，导出拒绝 `KEYFRAME_SCHEDULE_EXPORT_NOT_IMPLEMENTED`。
- 契约算出 `dissolveMix` 和 `secondary`，监视器没有使用；导出在有 dissolve 时走 filtergraph 计划。

### 2.8 v3 补充核对：引擎并发、交付帧时刻与字幕采样单位

只读核对共享检出 `186f68c8` 和独立克隆 `/workspace/studio-caption-motion-impl`（`be7f725d`），2026-12-08 18:28 Asia/Shanghai。

- **同一引擎并发返回 `RESOURCE_BUSY`。** `native/studio_media/README.md` 原文：「Per-engine concurrent operations return RESOURCE_BUSY, never share decode state.」
- **交付帧起始时刻。** `packages/studio_document/lib/time.dart`：`FrameRate` 是有理数 `n/d`；`Q frameTime(BigInt frame) => Q(frame * BigInt.from(d), BigInt.from(n));`，即 `frameTime(k) = k · d / n` 秒，是精确有理数，一般不是整数微秒（例如 30000/1001）。同文件 `frameIndex(Q t, Rounding mode)` 按传入的取整模式把时间换成帧序号，`Rounding` 有 `floor`、`ceil`、`tiesToEven`。
- **采样点已带源版本。** `TimelineVideoGraph` 的采样点 `TimelineVideoPoint` 有字段 `final String? assetId, sourceVersion;`。素材代理引用里 `sourceVersion` 对应素材的 `version`（`preview_proxy.dart`、`project_semantics.dart`）。
- **字幕采样单位。** 独立克隆 `caption_motion.dart` 的 `CaptionMotionSampler.sample` 接收 `required int localTimeUs`，内部 `final tMs = localTimeUs <= 0 ? 0 : localTimeUs ~/ 1000;`，即向零截断到整数毫秒。`CaptionCanvas` 有 `widthPx`、`heightPx`、`captionHeightPx`（注释：「Output canvas for pixel offsets. Slide distance uses [captionHeightPx].」）。
- **字幕绘制候选底层。** `studio_text_shaper`：Linux 后端有 FreeType / FriBidi / HarfBuzz 排字和 GLES2 SDF/MSDF 绘制；Web 有同一排字契约的 wasm 构建，GLES2 绘制不在该切片（2.7）。

---

### 2.9 v4 补充核对：持久化片段增益、片段数上限与字幕条目时间

只读核对共享检出 `/workspace/agent-foundation-20261125`（分支 `feat/studio-foundation-20261125`，当时 HEAD `4fb671ee`；`packages/` 相对 v3 正文 `b4498ac5` 没有改动），2026-12-10 11:40 前后 Asia/Shanghai。

- **`officialClipGain`（`packages/studio_document/lib/clip_gain.dart`）**：文档注释为「Persisted manual clip gain only」。它在片段上找已准入的 `gain` 效果：没有该效果或该效果 `enabled == false` 时返回 `staticDb: 0`；有该效果但没有关键帧点时返回静态 `gainDb`；有关键帧点时返回 `staticDb: 0` 和 `automation: GainEnvelope([...])`，每个点的插值为 `hold` 或 `linear`。
- **`compileOfficialMixInputs`（`packages/studio_document/lib/audio_mix_recipe.dart`）**：对每个音频片段调用 `officialClipGain`，把 `gainDb: official.staticDb` 和 `automation: official.automation ?? clipAutomation[id]` 放进 `PcmInput`。共享分支上调用它的只有 `packages/studio_document/test/` 下的测试。
- **`_prepareAudio`（`packages/studio_media/lib/audio_pipeline.dart`）**：构造 `PcmInput` 时只传 `busId`、`samples`、`channels: 2`，不传 `gainDb` 或 `automation`，也没有调用 `compileOfficialMixInputs`。所以已持久化的静态片段增益和音量关键帧包络都没有进入这条混音。
- **片段数上限 128**：`_prepareAudio` 第 22 行 `if (segments.length > 128) throw const StudioException('AUDIO_SEGMENT_LIMIT');`。
- **字幕条目时间（`packages/studio_document/lib/caption.dart`）**：`CaptionCue` 的时间线范围 `range` 存为 `TimeRange`，JSON 里 `timelineRange.start`、`timelineRange.duration` 用精确有理数 `Q` 表示。`anchorKind` 可为 `absolute`、`clipLocal` 或 `source`，后两种带 `anchorClipId`。文件头注释写明：`clipLocal` 的新条目在 `MoveClips` 时跟随宿主片段；明确改为 `absolute` 的条目留在原来写定的时间线时刻。

### 2.10 v5 补充核对：导出内嵌音频选项与字幕区间编辑路径

只读核对共享检出 `/workspace/agent-foundation-20261125`（分支 `feat/studio-foundation-20261125`，当时 tip `8bf2348a`），2026-12-10 11:58 前后 Asia/Shanghai。不夸大、不发明接口。

- **导出内嵌音频选项（`packages/studio_editor_ui/lib/studio_editor_ui.dart`）**：界面有 `CheckboxListTile`，`key` 为 `export-embedded-audio`，文案为 “Explicitly include embedded audio of selected video clips in THIS export (not restored automatically)”。它绑定界面状态 `_includeEmbeddedAudio`，默认 `false`，勾选后作为 `includeEmbeddedAudio` 传给 `exportVideo`。工程里已有带素材的持久音频轨时，该选项的 `onChanged` 为 `null`（不可勾）；`studio_sdk` 在同时存在持久音频与 `includeEmbeddedAudio == true` 时抛 `AUDIO_SOURCE_MODE_AMBIGUOUS`。勾上且没有持久音频轨时，导出在视频轨片段上把该素材探测到的内嵌音频流加入 `audioSegments`（见 `studio_sdk.dart` 导出路径约 2598–2632 行）。
- **`playTimeline` 只收集音频轨（同文件约 2243–2245 行）**：`playTimeline` 用 `.where((t) => t['kind'] == 'audio')` 收集轨道；没有对应的「把视频轨内嵌声音加入播放准备」的路径。因此，在工程没有持久音频轨、又勾上上述导出选项时，成片可以带上播放准备没有收集的视频内嵌声音——这是「成片有、预览无」。它不是导出克隆上的单独编辑，v4 的单独编辑清单也没有覆盖这个导出选项。
- **字幕区间编辑路径（字幕导出 v4 注意 A）**：`source` 锚定字幕在宿主被删后，现有字幕区间编辑路径会因宿主不存在抛 `REF_NOT_FOUND`（宿主不再覆盖其源窗口时抛 `ANCHOR_OUT_OF_RANGE`）；`clipLocal` 字幕在宿主消失且没有可重新绑定的宿主时，会拒绝整条命令。因此在导出克隆上删除指定付费片段时，若直接走现有 `applyCaptionIntervalEdit` 一类路径，可能整条删除被拒绝，而不是让锚定字幕留在原时刻。

---

## 3. 目标架构

### 3.1 原则：一份状态、一个合成器、两个出口

```
┌─────────────────────────────────────────────┐
│  工程/草稿时间线状态（单一事实来源）              │
│  clips · tracks · rate · transform · opacity │
│  transitions · grades · audio · captions…    │
│  + 同一个用户限幅选择                           │
└──────────────────────┬──────────────────────┘
                       │ 规范化时间线快照
                       ▼
┌─────────────────────────────────────────────────────────┐
│  节目合成器（唯一的合成与效果求值实现）                       │
│  画面：解码 → 变速映射 → 多轨叠加 → 变换/透明度 → 转场          │
│        → 滤镜/调色 → 工程字幕（静态+动效）→ 节目帧              │
│  声音：解码 → 变速映射 → 增益/淡化 → 总线混音                   │
│        →（用户选择打开时）limiter → 节目声音                  │
│  颜色空间 / 像素格式 / 透明度预乘：在这里定一次                  │
└───────────────┬───────────────────────────┬─────────────┘
                │ 播放头所在交付帧的节目帧      │ 同一帧率的节目帧序列
                │ + 对应节目声音              │ + 节目声音
                ▼                           ▼
      实时播放调度（监视器）            离线成片调度（导出）
      只显示该节目帧；                   只编码该节目帧序列；
      显示可以是它的等比缩小              编码之后才有编码量化
```

- **一个合成器**：所有效果（画面、转场、调色、字幕、音频）只在节目合成器里求值一次。监视器和导出都只消费它的输出。
- **快照来源（t474u、t476u；v5 按跨端 v4 审核）**：节目监视器读正在编辑的时间线；导出在开始时克隆一份时间线。后台导出的数据取自这份导出克隆，不取自正在编辑的工程；v3 这里写「后台导出只读这份导出克隆」，v4 按 t476u 改清楚：这只说明导出任务的取数来源，**不表示导出克隆不能被编辑**。导出克隆是一份独立的时间线数据副本，可以单独编辑，是合成器的输入来源之一，不是第二条合成路径。一次导出任务开始使用导出克隆时，固定这一次任务所用的克隆内容；任务进行期间再单独编辑，不改变这一次成片（3.9 第 1、6 条）。克隆没有被单独编辑时，它仍是导出开始时的快照，克隆上的效果必须与该快照在节目监视器上的效果一致；克隆被单独编辑后，成片按这一次任务固定下来的那一版内容算出，与编辑工程的监视器可以不同（3.9 第 6 条）。导出克隆的数据独立性和单独编辑见 3.9。
- **「同一个合成器」的含义（v3，按跨端 v2 审核意见 5）**：「同一个合成器」指**同一份合成代码和同一套效果求值**，不是预览和后台导出共用一个可变的引擎实例。预览（实时播放调度）和后台导出（离线成片调度）各自持有**独立的执行状态和解码状态**，互不占用对方的引擎，也不共享解码状态。`native/studio_media/README.md` 写明：「Per-engine concurrent operations return RESOURCE_BUSY, never share decode state.」如果实时播放和后台导出落在同一个引擎上，一边会挡住另一边，或者一方的解码位置影响另一方。因此两个出口要各用自己的执行和解码状态，运行同一份合成代码。这一点的实现方式待实现，也不发明接口。
- **两个出口**：实时播放调度和离线成片调度。二者可以在节奏、缓存、是否实时上不同（播放跟不上时可以不显示中间的交付帧），但**不能是两套效果实现**：播放显示的每一帧都必须是合成器为该交付帧算出的节目帧，导出编码的每一帧也是同一合成器为同一交付帧算出的节目帧。
- **禁止**：
  - 预览用 Flutter 的 `Opacity` / `Transform` 或 Flutter 字幕叠层再算效果；
  - 导出另写一套 FFmpeg filter 解释同一效果；
  - 预览另用 Flutter 排字、导出另用字幕文件（`subtitles=` / libass）烧录；
  - 主监视器只画预制示意、却让用户以为那就是时间线成片预览；
  - 导出走另一套「只有 trim」的语义却声称与预览一致。
- 示意层（LUT 对比、转场教学动画）若保留，必须标明为**资源挑选/教学预览**，不得替代节目监视器，也不得单独决定成片内容。

### 3.2 选定的「一个合成器」：以 native CPU 合成节点为像素起点

**选定：节目合成器的画面合成以 `native/studio_media` 里的 native CPU 合成节点（`render_opacity_frame` / `render_dissolve_frame` / `render_luma_wipe_frame`）为像素起点；时间线求值（哪一帧取哪个源、opacity、transform、dissolve 进度）沿用 `TimelineVideoGraph` 的采样。字幕、多轨、变速、滤镜、音频都要在这个合成器里补齐（见 3.3）。**

**两种终点（必须区分，2026-12-11）：**

1. **native 节点内部终点：** native CPU 合成节点在叠完源画面效果后写出的 SDR YUV420（BT.709 limited）。这是节点内部的颜色终点，发生在文件 LUT 和工程字幕之前。
2. **最终节目帧：** 文件 LUT 和字幕都画完之后，合成器内再写出的那一份 SDR YUV420（BT.709 limited）。监视器和 H.264 / ProRes / S1 WebM 导出都以这一份为输入。对照名用 `program-yuv420-before-first-encode`。LUT/字幕之后、转 YUV420 之前的 RGBA 只是诊断中间量（`program-rgba-before-first-encode`），**不是**最终节目帧。

**监视器显示：** 把最终节目帧经 native `preview_pixels`（`max_long_edge = 0`，不带 128 缩小）转成显示用 RGBA。因此监视器看到的是**色度抽样之后**的画面：字幕边缘与改前直接显示 RGBA 中间量时不同。这是为了两边落在同一份表示上，不是字幕画法变了，也不是预览外观不变。

**单独待对照（不随编码沿用一起结掉）：** `preview_pixels` 在 LUT 和字幕之前那一次 native 节点 YUV420→RGBA（合成器采样用的显示转换）仍须单独对照；不得因为最终节目帧已改为 YUV420 就把它写成已结清。不得把预览与导出写成已经一致。也不改 1.2 第 3 条。

这是设计选定，不是已有实现。**这个起点现在不是完整管线。**

理由：

1. 这个节点已经同时供给 Foundation 的静帧时间线预览（`sm_preview`）和导出编码（`sm_export`），源码注释写明「Same node feeds timeline preview and the actual encoder frame」。它是现有代码里唯一一条预览和导出已经走同一个像素函数的路径。
2. 它在合成内部固定了颜色处理：Rec.709 YUV420 → 全范围 RGB → 线性 Rec.709 预乘透明度叠在黑底上 → SDR YUV420。这符合「颜色空间、像素格式、透明度预乘在合成器内定一次」。
3. 预览的 128 上限发生在这个节点之后（`preview_pixels` 缩小并转 RGBA）。它的位置在合成之后，但缩小同时做了 YUV→RGBA 转换，是否带来额外颜色差异**尚未对照**，所以本稿**不写成已证明无差异的代理**。128 对产品监视器也太小，要改成合成后的等比缩小（见 3.4）。
4. filtergraph 是另一套把时间线编译成 FFmpeg 滤镜的实现，默认导出没有执行；它和 native 对同一 dissolve/LUT 是否像素一致仍无法判断。所以不选它作为合成器。

**为什么不把现有实现直接定为完整管线：**

| 现有实现 | 现在能做 | 现在不能做（必须补） |
| --- | --- | --- |
| `TimelineVideoGraph` + native CPU 节点（B↔Y） | 单视频轨、rate=1、不透明黑底；opacity（含关键帧）、transform2d、raster 调色、dissolve、luma wipe；静帧预览与导出同一节点 | 工程字幕（拒绝 `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`）；变速（拒绝 `RETIME_RENDER_NOT_IMPLEMENTED`）；多视频轨叠加（`tracks.single`，文件头写明不是完整多轨 RenderGraph）；非黑背景；预览显示最长边 128；只在 Linux CPU 切片；不在产品壳主路径 |
| filtergraph `executePlan` | 编译 setpts、lut3d、xfade、subtitles= 等 | 默认导出未执行；`subtitles=` 烧字幕文件；与 native 像素是否一致无法判断；监视器不走它 |
| 产品壳默认导出 X（trim/concat ± finisher） | 裁切拼接 | 不执行与监视器同一合成；不变速、不烧工程字幕 |
| 阶段 1 契约 + `SourceFrameAtPort` | 裁切 source 映射一致；监视器抽源帧 PNG | 只对齐裁切映射，不是合成 |

**filtergraph 和产品壳 FFmpeg 路径的去向：** 只有在同一时刻对照证明它的输出与节目合成器的节目帧画面一致之后，才能作为节目合成器的一个**后端**（例如某种编码或解码加速），由合成器统一调用；不能作为导出单独出画的另一条管线。在对照之前，默认导出不得改走 filtergraph 并声称一致。

**声音部分的起点（v3 选定：Dart 混音 `prepareAudioAsync` / `AudioBusGraph` / `mix48k`；按音频 v2 审核建议）：**

选定：**节目声音求值的起点，是 Foundation 的 `playTimeline` 和导出都调用的 `prepareAudioAsync`，以及它在 `packages/studio_media/lib/audio_pipeline.dart` 里使用的 Dart `AudioBusGraph` / `mix48k` 混音。** Pulse 只播放这条混音已经混好的 PCM，是 Linux 播放出口，不选它作为共用求值。filtergraph 的 `volume` / `afade` 是另一套 FFmpeg 滤镜实现，也不选它作为共用求值。

理由：源码核对显示，Foundation 的播放准备和导出在混音这一步已经调用同一个准备函数和同一段 Dart 混音代码（2.7「音频」），它是现有代码里唯一一条播放和导出已经共用的混音实现。

**这个起点现在不是完整的节目声音求值。** 按 2.7 的源码核对：

- 片段增益和淡化没有进入混音：片段配方不带片段增益或淡化，`_prepareAudio` 调用 `mix48k` 时不传片段增益；
- 已持久化的音量关键帧包络也没有进入混音（v4，按音频 v3 审核）：`officialClipGain` 的静态 `gainDb` 和音量关键帧 `GainEnvelope`（`hold` / `linear`）都没有传给这条混音，`_prepareAudio` 没有调用能带上它们的 `compileOfficialMixInputs`（2.9）；
- 混音按片段顺序写入，重叠片段会被 `AUDIO_SEGMENT_RANGE` 拒绝，不能当作重叠音轨已经混在一起；
- 单次准备上限 120 秒、立体声（`AUDIO_EXPORT_DURATION_LIMIT`）；
- 片段数上限 128（`AUDIO_SEGMENT_LIMIT`）（v4，按音频 v3 审核列入补齐）；
- 没有 limiter，只在峰值大于 1 时给 `CLIPPING_RISK` 警告；
- 不在产品壳主路径上：产品壳中心监视器是示意图，默认导出是裁切拼接。

这些都要在节目合成器内的同一个音频求值里补齐。**同一个音频求值要施加 `officialClipGain` 的静态增益和音量关键帧包络**（v4，按音频 v3 审核）；片段数上限 128 也要去掉或放宽，未做到前诚实失败，失败不算完成。**补齐之前，不能把这条 Dart 混音写成已经是完整的共用节目声音。** 选定起点也不是其他 bot 已同意这个起点。

**明确不选：**

- 「一份状态、一套语义、两条消费者」（v1 3.1）。
- 只改导出去「迎合」示意叠字/示意 LUT（会把占位「Studio Title」烧进成片——已被字幕 v6 否决）。
- 只把 B 留在 FoundationApp、产品壳继续示意。
- 未提交阶段 2 的做法：监视器用 Flutter `Opacity` / `Transform.scale`，导出用 FFmpeg `scale` / `colorchannelmixer`（见 3.6）。
- 未补齐前宣称像素级一致或标真机/商店通过。

### 3.3 节目合成器要覆盖的效果，以及要从起点补的能力

节目合成器对一个交付帧 `n`（帧率 = 工程 `frameRate`，交付帧网格）产出一张节目帧；对一个采样区间产出一段节目声音。下面每一项都写明起点现状和要补的能力。凡写「待实现」，就是共享分支现在没有这条能力。

| 效果 | 起点现状（`c3bf3bab` 只读） | 节目合成器要补的能力 |
| --- | --- | --- |
| 剪辑落点画面 | `TimelineVideoGraph` 精确有理数源映射；native 解码 | 接入产品壳监视器和默认导出，二者都取合成器的节目帧 |
| 变速 | graph 拒 `RETIME_RENDER_NOT_IMPLEMENTED`；filtergraph 有 setpts 但不是同一实现 | 在合成器里按 `timeMap`（及将来的速度曲线）把交付帧映射到源时间，画面和声音用同一映射；待实现 |
| 多轨叠加 | 单视频轨 | 多条视频轨按轨道顺序和混合模式在同一画布上叠加；合成规则由本方案补全；待实现 |
| 变换 | native transform2d，Dart 编译逐帧 schedule | 保留；关键帧逐帧值在合成器里取，预览和导出用同一逐帧值 |
| 透明度与关键帧 | native 线性预乘透明度叠黑底；`opacityFramesQ16` | 保留；变化中的关键帧必须同时出现在预览帧和成片，不能一边显示一边拒绝 |
| 转场 | native dissolve、luma wipe（最多 2 个解码源） | 转场进度由合成器按交付帧算，画进节目帧；监视器不得漏画；其他转场类型待实现 |
| 滤镜 / 调色 | native raster（exposure/contrast/saturation 等） | 时间线绑定的 LUT/调色在合成器里作用；filtergraph `lut3d` 只有对照一致后才可作后端 |
| 字幕（静态 + 动效） | graph 拒字幕；native 无文字绘制 | 在合成器里按**交付帧 `n` 命中**的工程字幕条目绘制，采样时间只由交付帧决定，按工程画布全尺寸排字，见 3.5；待实现 |
| 音频增益 / 淡化 / 音量关键帧 | 起点：Foundation 播放准备和导出共用的 Dart 混音 `prepareAudioAsync` / `AudioBusGraph` / `mix48k`；片段增益和淡化未进入，已持久化的 `officialClipGain` 静态增益和音量关键帧包络未进入，重叠片段拒绝，单次 120 秒，片段数上限 128（`AUDIO_SEGMENT_LIMIT`），不在产品壳主路径 | 在这条 Dart 混音上补齐：片段增益和淡化进入混音；同一个音频求值施加 `officialClipGain` 的静态增益和音量关键帧包络（`GainEnvelope`，`hold` / `linear`）；重叠片段能混在一起；去掉单次 120 秒的限制；去掉或放宽片段数上限 128，未做到前诚实失败，失败不算完成；节目声音由同一个音频求值产出，预览播放和导出编码都用这一份；待实现 |
| limiter | 起点 Dart 混音没有 limiter；limiter 不在默认导出 | 由同一个用户选择决定是否进入节目声音，默认关闭；用户打开时在同一个音频求值里施加，预览和导出都用这一份结果，见 4.8 |
| 背景 | 只接受不透明黑 | 非黑背景待实现；未实现前诚实拒绝 |

**字幕绘制的候选底层：** `studio_text_shaper` 的 `studio_ot_shape`（FreeType / HarfBuzz / FriBidi 排字）有 Linux 原生和 Web wasm 两种构建，字形来源可以共用；但把它排出的字形合进 native 节目帧、以及在各端可用，都是**待实现**，本稿不写成已有接口。**候选底层保持候选**，不能写成已经能画字幕。无论最终用哪一个底层，排字、字形绘制和缺字体替代都只能在节目合成器内做一次，两个出口共用（3.5 第 10 条）。

### 3.4 合成之后的输出：代理与编码

1. **节目帧**：合成器输出的全尺寸帧，分辨率 = 工程画布，颜色空间、像素格式、透明度预乘已定。
2. **监视器显示**：只能显示节目帧本身，或它的**等比缩小**。缩小发生在合成之后，使用同一次颜色定义。不能在缩小阶段另做缩放锚点、透明度或颜色解释。现在的 128 上限在合成之后发生，但尺寸太小，且缩小同时做了 YUV→RGBA 转换，是否引入额外颜色差异**尚未对照**；在此之前**不写成已证明无差异的代理**。
3. **导出编码**：只能编码节目帧序列。编码器量化发生在合成之后。
4. **验证取帧**：对照用的「预览帧」必须取自合成器输出的节目帧（或其合成后等比缩小），不能取监视器控件另画的一层，也不能取 Flutter 叠层之后的截图。
5. **字幕与缩小的先后**：字幕的排字、换行和 `CaptionCanvas` 按工程画布的全尺寸计算，并在合成器里画进全尺寸节目帧；监视器的等比缩小发生在这之后（3.5 第 9 条）。

### 3.5 字幕在节目合成器里绘制（沿用 v6 采样语义）

1. **条目**：按**交付帧 `n` 命中**的**工程字幕条目**绘制；条目边界按精确有理数比较：`caption.start ≤ frameTime(n) < caption.end`（v4，见第 13 条）；包括静态字幕和带动效的字幕。
2. **采样时间只由交付帧决定（v3，按字幕导出 v2 审核意见 4）**：
   - 字幕命中和 `CaptionMotionSampler` 的 `t` 只由交付帧 `n` 决定。**`t` 取该交付帧的起始时刻 `frameTime(n)`**：`packages/studio_document/lib/time.dart` 中 `Q frameTime(BigInt frame) => Q(frame * BigInt.from(d), BigInt.from(n));`，即 `t = frameTime(n) = n · d / n_fps` 秒（`n_fps/d` 为工程 `frameRate`），是精确有理数。30000/1001 这类帧率下，`t` 一般不是整数微秒。
   - **取整规则（只定一种）：`tUs` = 把 `t` 换算成微秒后，按 `Rounding.tiesToEven` 取整得到的整数微秒**，即把精确值 `t × 1_000_000` 按 `time.dart` 的 `Rounding.tiesToEven` 取整（实现上可用与 `sampleIndex` 相同的 `_round` 取整方式）：恰好在半微秒时取偶数微秒。不另设 floor 或 ceil 规则。
   - 命中：按精确有理数比较 `caption.start ≤ frameTime(n) < caption.end`（v4，见第 13 条；v3 这里写 `caption.startUs ≤ tUs < caption.endUs`）。区间左闭右开，边界时刻属于从该时刻开始的条目。
   - 采样：`localTimeUs` 取精确有理数 `frameTime(n) − caption.start` 换算成微秒后按同一 `Rounding.tiesToEven` 取整（v4；字幕导出 v4 补充 C 同意这一处：只对有理数差取整一次，避免把交付帧和条目起点各自取整再相减时两次取整误差叠加）。**条目时长的微秒值（v5，按字幕导出 v4 补充 D 展开）**：`captionDurationUs` = 精确有理数 `caption.end − caption.start` 换算成微秒后按同一 `Rounding.tiesToEven` 取整，作为 `CaptionMotionSampler.sample` 的 `captionDurationUs`。这只是把 v4 已写的「条目时长同理」展开成式子，不改规则。`CaptionMotionSampler` 内部再把 `localTimeUs` 向零截断到整数毫秒（独立克隆 `caption_motion.dart`：`final tMs = localTimeUs <= 0 ? 0 : localTimeUs ~/ 1000;`）。这是同一个采样器内部的毫秒网格，两个出口都经过同一个 `CaptionMotionSampler`，所以这一步不会让两个出口不同；本稿不改它。
   - **播放头只用来选择显示哪一个交付帧**：播放头时间 `p` 落在 `[frameTime(k), frameTime(k+1))` 时，监视器显示交付帧 `k`，也就是 `k = frameIndex(p, Rounding.floor)`。字幕的 `t` 取这个交付帧的 `frameTime(k)`。**不用播放头的连续时间另采样字幕。** `TimelineVideoGraph.sampleFrame` 的注释也是「A presentation sample, phased to the same delivery frame as the encoder.」，并用 `Rounding.floor` 把呈现采样对齐到交付帧。播放跟不上而不显示中间交付帧时，显示的仍是某个交付帧的节目帧，字幕仍按那个交付帧采样。
   - 导出按同一交付帧序号 `n` 取同一 `tUs`。这样两个出口的字幕条目边界和动效相位只由交付帧决定。
3. **采样器**：沿用字幕 v6 的同一 `CaptionMotionSampler`：`localTimeUs` 按第 2 条、第 13 条由精确有理数 `frameTime(n) − caption.start` 换算成微秒后按 `tiesToEven` 取整，输出整条字幕的透明度、缩放、位移、旋转和逐字/逐词单元状态。静态字幕是三类动效都为 none 时的采样结果。`CaptionMotionSampler` 目前只在独立克隆，合入策略另审。
4. **绘制位置**：字幕字形由合成器在节目帧上合成，位于画面、转场、调色之后。监视器显示的是已经带字幕的节目帧；导出编码的是同一批带字幕的节目帧。
5. **禁止**：预览另用 Flutter（`LiveCaptionOverlay` 等）排字；导出另用字幕文件 `subtitles=` / libass 烧录。两者字形、换行、位置、动效相位都可能分开解释。
6. **「Studio Title」和样式预设名**不是工程字幕条目，不能画进节目帧，不能烧进成片，也不能当作一致证据。
7. **侧车** SRT / VTT / ASS 不替代成片内字幕。
8. **阶段 C** 只生成动效 ASS 文本（`be7f725d`），不能当作预览和导出已经共用字幕合成。它生成的 ASS 可以作为侧车或校验材料，不作为节目合成器的字幕绘制。
9. **数据层前提**：产品壳草稿目前不含正式 `captions`（见 3.7）。条目未进入草稿前，字幕在产品壳主路径上仍是缺口。
10. **排字画布按工程画布全尺寸（v3，按字幕导出 v2 审核意见 5）**：字幕的排字、换行和传给 `CaptionMotionSampler` 的 `CaptionCanvas` 都按**工程画布的全尺寸**计算，在合成器里画进全尺寸节目帧。`CaptionCanvas` 的 `widthPx`、`heightPx`、`captionHeightPx` 取工程画布全尺寸下的值，滑入距离等依赖 `captionHeightPx` 的位移也按这个画布算。监视器的等比缩小发生在这之后（3.4 第 5 条），**不能用监视器的显示尺寸重新排字、重新换行或重新采样**。
11. **排字、字形绘制和缺字体替代在合成器内做一次（v3，按字幕导出 v2 审核意见 6）**：排字、字形绘制和缺字体时的替代都在节目合成器内做一次，结果画进节目帧，两个出口共用。不能预览用一种字形绘制（例如 SDF/MSDF）、导出用另一种光栅化。缺字体时的替代沿用 v6 的做法：`AssFontLayoutPolicy` 和 `ASS_LAYOUT_MAY_CHANGE` 告警；替代之后的字形和换行同样进入两个出口。`studio_text_shaper` 等候选底层保持候选（3.3）。某一端没有这条绘制能力时诚实失败，失败不是完成。
12. **与字幕 v6 的关系（v3 记录字幕导出的确认）**：字幕导出在 v2 再审意见 3 中确认了「字幕在合成器内绘制」的收紧。继续有效的是 v6 的条目、同一 `CaptionMotionSampler`、静态字幕、占位字、侧车和开关裁定；被取代的只有 v6 写绘制位置的几句（文首已列）。v6 正文尚未改写，改写之前以本方案的合成器内绘制为准。本稿不改字幕 v6 正文。
13. **条目边界按精确有理数比较（v4，按字幕导出 v3 审核意见 7；v5 按字幕导出 v4 注意 B、补充 D 改写）**：
   - 工程字幕条目的时间在 `packages/studio_document/lib/caption.dart` 里存为精确有理数秒：`timelineRange` 的 `start` 和 `duration` 都是 `Q`（2.9）。下文 `caption.start`、`caption.end` 指条目在时间线上的有理数起止，`caption.end = caption.start + duration`。
   - **选定：条目边界按精确有理数与 `frameTime(n)` 比较，即交付帧 `n` 命中条目当且仅当 `caption.start ≤ frameTime(n) < caption.end`。** 不用把有理数起止换成整数微秒，所以**不为条目边界引入第二种取整规则**。
   - 动效采样仍用第 2 条已定的唯一取整：`tUs` = `frameTime(n)` 换算成微秒后按 `Rounding.tiesToEven` 取整。`localTimeUs` 取精确有理数 `frameTime(n) − caption.start` 换算成微秒后按同一 `Rounding.tiesToEven` 取整。**条目时长的微秒值**：`captionDurationUs` = 精确有理数 `caption.end − caption.start` 换算成微秒后按同一 `Rounding.tiesToEven` 取整，作为 `CaptionMotionSampler.sample` 的 `captionDurationUs`（v5，按字幕导出 v4 补充 D）。这仍是同一种取整，只是作用在有理数差上。
   - 命中与采样之间的边界一致性（v5，按字幕导出 v4 注意 B）：对命中的交付帧，`frameTime(n) ≥ caption.start`，精确有理数差不为负；`tiesToEven` 对非负值取整也不会得到负值，所以命中路径上的 `localTimeUs` 不为负。采样器里 `localTimeUs <= 0 ? 0` 只是兜底，不是「负值只可能来自取整」。交付帧正好落在 `caption.end` 时不命中该条目。
   - 这只影响合成器内部怎样判定边界。两个出口消费同一张节目帧，所以不会让预览和导出分开。S4 实现按这一条做（6.7）。

### 3.6 明确否定未提交阶段 2 的分叉

实现工作区 `/workspace/studio-preview-export-consistency-impl` 在阶段 1 提交 `76da0a2e` 之后有未提交的阶段 2 改动（4 个文件）。本稿只读核对，没有改动它。以下分叉**都不算一致**，不继续，不合入：

| 分叉 | 预览 | 导出 | 为什么不算一致 |
| --- | --- | --- | --- |
| 缩放 | Flutter `Transform.scale` 绕中心缩放，留在原显示框 | FFmpeg `scale=iw*$s:ih*$s`，改变画面尺寸，没有放回原画布 | 同一语义被两套实现各自解释，画面尺寸和锚点不同 |
| 透明度 | Flutter `Opacity` 套在抽出的 PNG 上 | FFmpeg `format=rgba,colorchannelmixer=aa=$a` | 透明度与背景的合成、像素格式各自解释 |
| 变化中的透明度/缩放关键帧 | 监视器继续显示 | 拒绝 `KEYFRAME_SCHEDULE_EXPORT_NOT_IMPLEMENTED` | 预览有、成片无；拒绝不是完成 |
| 转场 | 契约算出 `dissolveMix` / `secondary`，监视器没有使用 | 有 dissolve 时走 filtergraph 计划 | 成片有、预览无 |

v2、v3 的要求：这些效果都只能由节目合成器算出并画进节目帧，监视器显示这一帧，导出编码这一帧。

### 3.7 数据层接通（预览/导出一致的前提缺口）

产品壳草稿 `toProjectJson` / `restoreProjectJson` **当前不含**正式 `captions`（字幕 v6 已写明）。在工程字幕条目进入产品壳草稿并与动效一起保存、打开、撤销之前：

- 监视器**不能**用占位文字冒充「已与导出一致」；
- 导出**不能**把占位文字当字幕烧进成片；
- 「静态字幕 / 字幕动效」在产品壳主路径上仍标为**接通前缺口**（与 v6 一致）。

画面类效果则已有 `clips` / `tracks` / keyframes / prefabs 等会话字段，但仍需映射进节目合成器的规范化快照，而不是只驱动示意控件。

### 3.8 六端落点

共享合成器指 3.2 选定的节目合成器：同一份合成代码（native CPU 合成节点及其待补的字幕、多轨、变速、音频能力）在各端运行。各端只能有两种结果：**运行同一个合成器**，或**诚实失败**。诚实失败要明确告诉用户该端暂不能保证预览与导出一致，并且失败不等于完成。不能用另一套近似合成（例如该端自己的 Flutter 叠层或浏览器滤镜）冒充一致。

| 平台 | 共享合成器落点 | 现状 | 不能运行时 |
| --- | --- | --- | --- |
| Linux | native `studio_media` CPU 合成节点（桌面共享库） | 起点所在平台；README 写明是 CPU-only Linux 切片，不是完整 RenderGraph | — |
| Windows | 同一 native 合成代码编译为 Windows 库 | 未核对到 Windows 构建；待实现/待验证 | 诚实失败 |
| macOS | 同一 native 合成代码编译为 macOS 库 | 未核对到 macOS 构建；待实现/待验证 | 诚实失败 |
| Android | 同一 native 合成代码编译为 Android 库 | 未核对到 Android 构建；待实现/待验证 | 诚实失败 |
| iOS | 同一 native 合成代码编译进 iOS 应用 | 未核对到 iOS 构建；待实现/待验证 | 诚实失败 |
| Web | 同一 native 合成代码的 wasm 构建 | 2026-12-11（续 5）：条件导出拆掉 Web 上的 `dart:ffi`（`studio_media`/`atomic_file`；默认 IO，`js_interop`→stub）；compositor 不进 `studio_sdk` 桶。`flutter build web` 已通过；Chrome 加载 Flutter Web 且 wasm compositor bound。**仍缺：** 完整 UI 导入→监视器→导出像素对照未自动化；多轨 wasm 导出仍拒绝。对照基线：`f528dfa1` 能编 Web，失败由 wasm 接线引入。不得标 Web 通过或宣称预览与导出一致 | 诚实失败 |

- 解码和编码可以按端不同（平台解码器、编码器），但它们只能在合成**之前**提供源帧、在合成**之后**编码节目帧，不能参与效果求值。
- **Linux 上的对照不能写成六端已经一致。** 每一端都要在该端比较同一时刻的节目帧与成片抽帧，才算该端一致。

---

### 3.9 导出克隆时间线与快照来源（用户 t474u、t476u）

用户 2026-12-08 18:13 Asia/Shanghai（t474u）原文：「导出可以通过clone时间线，这样就可以后台导出了，同时假如有需要付费的时间线资源也可以在导出时间线删除而不会到编辑工程」。

用户 2026-12-10 11:33 Asia/Shanghai（t476u）原文：「核心在于clone时间线的数据独立性，需要可以单独编辑」。

1. **导出开始时克隆一份时间线。** 后台导出的数据取自这份「导出克隆」，不取自正在继续编辑的工程。
   - **「只读」的含义（v4，按 t476u）**：v3 这里写「后台导出只读这份『导出克隆』」。这句话只说明**导出任务从哪里取数据**：从导出克隆取，不从正在编辑的工程取。**它不表示这份导出克隆不能被编辑。**
   - **核心是导出克隆时间线的数据独立性（t476u）。** 导出克隆是一份**独立的时间线数据副本**，不是编辑工程时间线的引用、视图，也不是与编辑工程共用的可变存储。
   - **导出克隆可以单独编辑（t476u）。** 对导出克隆的编辑只改这份克隆，不改编辑工程。导出克隆生成之后，对编辑工程的编辑也不改这份克隆。
   - 因此：
     - 导出期间继续编辑工程，不会改变这一次导出所用的这份克隆；
     - 对导出克隆的编辑，也不会写回编辑工程。
   - **一次导出任务内部固定克隆内容（v5，按跨端 v4 审核）**：上面说的「导出克隆可以单独编辑」仍然成立，也不要求克隆生成后永远不能再改。要补的是一次导出任务内部的内容固定：
     - 一次导出任务开始使用导出克隆时，固定这一次任务所用的克隆内容。
     - 这次任务进行期间，再对导出克隆做单独编辑，不改变这一次任务正在生成的成片。
     - 这些后来的单独编辑可以留给之后的导出任务。若要让它们进入成片，应作为另一次导出，而不是改正在进行的这一次。
     - 单独编辑清单列出的，是这一次任务固定下来的那一版克隆相对导出开始时快照的差异（见第 5、6 条）。
2. **克隆是导出开始时编辑时间线的快照。** 快照要固定导出开始那一刻的时间线语义，包括片段、轨道、速率、变换、透明度与关键帧、转场、滤镜/调色、音量/淡化、工程字幕条目与动效，以及同一个用户限幅选择。v3 按 v2 审核意见补写快照还要固定的内容：
   - **媒体版本（跨端 v2 审核意见 4）**：快照要固定导出开始时各片段引用的**媒体版本**，包括 `sourceVersion` 这类版本，以及该版本对应的媒体内容（例如素材记录的内容哈希所指向的内容）。导出期间替换源文件或素材版本，**不得改变这一次导出**解出的画面和声音。只复制时间线字段、不固定媒体版本的克隆，不能算已经隔离了编辑期间的变化。
   - **字幕与字体（字幕导出 v2 审核意见 7）**：快照要固定导出开始时的**工程字幕条目、按条目动效**（例如 `professional.captionMotion.byCaptionId`），以及**当时用于字幕绘制的字体和字体替代策略**（v6 的 `AssFontLayoutPolicy` 及缺字体替代）。之后替换字体或改变字体替代策略，**不得改变这一次导出**里的字形和换行。付费字体若属于用户或既有规则指定的付费资源，只在导出克隆上处理，并列入删除说明；本稿不判定哪些字体需要付费。
   - **限幅选择（音频 v2 审核分条 §3.9）**：同一个用户限幅选择随导出开始时的快照固定。导出期间在编辑工程里改变限幅选择，不能改变这一次导出是否限幅。
   - **片段增益与音量关键帧包络（v4，按音频 v3 审核）**：导出开始时的快照和由它生成的导出克隆，都要固定导出开始时各音频片段 `officialClipGain` 的**静态增益**（没有音量关键帧时的静态 `gainDb`）和**音量关键帧包络**（有音量关键帧时的 `GainEnvelope`，各点插值为 `hold` 或 `linear`）。导出克隆生成之后，在编辑工程里改音量或音量关键帧，不改变这份克隆里固定的增益和包络；如果在导出克隆上单独编辑这份增益或包络，只改这份克隆。
3. **克隆不是第二条合成路径。** 导出克隆只是节目合成器的输入来源之一。节目监视器读编辑时间线，离线成片调度读导出克隆，两边都交给**同一个节目合成器**出帧出声。「同一个节目合成器」指同一份合成代码和同一套效果求值，不指同一个可变引擎；预览和后台导出各自持有独立的执行状态和解码状态（见第 8 条、3.1）。导出克隆没有被单独编辑时，它仍是导出开始时那份快照，克隆上的效果必须与该快照在节目监视器上的效果一致。两边用的是同一份合成代码和同一套效果求值，克隆的数据独立不等于另有一套合成。
4. **导出克隆上的单独编辑，包括删除指定付费资源（v4，按 t476u）。** 导出克隆可以单独编辑。如果需要去掉付费的时间线资源，只在导出用的克隆上删除，不删除、不改动编辑工程。**在导出克隆上删除指定的付费资源，是对导出克隆单独编辑的一种，不是导出克隆上唯一允许的编辑。** 用户没有列出导出克隆上还能做哪些编辑，本稿**不限定编辑种类**，也不发明付费资源的判定规则。
5. **导出克隆上的单独编辑是用户允许的、只发生在导出克隆上的差异（v4，按 t476u）。** 它有下列限制：
   - 不能扩大成其他效果不一致的理由，也不能扩大成预览和导出两边各自算效果的理由。导出克隆上的单独编辑只改变这份克隆的内容；同一个节目合成器仍按这一次导出任务开始使用导出克隆时固定下来的那一版内容算出成片。除了导出克隆上已列出的单独编辑，其余效果仍须与导出开始时的快照一致。
   - 在导出克隆上单独编辑了什么要能说明。导出结果要能列出本次在导出克隆上做的单独编辑，包括删除了哪些资源；不能静默删掉或改动别的内容。
   - **单独编辑清单要让用户看到（v3 删除清单的要求，v4 按 t476u 扩展到导出克隆上的单独编辑；v5 按跨端 v4 审核）**：这份清单（v3 称删除清单）要在**导出结果或任务条**上让用户看到，使用户知道这次成片和导出开始时监视器上的画面、声音有哪些已说明的差异。不能只记在内部日志里。**清单列出的内容**，是这一次导出任务开始使用导出克隆时固定下来的那一版克隆，相对导出开始时快照的差异；任务进行期间又发生、但没有进入这一次固定内容的单独编辑，不进这一次清单，留给之后的导出。
   - **删除后其余内容的时间位置：留空，不前移（v3，按跨端 v2 审核意见 6）。** 在导出克隆上删除指定的付费片段后，被删片段原来占用的时间区间**留空**：该区间内只去掉被删的这段内容；同一时刻其他轨道上未删除的画面照常合成，没有其他画面时按合成器的背景规则呈现；同一时刻未删除的声音照常混音。后面和其他轨道上的内容**不前移**。这样同一时刻的其余画面和声音不变，成片的时长也不因这次删除而改变。
     - **留空、不前移已由四份 v3 审核确认（v4）。** 用户 t474u 没有规定留空还是前移；v3 把它写为本方案的选择、待再审确认。v3 的四份审核都同意这个选择：美术设计「我确认这个选择」，跨端「同意留空、不前移这一选择」，音频「从声音看……我同意这个选择」，字幕导出「字幕这边确认留空、不前移」。
     - **锚定在被删片段上的字幕（v4，按字幕导出 v3 审核意见 6；v5 按字幕导出 v4 注意 A；v6 按字幕导出 v5 审核第 8 条说准时间基准）**：工程字幕条目可以锚定到片段（`CaptionCue` 的 `anchorKind` 可为 `clipLocal` 或 `source`，并带 `anchorClipId`）。在导出克隆上删除指定的付费片段后，锚定在该片段上、但本身不是指定付费资源的字幕，**不能跟着被静默删掉，也不能前移**，要**留在原来的时间线时刻**。`caption.dart` 的文件头注释写明 `clipLocal` 的新条目在 `MoveClips` 时跟随宿主片段；对导出克隆上的这种删除，不能沿用跟随宿主的做法把这类字幕带走。**实现注意（不改变设计结论）**：不要直接走现有的字幕区间编辑路径（例如 `applyCaptionIntervalEdit`）。`source` 锚定字幕在宿主被删后会因宿主不存在抛 `REF_NOT_FOUND`（宿主不再覆盖其源窗口时抛 `ANCHOR_OUT_OF_RANGE`）；`clipLocal` 字幕在宿主消失且没有可重新绑定的宿主时，会拒绝整条命令。这样删除可能直接失败，而不是让字幕留在原时刻。实现导出克隆上的这种删除时，这类字幕保留这次删除之前、导出克隆上这条字幕当时的 `timelineRange`，留在原时刻；如果这次删除发生在某次导出任务开始使用克隆之后，这一次成片仍用任务开始时固定的那一版（2.10；v6 按字幕导出 v5 审核第 8 条说准）。
     - 若以后改成前移：前移会改变同一时刻的其余画面和声音，这种时间结构变化必须列入删除说明，并且前移不能扩大到未指定的资源。
     - 留空期间背景如何呈现，沿用合成器的背景规则；非黑背景仍是 3.3 所列的缺口，未实现前诚实拒绝。
   - 删除范围以用户或既有规则指定的付费资源为限。哪些资源算需要付费、由谁决定删除，用户没有规定，**本次不擅自补全判定规则或清单**。没有指定时，不删除。
6. **一致的对照按导出克隆是否被单独编辑分开写（v4，按 t476u；v5 按跨端 v4 审核写清任务内固定）：**
   - **这一次导出的成片**，由同一个节目合成器根据**这一次导出任务开始使用导出克隆时固定下来的那一版内容**算出。v4 写的「导出克隆在被这次导出使用时的内容」，在 v5 明确为：任务开始使用克隆时固定；任务进行期间再单独编辑这份克隆，不改变这一次成片。
   - **编辑工程的节目监视器**显示**编辑工程**。
   - **导出克隆被单独编辑过时**：成片和编辑工程的监视器可以不同。这种差异是用户允许的、只发生在导出克隆上的差异，必须能列出（第 5 条的单独编辑清单：固定版相对导出开始时快照的差异），不能写回编辑工程，也不能扩大成预览和导出两边各自算效果的理由。
   - **导出克隆没有被单独编辑时**：它仍是导出开始时的快照。验证「同一时刻」时，成片抽帧对照的是导出开始时那份快照对应的节目帧，成片必须与该快照在节目监视器上的效果一致。
   - 克隆被单独编辑过时，对照时要把已列出的单独编辑（包括删除的指定付费资源）排除在外；没有列出的差异仍算不一致。
7. **后台导出期间的监视器，以及单独编辑导出克隆时的标明（v3，按美术设计 v2 审核的建议；v5 按美术设计 v4 注意；v6 按美术设计 v5 注意）**：后台导出进行期间，节目监视器仍显示**正在编辑的工程**当前状态对应的节目帧，**不能标成这次导出的成片预览**。导出开始时的快照、导出克隆上已说明的单独编辑（包括删除），以及这次导出的单独编辑清单，要和编辑工程的监视器画面区分开，避免用户把正在编辑的画面当成这次导出的成片。若要查看这次导出的成片，应以导出结果为准。**单独编辑导出克隆时（用户 t561u 改写）**：用户 2026-12-11（t561u）说：「导出克隆不用给用户单独编辑，只是代码逻辑层的编辑」。因此不再要求用户能打开导出克隆来单独编辑，也不再要求一个给用户单独编辑导出克隆的界面。对导出克隆的单独编辑只发生在代码逻辑层：编辑只改这份克隆，不改编辑工程；导出克隆生成之后，对编辑工程的编辑也不改这份克隆。数据独立性和任务内固定仍然成立。代码逻辑层改了什么，仍由单独编辑清单在导出结果或任务条上让用户看到（第 5 条）。后台导出期间，节目监视器仍显示正在编辑的工程，不能标成这次导出的成片预览。这一处改写待其他 bot 再审。
8. **预览与后台导出的执行状态隔离（v3，按跨端 v2 审核意见 5）**：预览和后台导出使用同一份合成代码和同一套效果求值，但**各自持有独立的执行状态和解码状态**，互不占用对方的引擎，也不共享解码状态。`native/studio_media/README.md` 写明：同一引擎上的并发操作返回 `RESOURCE_BUSY`，不共享解码状态。后台导出不能因为占用监视器的引擎而让预览失败，预览也不能让后台导出失败；一方的解码位置不能影响另一方。如何为两个出口分配独立的执行和解码状态，**待实现**，本稿不发明接口。
9. **现状：** 本稿没有核对产品里是否已有「导出时克隆时间线」的实现，也不发明接口。导出克隆的实现方式、导出克隆作为独立数据副本的保存方式、在导出克隆上单独编辑的方式、一次导出任务开始使用克隆时固定内容的方式、快照固定方式（含媒体版本、字幕条目、字体与字体替代策略、限幅选择、`officialClipGain` 的静态增益与音量关键帧包络）、单独编辑清单的记录与展示方式、留空的呈现方式、锚定字幕留在原时刻且不直接走会拒绝删除的现有字幕区间编辑路径的方式、在导出克隆上做代码逻辑层单独编辑的方式（用户 t561u：不给用户单独编辑入口）、执行与解码状态的隔离方式都**待实现**，并且要等其他 bot 再审并同意 v6 之后才进入编码。

```
编辑时间线（正在编辑的工程）
   │ 监视器读取当前编辑状态
   │
   │ 导出开始时克隆 ──────────────► 导出克隆（独立的时间线数据副本，
   │   此后两边的编辑互不影响          │ 不是引用/视图/共享可变存储；
   │                                 │ 生成时 = 导出开始时的快照：
   │                                 │ 时间线语义 + 媒体版本 + 字幕条目/
   │                                 │ 动效 + 字体与替代策略 + 限幅选择
   │                                 │ + 片段增益与音量关键帧包络）
   │                                 │ 可以单独编辑（删除指定付费资源
   │                                 │ 是其中一种，不限定编辑种类）
   │                                 │ （删除指定付费片段后留空，不前移；
   │                                 │  已由四份 v3 审核确认）
   │                                 │ 对克隆的编辑不写回编辑工程
   │                                 │ 后台导出的数据取自这里
   │                                 │ 一次导出任务开始使用时固定
   │                                 │ 该次所用内容；进行中再编辑
   │                                 │ 不改变这一次成片（v5）
   ▼                                 ▼
实时播放调度                   离线成片调度
（独立执行/解码状态）           （独立执行/解码状态）
   │                                 │
   └────────► 同一份合成代码 ◄───────┘
              同一套效果求值
              出节目帧 / 节目声音
```

---

### 3.10 分辨率、帧率、码率等参数对齐竞品（用户 t538u；本补充待其他 bot 审）

用户 t538u：「分辨率、帧率、码率等参数这一块对齐我们的竞品即可，播放器、时间线、导出、代理文件、工程」。目标仍是对齐剪映和 Adobe，技术基座必须对齐，并且可以支持扩展（t513u）。用户 t542u：「我希望你可以一起做了」。参数对齐和 S1 同一批推进，见 6.4。本条是 v6 已同意正文之外的设计补充。v6 的四份同意不覆盖本条。其他 bot 同意本补充之前，不改代理文件的 128 上限、节目帧路径的 2048 上限和导出预设。不推送，不合入 `feat/studio-foundation-20261125`，不合 main。**不得宣称预览与导出已经一致。**

相对上一处决定：t536u 之后曾把代理 `rgba128-pts-v1` 留在长边 128。用户这次把代理文件列入要对齐的范围，所以代理文件的分辨率不再以长边 128 为产品目标。

竞品公开说明（二手教程与 Adobe 帮助、Adobe 指南，不写成已在竞品软件里逐项实测）：

- 剪映电脑版导出分辨率常见 720P（1280×720）、1080P（1920×1080）、2K（2560×1440）、4K（3840×2160）。[剪映电脑版导出参数](https://www.bilibili.com/opus/1182216664845910034)
- 剪映导出帧率可选 24、25、30、50、60 fps。[剪映专业版导出的分辨率、码率、编码和帧率](https://m.chuangshi.qq.com/read/52718065/12)
- 剪映码率档位为更低、推荐、更高、自定义。同一教材写 SDR 下更低约 6 Mbit/s、推荐约 16 Mbit/s、更高约 25 Mbit/s；HDR 下更低约 10、推荐约 20、更高约 30 Mbit/s。这是教材转述，不是实测。
- 剪映专业版草稿设置可自定义画布宽高；草稿帧率从可选值里选，不能任意填。[剪映草稿分辨率](https://www.cainiaoxueyuan.com/jianji/53164.html)、[剪映草稿帧率](https://www.bilibili.com/opus/987611928532615172)
- 剪映专业版代理分辨率可选 720P 或 540P。代理用于剪辑预览，导出仍用原始素材。[剪映代理说明](https://www.bilibili.com/opus/976083720965455895)
- Premiere 创建代理时画幅默认 Half，Quarter 也常见。4K 的 Half 是 1920×1080，Quarter 是 960×540。代理的帧率和画幅比例须与源一致。默认导出用原片，除非导出设置里明确使用代理。[Premiere 代理说明](https://helpx.adobe.com/premiere/desktop/organize-media/ingest-proxy-workflow/export-proxies.html)
- Adobe 导出指南：H.264，画幅 HD 1920×1080、4K 3840×2160，帧率匹配源，目标码率 HD 约 20–30 Mbps、4K 约 60–80 Mbps。[Premiere 导出设置指南](https://www.adobe.com/creativecloud/video/hub/guides/best-export-settings-for-premiere-pro.html)

共同规则：

1. **节目帧的尺寸是工程画布，交付帧的节奏是序列帧率。** 播放器、时间线和工程读这一组。不给这三处另定一个更小的产品分辨率。
2. **导出可以选择输出分辨率、帧率和码率。** 这些选择发生在合成之后。输出分辨率与工程画布宽高比相同时，是同一张节目帧的等比缩放。宽高比不同时，见下面「宽高比不同」。输出帧率与序列帧率不同时，只做复制或丢弃，见下面「帧率不同」。不能借参数选择另做一套效果。
3. **代理文件是剪辑预览用的派生文件。** 代理分辨率对齐竞品的代理档。若播放器显示代理，该画面必须是同一张节目帧在合成之后的等比缩小。导出默认编码原始素材经同一个节目合成器得到的节目帧，不把代理分辨率当成成片分辨率。
4. **参数档要能扩展。** 不把 128 或 2048 写成产品目标上限。竞品以后增加档位时，档位表可以加，不因此拆成预览一套、导出一套。
5. **做不到的档诚实失败。** 失败不是完成，也不能用更小的上限冒充已经对齐。

字幕导出对 3.10 的有条件同意（`/workspace/studio-preview-export-consistency/review-字幕导出-参数对齐3.10-20261210.md`）补进下面两小节。补上之后仍待其他 bot 再审这处补充。不因此改代理 128、节目帧 2048、导出预设。

**帧率不同。** 输出帧率与序列帧率不同时，每个输出帧只取某一个交付帧已经合成好的节目帧，只复制或丢弃，不混合、不插值。输出帧 `k` 的时刻 `t = k / 输出帧率`。取满足 `frameTime(n) ≤ t < frameTime(n+1)` 的交付帧 `n`，其中 `frameTime(n) = n / 序列帧率`。输出帧率高于序列帧率时，相邻输出帧会取到同一张节目帧，这是复制。输出帧率低于序列帧率时，有的交付帧不会被任何输出帧取到，这是丢弃。这张节目帧的像素不改。1.2 第 3 条列出的合成后差异只有编码器量化和同一张节目帧的等比缩小，没有帧率转换；复制或丢弃不因此写成 1.2 已经允许的差异。混合或插值会把相邻两张节目帧合成新像素，字幕会混进两个动效相位，不允许。复制或丢弃不改变节目时长。节目声音仍是同一个 48 kHz 音频求值的结果，不因为输出帧率不同而重采样或另算。被丢弃的交付帧不会出现在导出文件里，所以不能把输出帧率不同于序列帧率的成片写成和预览逐交付帧已经一致。同一时刻若导出文件里有这一帧，它就是该时刻那个交付帧的节目帧。按这条取不到已合成的节目帧时，诚实失败，失败不是完成。

**宽高比不同。** 导出输出的宽高比与工程画布不同时（例如工程 16:9，导出竖屏 1080×1920），把这一张节目帧等比缩放后居中放进输出画幅。空出来的地方按合成器的背景规则处理。3.3 写背景只接受不透明黑，非黑背景待实现；因此现在空出来的地方是不透明黑。若以后要非黑背景而该能力仍未实现，诚实失败。不裁字幕，不拉伸。监视器面板把节目帧等比放下并居中，是布局，不把补边画进节目帧本身。

五处分别写：

1. **播放器。** 产品监视器显示合成器输出的节目帧本身，由监视器面板的布局等比放下并居中。面板默认高度 220 是布局尺寸，不是节目帧的分辨率。不把显示位图缩到长边 128。本地提交 `b23332da` 已去掉监视器的显示位图长边 128，未推送。若为了流畅而让播放器显示代理，缩小后的尺寸对齐下面的代理档。
2. **时间线。** 时间线按序列的交付帧走。序列帧率的可选集合对齐剪映的 24、25、30、50、60。工程 `Rate` 是有理数（`n` 1..240000，`d` 1..100000），已经能表示 30000/1001 这类非整数帧率；本条保留这种表示，不改成只能选整数。时间线上的画面是该交付帧的节目帧。
3. **导出。** 分辨率档对齐剪映常见的 720P、1080P、2K（2560×1440）、4K（3840×2160），并允许自定义，竖屏对调宽高。帧率档对齐 24、25、30、50、60，默认跟随序列帧率。码率档对齐剪映的更低、推荐、更高、自定义。Adobe 指南里 HD 约 20–30 Mbps、4K 约 60–80 Mbps 作为对照，不另定一套更小的固定码率。现状：`ExportPreset` 的 H.264 视频码率 12000 kbps、音频 320 kbps；WebM 视频 8000 kbps、音频 160 kbps。没有上述分辨率档，也没有更低、推荐、更高、自定义。导出分辨率与工程画布宽高比相同、且导出分辨率低于工程画布时，是合成后等比缩小，属于 1.2 第 3 条允许的合成后差异。宽高比相同且高于工程画布时，只是把同一张节目帧等比放大，不增加细节，也不另算效果。1.2 第 3 条原文只写了等比缩小，没有写放大。这一句不把放大写成 1.2 已经允许的差异，也不把这种导出记作已经一致。宽高比不同时，按上面「宽高比不同」处理。
4. **代理文件。** 产品代理档对齐剪映的 720P、540P，以及 Premiere 的 Half、Quarter。代理帧率与源帧率一致。现状：`rgba128-pts-v1` 的代理元数据把宽、高限制在 128（`packages/studio_document/lib/preview_proxy.dart`）。另一套 `HighResProxyTier` 已有 half、quarter、lightweight540p（`packages/studio_media_cache/lib/high_res_proxy.dart`）。half、quarter 是相对源的比例档，对应 Premiere 的 Half、Quarter。`lightweight540p` 对应剪映代理的 540P。剪映代理还有 720P。它不是 half，也不是 quarter：4K 的 Half 是 1920×1080。已有三档保留。720P 作为单独一档补上，沿用竞品的 720P 这个名字，不另起无关档名。源是 16:9 横屏时，这一档的输出是 1280×720；源是 9:16 竖屏时，对调为 720×1280。源的宽高比不是 16:9 或 9:16 时，不把代理拉成 1280×720，也不为了套进 1280×720 而在代理文件里补边。代理里画面内容的宽高比与源一致，对齐本节引用的 Premiere「代理的画幅比例须与源一致」。长边为了取偶数而多出的不到 2 个像素，见下面。720P 固定的是短边 720，不是一律固定高。横屏（宽不小于高）固定高 720，宽按 `sourceWidth * 720 / sourceHeight` 计算，再取不小于这个计算长边的最小偶数。竖屏（高大于宽）固定宽 720，高按 `sourceHeight * 720 / sourceWidth` 计算，再取不小于这个计算长边的最小偶数。现有 `lightweight540p` 不管横竖都固定高 540，宽按 `sourceWidth * 540 / sourceHeight` 计算再取偶数。两者只在横屏时同属「固定高、宽按源宽高比算」。竖屏不同：竖屏 1080×1920 若按 `lightweight540p` 把 540 换成 720，得到404×720；按短边 720、竖屏固定宽 720，得到 720×1280。正方形两种算法结果相同。720P 竖屏采用短边 720，不采用 `lightweight540p` 的一律固定高。源的短边小于 720 时，不生成代理 720P。不另做一份和源一样大的代理，也不把代理放大。源的短边等于 720 时，按短边 720 得到的尺寸就是源尺寸，这份代理不比源小，同样不生成。源的短边大于 720 时，才生成代理 720P，并把短边缩到 720。生成代理 720P 时，以短边为准做一次等比缩放，短边固定为 720。长边按源宽高比计算。输出的长边取不小于这个计算长边的最小偶数。现有 `evenAlign` 遇到奇数是减 1，这一档的长边不用这种向下取偶。向下取偶会让输出长边小于等比缩放后的长边；一张画面只用一个比例时，放不进输出的那一点只能裁掉，或者改成两个方向不同的缩放。向上取到偶数后，等比缩放后的整张画面放得进输出，不裁边，不拉伸，不裁字幕。长边多出来的部分不到 2 个像素，是背景，现在按合成器的背景规则为不透明黑。这不是把非整比例的源补成 1280×720。例如横屏 1281×721，长边算出来约 1279.2，不小于它的最小偶数是 1280，输出是 1280×720。画面内容按短边 720 等比缩小，宽约 1279.2，多出的不到 1 个像素是背景。代理文件的像素宽高因此可以和源差一点，不把代理文件的像素宽高比写成与源逐像素完全一致。长边 128 不再是代理文件的产品目标。
5. **工程。** 序列画布 schema 宽高 2..8192，偶数，已经覆盖 4K 3840×2160，不必为了对齐去改这个 schema 上限。节目帧路径上，native `studio_media.cpp` 与 `TimelineVideoGraph` 的 `FRAME_SIZE_LIMIT` 是对宽和高分别判断：任一边大于 2048 就拒绝。横屏 4K 3840×2160 的宽超过 2048，竖屏 4K 2160×3840 的高超过 2048。所以「至少覆盖 4K」是宽和高都至少到 3840，不能只按横屏 3840×2160 理解。源解码入口也卡在 2048：`prepare()` 在源宽或源高超过 2048 时抛 `FRAME_SIZE_LIMIT`，并且 `decoder->max_pixels = 2048LL * 2048`。4K 3840×2160 的像素数超过 2048×2048。render 的宽、高上限也是 2048。只抬节目帧输出尺寸，4K 素材仍进不了合成器。工程 schema 允许宽高到 8192。若上限只抬到 3840，schema 允许的更大画布仍会被拒。因此同一批要抬的是源解码入口、`max_pixels`、render 和节目帧输出这几处，宽和高各自至少到 schema 的 8192，像素数上限至少到 8192×8192。工程 schema 的 8192 保持不动。做不到就诚实失败，失败不是完成。2K 若指 2560×1440，宽 2560 也超过 2048。2048 不能作为对齐竞品之后的产品上限。

与一致性的关系：参数对齐不缩小「整条时间线可感知的画面和声音一致」。允许的合成后差异仍只有编码器量化，以及同一张节目帧的等比缩小。帧率不同时只复制或丢弃已经合成好的节目帧，不混合、不插值。导出选更低分辨率、播放器显示代理，只有在缩小之前的节目帧来自同一个合成器时，才属于这一类。本补充不把预览与导出写成已经一致。原先规划的 S1 仍未完成，S2、S4、S5、S6 和同一交付帧对照仍未做。

**音频参数。** 用户 t538u 的「码率等」包含音频。采样率和音频码率分开写。

**采样率，分两层。**

1. **节目声音的求值采样率是 48 kHz。** 播放端 Pulse 的 `pa_sample_spec` 是 48000、立体声（`native/studio_media/src/pulse_playback.inc`）。节目声音求值和 native AAC 编码器打开时的 `sample_rate` 也是 48000（`native/studio_media/src/audio_io.inc`）。这一层是合成器求节目声音用的采样率，导出选项不改它，也不另算一套节目声音。
2. **导出文件的采样率是合成之后的编码参数。** Adobe 导出指南的音频建议写 Sample rate: 48000 Hz（[Premiere 导出设置指南](https://www.adobe.com/creativecloud/video/hub/guides/best-export-settings-for-premiere-pro.html)）。剪映电脑版导出参数的二手教程在音频一节写「常见的采样率是44100Hz（44.1kHz）和48000Hz（48kHz）」（[剪映电脑版导出参数](https://www.bilibili.com/opus/1182216664845910034)）。这句是教程里的常见值，不是在剪映软件里逐项核对过的菜单清单。导出采样率与 48 kHz 相同时，直接编码同一份节目声音。导出采样率是 44.1 kHz 时，是在节目声音已经按 48 kHz 求值之后做采样率转换再编码，不重新求值节目声音。这次转换保持节目时长，不改变音高：不能把 48 kHz 的样本个数当成 44.1 kHz 直接播放，否则时长会变，声音会和画面对不上。1.2 第 3 条列出的合成后差异只有编码器量化和同一张节目帧的等比缩小，没有采样率转换；这次转换不因此写成 1.2 已经允许的差异。转换后的样本和 48 kHz 的预览不是逐样本相同，所以不能把 44.1 kHz 的成片写成和预览逐样本已经一致。

**音频码率。** `ExportPreset` 的 H.264 音频是 320 kbps，WebM 音频是 160 kbps，仅音频 AAC 是 256 kbps。native AAC 编码器打开时 `bit_rate` 是 192000。Adobe 同一份导出指南的音频建议写 Bitrate: 320。剪映音频码率的二手说法互相不一致，有的写 128、192、320 kbps，这里不把它们写成剪映的档位。音频码率档仍未对齐。以后改导出预设时，不把现有的 320、160、256 kbps 或 192000 改成没有依据的档。

本补充请其他 bot 审的点：

- 五处是否都按上面的档位对齐剪映和 Adobe。
- 代理 `rgba128-pts-v1` 的长边 128 是否同意不再作为产品目标。
- 源解码入口、`decoder->max_pixels`、render 和节目帧输出的 2048，是否同意宽和高各自至少到工程 schema 的 8192，像素数上限至少到 8192×8192。schema 的 8192 保持不动。竖屏 4K 是 2160×3840。
- 代理 720P 是否同意作为单独一档补上，不并进 half 或 quarter。源是 16:9 时输出 1280×720，竖屏 9:16 对调为 720×1280。源不是这个比例时，不拉伸，也不为了套进 1280×720 而在代理文件里补边。画面内容的宽高比与源一致。长边向上取偶后多出的不到 2 个像素是背景，现在是不透明黑。720P 固定短边 720：横屏固定高 720，竖屏固定宽 720。这和 `lightweight540p` 一律固定高不同，竖屏 1080×1920 的 720P 是 720×1280，不是404×720。源的短边小于 720 时，是否同意不生成代理 720P。源的短边等于 720 时，代理不比源小，同样不生成。
- 采样率是否同意分成两层：节目声音求值固定 48 kHz；导出文件采样率是合成之后的编码参数。Adobe 导出指南建议 48000 Hz。剪映二手教程写常见 44.1 kHz 和 48 kHz，不是实测菜单。导出 44.1 kHz 是对已求值的 48 kHz 节目声音做采样率转换，不另算节目声音。转换保持节目时长，不改变音高，不写成 1.2 第 3 条已经允许的差异，也不写成和预览逐样本已经一致。音频码率档是否同意仍记为未对齐。
- 导出分辨率与工程画布宽高比相同时，是否同意只作为合成之后的等比缩放。宽高比不同时，是否同意等比缩放后居中，空出来的地方按合成器背景规则，不裁字幕，不拉伸。
- 输出帧率与序列帧率不同时，是否同意每个输出帧只取某一个交付帧已经合成好的节目帧，只复制或丢弃，不混合、不插值；做不到就诚实失败。


### 3.11 剩余缺口的规则补充（用户 t560u；本补充待其他 bot 审）

用户 t560u（2026-12-11）：「那你就写清审核，没有需要冻结的功能」。

本条把此前因为设计没写清、或被记成冻结拒绝而停住的缺口写成可审规则。用户已说明没有需要冻结的功能。因此不再把字幕 SDK 的 `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`、`fontRefs` 的 `FEATURE_NOT_IMPLEMENTED`、文件 LUT 的 `S2_LUT_FILE_NOT_IMPLEMENTED`、分段变速的 `RETIME_RENDER_NOT_IMPLEMENTED` 当成不能再改的冻结项。拒绝仍然不是完成。本补充是 v6 已同意正文之外的设计补充，待其他 bot 审。其他 bot 同意之前，不按本条改产品代码。不推送，不合入 `feat/studio-foundation-20261125`，不合 main。**不得宣称预览与导出已经一致。**

1. **播放头在序列时长及之后显示哪一帧。**
   - 序列时长是该序列自己的 `duration`，不是界面尺子。`WorkbenchSession.timelineDurationUs` 至少垫到 10 秒，只用于尺子和播放头可到达的范围。播放头可以被放到序列时长之后、尺子范围之内。
   - 播放头时间 `p` 落在序列时长之前时，仍按 3.5：`p` 在 `[frameTime(k), frameTime(k+1))` 时显示交付帧 `k`。
   - `p` 大于或等于序列时长时，若该序列交付帧数 `frameCount > 0`，监视器显示最后一个交付帧 `frameCount - 1` 的节目帧。这与 Foundation 文档预览在交付帧序号越界时夹到最后一帧的现有做法一致。若 `frameCount == 0`，显示工程画布尺寸的不透明黑节目帧。
   - 不把 `S1_DELIVERY_FRAME_OUT_OF_RANGE` 当作片尾之后的画面。导出不编码序列时长之后的帧。不改界面 10 秒尺子。
   - 片尾之后显示的最后一个交付帧，是这张交付帧已经合成好的节目帧。里面的字幕按这个交付帧的 `frameTime(frameCount - 1)` 采样，不用序列时长之后的播放头时间另采样。没有交付帧时的不透明黑里没有字幕。

2. **作业结果里的 `durationUs`。**
   - 产品 S1 导出的帧数已经优先用该任务钉住的序列时长，不用尺子垫。作业结果 `durationUs` 仍写入 `session.timelineDurationUs`，内容短于 10 秒时会写成至少 10 秒。
   - 作业结果的 `durationUs` 改为这一次实际编码的节目时长，也就是该任务钉住所用序列的时长。尺子垫不写进作业结果。不改尺子本身。
   - 写入 `session.timelineDurationUs` 的作业结果不止产品 S1 视频导出。缓存命中、S1 视频导出结果、纯音频节目声音导出这三处作业结果都改成该任务钉住的序列节目时长，不写尺子垫。`renderRange` 和 S1 在没有钉住工程时用会话时长回退算帧数，不是作业结果；帧数本身已经优先用钉住的序列时长。

3. **导出克隆的单独编辑只在代码逻辑层（用户 t561u）。**
   - 用户 t561u：「导出克隆不用给用户单独编辑，只是代码逻辑层的编辑」。
   - 不再把「产品必须提供一个能打开当前导出克隆的入口」当作缺口。不给用户单独编辑导出克隆的入口，也不做给用户单独编辑导出克隆的界面，不规定按钮名称。
   - 导出克隆仍是独立的时间线数据副本。代码逻辑层可以单独编辑这份克隆，例如只在导出克隆上删除指定的付费资源。这种编辑只改这份克隆，不写回编辑工程。编辑工程的后续编辑也不改这份克隆。
   - 一次导出任务开始使用导出克隆时，固定这一次任务所用的克隆内容。任务进行期间代码逻辑层再编辑这份克隆，不改变这一次成片；后来的编辑留给之后的导出。
   - 单独编辑清单列出这一次任务固定版相对导出开始时快照的差异，并在导出结果或任务条上让用户看到。不能改用控制器上后来另一次入队生成的克隆。渲染队列上已有的标明和清单保留。
   - `applyExportCloneEdit` 是代码逻辑层的编辑入口。产品界面没有调用它，不再因此记成缺少用户编辑入口。
   - 导出克隆固定的内容包括工程字幕条目、按条目动效，以及字幕绘制所用的字体和字体替代策略。代码逻辑层在克隆上单独编辑字幕，只改这份克隆，不写回编辑工程。
   - 代码逻辑层在导出克隆上单独编辑时，如果碰到字幕，仍按已同意的 3.9 第 5 条处理。锚定在被删片段上的字幕留在原时刻，不前移，也不直接走会拒绝删除的现有字幕区间编辑路径。这类差异要写进单独编辑清单。

4. **代理分辨率不再重新送审（用户 t562u）。**
   - 用户 t562u：「产品代理这个前面不是讨论过的吗，分辨率那个」。
   - 产品代理分辨率已经在 3.10 讨论并写清，本条不把它当成还没定的规则再送审。产品代理档是 720P、540P、Half、Quarter。720P 固定短边 720：横屏固定高 720，竖屏固定宽 720，长边向上取偶。源短边小于或等于 720 时不生成 720P。长边 128 不再是代理文件的产品目标。
   - 产品高分代理已经按 `HighResProxyTier.proxy720p` 做计划并接线生成。素材库的代理生成仍是 Half、Quarter。**native `rgba128-pts-v1` 已按用户 t576u 授权删除**（一致性工作树提交 `6bc5e8ee`）：不再调用 `preview_pixels(raw, 128)` 生成该代理；能力标记与 SDK 生成/修复/丢弃路径已去掉；旧工程 `proxyRefs` 仍可读。不得把已删除的路径写成「仍有」或「不删」。字幕仍按工程画布全尺寸排字、换行，不按长边 128 重新排字。
   - **`rgba128-pts-v1` 是否需要（用户 t568u：「评估是否需要，不要就删，要就改成合适的」）。** 评估结论：产品不需要，删除，不改成分辨率更高的代理。
     - 依据：产品工作台的节目监视器只显示节目合成器输出，合成器从原始媒体取画面。时间线片段缩略图由 `FfmpegFilmstripExtractor` 用 ffmpeg 抽帧存成 PNG。Foundation 音频时钟播放在有存储代理时只调用 `indexAt` 算当前是第几帧，像素仍由 `previewAssetSource` 从原始媒体取出。`FrameProxy.read` 在产品代码里没有调用，只有测试调用。导出读原始媒体。产品代理由素材库 `FfmpegProxyGenerator` 的 Half、Quarter，以及高分代理的 720P、540P 负责。
     - 不改成 720P 或其它档：那会多出一套和现有产品代理重复的代理；它存未压缩 RGBA，并有最多 2048 帧、总共 64 MB 的上限。
     - 删除范围：native `build_proxy` / `sm_build_proxy` 及能力标记 `rgba128PtsProxyV1`；`NativeMedia.buildPreviewProxyAsync`；SDK 的 `FrameProxy`、`buildTimelinePreviewProxies`、`repairTimelinePreviewProxies`、`discardTimelinePreviewProxies`、内存 `_frameProxies`，以及音频时钟播放里只为 `proxyIndex` 加载存储代理的一段；Foundation 界面上生成、修复、丢弃这套预览代理的按钮。
     - 保留：工程字段 `proxyRefs` 和它引用的代理、时间戳映射 blob。已经带 `proxyRefs` 的旧工程仍能打开、读取和保存，不因为删除生成流程而打不开或丢数据。字段本身不从 schema 里删。
     - 只断言这套代理生成、修复、丢弃或 `proxyIndex` 的测试，随删除一起改成断言删除后的行为；不为保留这些断言而留下生成流程。其它断言不借这次删除改动。
     - 音频对 `b917cc67` 指出：Foundation 预览状态行的 `source skipped` 用相邻帧的 `proxyIndex` 计算（`studio_editor_ui.dart`）。删掉只为 `proxyIndex` 加载存储代理的那一段后，`proxyIndex` 一直是 -1，这个计数会一直是 0。采纳：去掉 `source skipped` 这一段，不再显示，也不再把它当成跳帧统计。不另造一个跳帧计数。它不是节目声音，也不能当作 I-023 的 underrun 证据。
     - 美术设计对 `b917cc67` 指出 Foundation 同一组还有「Cancel proxy build」和「Clear memory cache only (keep persisted proxies)」。采纳其中「Cancel proxy build」：它只取消这套代理的生成，随删除一起去掉。不完全采纳「Clear memory cache only」：`clearPreviewProxies` 除了清 `_frameProxies`，还会清 `sourcePreviewCache`，后者缓存 `previewAssetSource` 从原始媒体取出的源帧，Foundation 的源缩略图也用它。所以这个按钮不整颗删除：去掉其中清 `_frameProxies` 的部分，保留清 `sourcePreviewCache`，按钮文字改成不再提代理。`openDemo` 和关闭工作区时对这两份缓存的清理同样只去掉代理那部分。`source skipped` 已按音频的意见随删除去掉。
     - 跨端对 `b917cc67`、`a10ef585` 指出：`adoptPreservedResources` 和 `restoreArchive` 遇到带 `proxyRefs` 的工程时调用 `_qualifyPreview`。没有已有证明时，它用 `buildPreviewProxyAsync` 重新生成一遍代理，再和已存的代理比对。删除生成流程后，没有证明的旧工程会在这里失败。采纳：这两处不再重新生成代理，也不再调用 `_qualifyPreview`。已存的代理字节和时间戳映射仍按 `validateProxyResourceBytes` 核对；核对不过仍按原有错误拒绝，不放宽成接受损坏的代理数据。这样带 `proxyRefs` 的旧工程照样能打开和保存。
     - 字幕导出对 `b917cc67`、`c6dd2e12` 指出：Foundation 播放在素材带一个 `proxyRefs` 时调用 `_loadStoredProxy`，只为算 `proxyIndex`，而 `_loadStoredProxy` 会解析代理 blob 和时间戳映射 blob，对不上时抛 `PROXY_BLOB_HASH_MISMATCH`、`PROXY_MAP_INVALID` 等错误，并且也会调用 `_qualifyPreview`。采纳：删掉这段加载以后，带 `proxyRefs` 的旧工程播放仍从原始媒体取画面，不读代理 blob，也不因为保留下来的代理读不出来或无法重新生成而失败。打开、保存和归档恢复时对 `proxyRefs` 的元数据校验照旧保留。
     - 美术设计对 `f01e382c` 指出：`source skipped` 只是 `timeline-video-status` 这一行里的一段，同一行还显示 delivered、committed、stale dropped、late commits、sample、epoch 和 clip。此前写成「这一行随删除去掉」，容易读成整行删掉。采纳并改清：只去掉 `source skipped $_timelineSkippedSourceFrames` 这一段，这一行的其余部分保留。产品工作台上的 `global-proxy-mode`、`prefer-proxy-preview-toggle` 和 `high-res-proxy-generate` 属于 3.10 的产品代理，不在这套删除范围里，保留。
     - 本条删除评估此前只作为规划记录，四家同意规划不等于同意删代码。用户 t576u（2026-12-11）授权按本条写定范围删除代码；删除已在一致性工作树完成。不推送，不合入。不得宣称预览与导出已经一致。不得把四家写成已经同意删代码。

5. **字幕导出和 `fontRefs` 不再当作冻结项。**
   - SDK `exportVideo` 在工程字幕非空时抛 `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`。产品队列导出走 `encodeS1ProgramFrameSequence`，和这条 SDK 拒绝不是同一条出口，但 SDK 这条仍会拒绝非空字幕。
   - 审核同意后，SDK `exportVideo` 遇到非空字幕，不再以该拒绝结束。由同一个节目合成器把字幕字形画进节目帧，再编码这批节目帧。监视器显示的是同一合成器画出的节目帧。
   - 现有测试若断言非空字幕必须得到 `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`，在审核同意后改为断言字幕画进节目帧。不把这条拒绝保留成完成。
   - `requireLocalEditingWritable` 在 `fontRefs` 非空，或 `defaultFontRef` 非空时，抛 `FEATURE_NOT_IMPLEMENTED`。审核同意后，这两处不再因为存在字体引用而拒绝本地可写。字体按 `fontRefs` 记录的内容哈希解析字体字节。缺字体时走已有的字体替代策略。解析不到并且替代也失败时诚实失败，失败不是完成。
   - 不把演示字体冒充工程 `fontRefs`。
   - SDK `exportVideo` 画字幕时沿用 3.5：只画工程字幕条目，用同一个 `CaptionMotionSampler`，按工程画布全尺寸排字。不另用 Flutter 叠层，也不另用 `subtitles=` 或 libass。占位的「Studio Title」和样式预设名不画。侧车不代替成片内字幕。默认关闭的「字幕烧录」开关不能决定成片里有没有这些字幕。
   - 允许写入 `fontRefs` 不等于字体已经解析并画出来。解析出的字体字节要和 `fontRefs` 记录的内容哈希一致，对不上不能当作这个字体引用。缺字体时的替代沿用 `AssFontLayoutPolicy` 和 `ASS_LAYOUT_MAY_CHANGE`。

6. **Web 入队时的媒体快照。**
   - 3.9 第 2 条要求：导出期间替换源文件或素材版本，不得改变这一次导出解出的画面和声音。Linux demo 在入队时把本地媒体复制到该任务自己的快照。Web 没有接这个复制，仍只钉路径。
   - Web 入队时，同样把该任务用到的媒体字节复制到该任务自己的快照。不能只钉路径。`studio_editor_ui` 不新增 `dart:io`。Web 可用已有的浏览器存储保存这些字节。复制失败时诚实失败，不改去读后来被改写的源文件。
   - 1.2 第 8 条要求快照固定字幕绘制所用的字体和字体替代策略。如果字体字节不在这次复制的媒体里，Web 也要把这些字体字节固定到该任务，不能在导出时再读后来被换掉的字体。

7. **播放过程中改节目声音参数。**
   - 正在播放时，监视器在节目声音传输已经打开后不再重新准备节目声音。这时改片段静态增益、片段静音或轨道 solo，要等到停止后再播放，才会进入节目声音。
   - 播放中如果片段静态增益、片段静音、轨道静音或轨道 solo 改变，从当前播放头重新准备节目声音，并继续播放。轨道静音会让整条轨道不进入节目声音，所以播放中改轨道静音同样重新准备。重新准备仍走 prepare/poll/dispatch。
   - 产品时间线的 M、S 在各条轨道上都有，会话 `setTrack` 不因此拒绝。节目声音收集会跳过任意 `muted` 轨道；只要有任意轨道 `solo`，未 solo 的轨道不进入节目声音。所以视频轨上的会话静音或 solo 也可能改变节目声音，播放中改它同样重新准备。字幕轨的会话静音和 solo 按同一规则：字幕轨在会话里被 solo 时，未 solo 的音频轨不进入节目声音；字幕轨被静音时，这条字幕轨本身不进入节目声音。播放中改字幕轨的会话静音或 solo，同样从当前播放头重新准备并继续播放。`track.visible` 现在只控制时间线那一行画不画片段，字幕绘制不读它，不算进节目声音。NLE 的 `SetAudioTrackState` 只改音频轨；视频轨经 `SetTrackState` 改静音或 solo 仍拒绝 `FEATURE_NOT_IMPLEMENTED`。这不等于产品会话里的轨道静音和 solo 只作用在音频轨。不把这条拒绝当成冻结项。
   - 音频对 `2035f309` 要求第 7 条只处理音频轨的静音和 solo，并且不要借重新准备放开视频轨和字幕轨在准入上的 `FEATURE_NOT_IMPLEMENTED`。后半句采纳：播放中重新准备不改变这条准入拒绝。前半句不采纳为「会话里的视频轨静音和 solo 不影响节目声音」，因为产品会话和节目声音收集并不只看音频轨。
   - 若轨道 `gainDb` 按第 8 条属于节目声音，播放中改轨道 `gainDb` 也从当前播放头重新准备节目声音，并继续播放。
   - 不改变拖动播放头的 seek 规则：播放中先原生暂停再 seek，不 `stop`；未播放时只 seek。

8. **混音台、闪避和轨道增益。**
   - 混音台界面写明：「源 PCM 通道试听求值（非完整时间线离线混音，尚未连接设备输出）」。`mix()` 取每条音频轨上的第一个有 PCM 的片段，不是时间线节目混音。闪避开关只进入这条试听求值。
   - 轨道 `gainDb` 保存在工作台会话的轨道上，不写进 NLE 轨道。时间线波形按轨道 `gainDb` 加片段 `gainDb` 缩放。混音台推子没改时，用轨道 `gainDb` 做默认显示；推子改过之后写入的是 `mixer` 试听值。这两份不是同一个值。适配器不把轨道增益写进节目混音。导出克隆钉住片段 `clipGainsByClipId`，并钉住会话轨道 `trackGainsByTrackId`（设计 3.11 第 8 条采纳后已接线；导出读钉住克隆，不读入队后改过的会话）。
   - 本条写清：混音台和闪避不是节目监视器的节目声音，不进入节目声音。混音台推子改过的试听值仍不进入节目声音。
   - 美术设计对 `41098bd7` 判断轨道 `gainDb` 属于节目声音。采纳这一点：轨道 `gainDb` 属于节目声音。监视器节目声音施加当前会话的轨道 `gainDb`。导出节目声音施加该任务钉住的导出克隆上的轨道 `gainDb`。两边施加同一份轨道增益规则。为此，轨道 `gainDb` 钉在该任务开始时固定的导出克隆上，和片段 `clipGainsByClipId` 一样随这一次任务固定。导出读这份钉住的会话轨道增益，不读 NLE 轨道，也不读入队之后改过的会话。导出期间后来改编辑工程的轨道增益，不改变这一次导出。跨端和音频对 `41098bd7` 要求写清钉在哪一份快照里，这里写明钉在该任务固定的导出克隆。不把只改波形显示写成节目声音已经带上轨道增益。这一处采纳后仍请其他 bot 再审。

9. **文件 LUT。**
   - 侧栏的 live LUT 画在滤镜预览层，不是节目监视器。
   - 时间线上参与渲染的 LUT，必须由同一个合成器在监视器和导出里同样处理。**已接线（2026-12-11 核实）：** `admitS2ProgramEffects` 准入 `lut`/`lut3d`/`fileLut`；`s2_file_lut.dart` 在 S1 合成器内、字幕之前对节目帧做 Dart `.cube` 求值；缺 cube 字节诚实 `S2_LUT_CUBE_UNAVAILABLE`。不用 ffmpeg `lut3d` 冒充。native 仍无 LUT 节点，求值在 Dart 节目帧路径。不得宣称预览与导出已经一致。
   - 不再把 `S2_LUT_FILE_NOT_IMPLEMENTED` 当成当前产品行为（该码已从 lib 去掉）。做不到时诚实失败，失败不是完成。
   - 3.5 第 4 条写字幕画在画面、转场、调色之后，所以时间线 LUT 在字幕之前处理。
   - 侧栏滤镜预览若没有写进时间线，不算节目画面。监视器和导出都不把它画进节目帧。
   - **产品写入入口（2026-12-11 核实）：** `WorkbenchSession.applyPrefab(type: lutCube)` → `AppliedPrefabKind.lut` 只进会话 `appliedPrefabs`；中心节目监视器与导出都不读它。 `ProfessionalWorkbenchController.setLutPreset` / `lutScopes` 同属示波器/会话元数据，不进 `nleDocument.effects`。 工程可经 schema 存序列归属 `fileLut`/`lut3d`/`lut`，并由同一合成器处理，但产品侧没有把 cube 写进该字段的编辑命令（无 `SetFileLut` 等 EditOperation）；一致性专测改 SQLite 快照不算产品入口。不发明编辑界面或命令名。

10. **分段变速。**
    - 恒定 linear 已按 `sourceTime = timelineOffset * rate`，画面和声音用同一映射。
    - `piecewise` 时间映射在 schema 和 `RetimeMap.sourceAt` 里已有：结点 `u` 是片段本地时间，`v` 是相对 `sourceRange.start` 的源偏移，段内线性插值，用精确有理数。
    - 画面和声音必须用同一条 `RetimeMap.sourceAt`。不再把 piecewise 留作不能改的拒绝。审核同意后，分段映射进入同一个节目合成器和同一个节目声音求值。只改一边视为未完成。
   - **本地准入（2026-12-11）：** `requireLocalEditingWritable` 已允许 `timeMap.kind=piecewise`（与 linear 并列），用同一 `RetimeMap.fromClipTimeMap` 校验 knots，并要求 map 时长对应片段时间线/源时长。速度曲线、倒放、定格仍 `FEATURE_NOT_IMPLEMENTED` / `RETIME_*`。dissolve 剖面仍要求参与转场的片段为 linear rate=1。Task13 效果矩阵：piecewise 工程 composePixels 与 exportVideo 编码前节目帧逐字节相等。不得宣称预览与导出已经一致。
    - 速度曲线若工程里没有可渲染的分段数据，保持诚实失败。不发明曲线系数，也不把曲线改写成 linear。反向、冻结仍不在本条里改成正速。
    - 源锚定字幕的时间线投影 `projectSourceCaptionTimeline` 只接受 linear 的 `timeMap`，宿主是 piecewise 时抛 `TIME_MAP_MISMATCH`。宿主是 piecewise 时，不能继续用 linear 的 rate 去投影。这类字幕按同一条 `RetimeMap` 的逆映射落到时间线。这条映射还不能用时，诚实失败，不发明系数。失败不是完成。
   - 实现注意：`RetimeMap.invert` 得到的是片段本地时间。落到时间线还要加上宿主的 `timelineRange.start`。字幕的起点和终点分别逆映射，不能拿一个平均 rate 去除时长。现有投影在源窗口不覆盖字幕时抛 `ANCHOR_OUT_OF_RANGE`；piecewise 也保留这个检查，不改成 `invert` 在范围外抛的 `INVALID_RANGE`。

11. **六端。**
    - 六端不是冻结功能。本工作区只有 Linux 能跑 native 合成器。macOS、Windows、iOS、Android、Web 记为 `S6_ENDPOINT_COMPOSITOR_UNAVAILABLE`。
    - 每一端都要跑同一个合成器的语义。没有在该端实际跑过的，保持未验证。不把 Linux 写成六端已经一致，也不把云端、模拟器或 Actions 的结果标成真机、付费接口或商店发行验收通过。
    - Web 若能在云端构建并运行同一合成语义，就做。做不到就诚实失败，失败不是完成。

12. **音频码率。**
    - 不发明新的 kbps。现有编码仍用预设里已有的 320、160、256 kbps，以及 native AAC 打开时的 192000。
    - 音频码率是导出编码参数。预览播放不按这个码率另算节目声音。它不是预览和导出效果不同的理由，但仍是 3.10 未对齐的参数档。
    - 请审：在没有一致的剪映音频码率档依据之前，不新增音频码率档，也不改现有数字。

本补充请其他 bot 审的点：

- 播放头在序列时长及之后，是否同意显示最后一个交付帧；没有交付帧时显示不透明黑。
- 作业结果 `durationUs` 是否同意改为这一次编码的序列节目时长，而不是尺子垫。
- 导出克隆是否同意按用户 t561u：不给用户单独编辑入口，单独编辑只在代码逻辑层，差异仍由单独编辑清单让用户看到。
- 字幕 SDK 导出和 `fontRefs` 是否同意不再拒绝，改为同一合成器画字幕，并允许带字体引用的工程可写。
- Web 入队是否同意复制媒体字节到该任务快照。
- 播放中改片段增益、片段静音、轨道静音或轨道 solo，是否同意重新准备节目声音并继续播放。若轨道 `gainDb` 属于节目声音，播放中改它是否同样重新准备。
- 轨道 `gainDb` 是否同意属于节目声音：监视器用当前会话轨道增益，导出用该任务钉住的导出克隆上的轨道增益。混音台、闪避，以及混音台推子改过的试听值，是否同意继续不进入节目声音。
- 时间线文件 LUT 是否同意进入同一个合成器。
- piecewise 是否同意画面和声音共用 `RetimeMap.sourceAt`。
- 六端是否同意按第 11 条：未在该端跑过的保持未验证。
- 音频码率是否同意在没有依据前不改现有数字。


## 4. 分项设计

每项字段：合成器内求值、监视器出口、导出出口、一致判定、缺口、负责边界。v2 起不再分「预览行为」「导出行为」两列各自实现效果；两端只消费合成器输出。

### 4.1 剪辑（trim / split / 时间线范围）

| 字段 | 内容 |
| --- | --- |
| 合成器内求值 | 按 `sourceIn/duration/timeline` 映射，在交付帧 `n` 取命中 clip 的源帧，合成进节目帧。 |
| 监视器出口 | 显示播放头所在交付帧的节目帧。 |
| 导出出口 | 编码同一交付帧序列。 |
| 一致判定 | 同一交付帧，监视器显示的节目帧与成片抽帧来自同一次合成。 |
| 缺口 | 阶段 1 只对齐了裁切 source 映射：监视器用 FFmpeg 抽源帧 PNG，导出仍是 trim/concat。产品壳监视器和默认导出都还没有取节目合成器的输出。 |
| 负责边界 | 本方案主责。不推倒会话 clips 模型。 |

### 4.2 变速

| 字段 | 内容 |
| --- | --- |
| 合成器内求值 | 按 clip rate / 将来 speed curve，把交付帧映射到源时间；画面和声音用同一映射。 |
| 监视器出口 | 显示合成器按变速映射算出的节目帧。 |
| 导出出口 | 编码同一节目帧序列；不得再静默 skip rate≠1 clip。 |
| 一致判定 | 预览中「变快/变慢」的段落在成片同一时间结构出现，同一交付帧画面相同。 |
| 缺口 | **恒定 linear rate**：画面 graph / encodeS1 与节目声音 prepare 已按同一 `sourceTime = timelineOffset * rate`；piecewise / speed curve 仍拒。单轨非空 `captureFrames` 在 rate≠1 时已改走 encodeS1（native `target_ticks` 不乘 rate）；rate=1 仍走 native YUV-before-encoder。监视器是否已播放变速、成片与预览是否整体一致，仍未宣称。S2 文件 LUT、非空字幕 SDK 冻结、S6 六端、音频码率档仍未完成。 |
| 本刀核查与落地（2026-12-10） | **画面**：`TimelineVideoGraph` 用 `sourceTime = sourceStart + (time-start)*rate`；准入已放开**恒定 linear** rate（piecewise/曲线仍拒）。**抽帧路由**：`hasConstantLinearNonUnitRate` 并入 `simpleS1UncompressedEncode`，rate≠1 时非空 capture 从 encodeS1 未压缩节目帧取（stage=`program-rgba-before-first-encode`）；随时间变色源（前红后蓝）证明 rate=2 交付帧取到 `timelineOffset*rate` 的源画面，且预览合成器节目帧与 encodeS1 抽帧逐字节相同。**声音**：`prepareAudio` 经 `mapConstantRateStereoPcm`；专测 prepare PCM 与「同源 sm_decode + 同一公式映射」maxAbs=0。speed curve / piecewise 仍拒。**未宣称**预览与导出已整体一致。 |
| 负责边界 | 本方案；具体解码/重采样实现可与核心 NLE/SDK 共背。 |
| 实现前规则（本批补清） | 1. 交付帧→源时间：`sourceTime = timelineOffset * rate`（与 graph 现式一致）。2. 同一 clip 的画面采样与声音采样必须用同一 `rate` 映射到源时间轴。3. 放开准入的前提是：native/CPU 合成路径与节目声音求值**同时**接受并应用该映射；只改一边视为未完成。4. speed curve 仍不在本批范围。 |

### 4.3 变换

| 字段 | 内容 |
| --- | --- |
| 合成器内求值 | transform2d 及其关键帧逐帧值在 native 合成节点里作用在源帧上，并放回原画布（锚点由 transform2d 定义）。 |
| 监视器出口 | 显示合成后的节目帧；不得再用 Flutter `Transform` 缩放或位移。 |
| 导出出口 | 编码同一节目帧；不得另写 FFmpeg `scale` 改变画面尺寸。 |
| 一致判定 | 同一交付帧，位移/缩放/旋转的锚点和画布尺寸相同。 |
| 缺口 | 产品壳监视器与默认导出未接合成器；未提交阶段 2 的缩放分叉已否定（3.6）。 |
| 负责边界 | 本方案；复用 native transform2d 节点。 |

### 4.4 透明度与关键帧

| 字段 | 内容 |
| --- | --- |
| 合成器内求值 | 按交付帧取 opacity（含关键帧 schedule），在线性预乘空间叠在背景上，背景与预乘规则在合成器内定一次。 |
| 监视器出口 | 显示合成后的节目帧；不得再用 Flutter `Opacity`。 |
| 导出出口 | 编码同一节目帧；不得另写 `colorchannelmixer`。变化中的关键帧不能在导出端拒绝而在预览端显示。 |
| 一致判定 | 淡入淡出/透明变化两端同相位，同一交付帧透明度相同。 |
| 缺口 | 产品壳两端未接；未提交阶段 2 中变化关键帧预览显示、导出拒绝 `KEYFRAME_SCHEDULE_EXPORT_NOT_IMPLEMENTED`，已否定。 |
| 负责边界 | 本方案；与 session keyframes 字段对齐进规范化快照。 |

### 4.5 转场

| 字段 | 内容 |
| --- | --- |
| 合成器内求值 | 两 clip 交接处按转场类型与交付帧进度，在 native dissolve / luma wipe 节点里混合，画进节目帧。 |
| 监视器出口 | 显示已经带转场的节目帧。 |
| 导出出口 | 编码同一节目帧序列；不得另走 filtergraph `xfade` 出画，除非 filtergraph 已对照证明与合成器一致并作为后端。 |
| 一致判定 | 同一交付帧，交接形态相同。 |
| 缺口 | 产品壳监视器示意；X 硬切；未提交阶段 2 契约算出 `dissolveMix` 但监视器没画、导出可以走 dissolve，已否定。其他转场类型待实现。 |
| 负责边界 | 本方案。 |

### 4.6 滤镜 / 调色

| 字段 | 内容 |
| --- | --- |
| 合成器内求值 | 时间线绑定的 LUT/调色在合成器里作用在画面层上，位于字幕之前。 |
| 监视器出口 | 显示合成后的节目帧。 |
| 导出出口 | 编码同一节目帧。Finisher bake 若与时间线调色不是同一语义，不得冒充「预览那套 LUT」。 |
| 一致判定 | 同一交付帧色貌一致。 |
| 缺口 | A 参考 LUT；X finisher 另一套或空；filtergraph `lut3d` 与 native 是否像素一致无法判断。 |
| 负责边界 | 本方案界定「时间线调色」vs「成片精修 bake」；精修若保留，必须由同一合成器在两个出口同样处理，或在 UI 标明并让用户在监视器看到同样结果，否则不能默认开启却声称一致。 |

### 4.7 多轨叠加

| 字段 | 内容 |
| --- | --- |
| 合成器内求值 | 多视频轨按轨道顺序在同一画布上合成；混合公式见下方「实现前规则」。 |
| 监视器出口 | 显示合成后的节目帧。 |
| 导出出口 | 编码同一节目帧序列。 |
| 一致判定 | 同一交付帧叠加结果相同。 |
| 缺口 | `TimelineVideoGraph` / `admitS5ProgramScope` 仍拒多轨（单轨 encoder graph API）。**节目合成器路径**已 source-over 叠放，且 clip opacity **只施加一次**（预览不再先合成到黑底再乘一次）。SDK `exportVideo` 多轨（含 `captureFrames` 非空、无 remap）一律走同一 `encodeS1` 叠放，从**未压缩节目帧**交出 `preEncoderSamples`（不成二次编码）；单轨 + 非空 `captureFrames` + 无 remap：**rate=1** 仍走 native `renderAsync`（既有 YUV-before-encoder 测）；**恒定 linear rate≠1** 改走同一 encodeS1（native `target_ticks` 不乘 rate）。产品壳 OfflineRenderOutlet 本就不经 TimelineVideoGraph。恒定 linear 变速声画已接同一映射；piecewise/曲线仍拒。多轨叠放层 letterbox 已改 `padAlpha:0` + source-over 乘源 alpha；真实 `sm_preview` 静帧回固有尺寸（非画布），故 Dart fit 会跑，上层透明垫露出下层；最终累加器仍不透明黑底。未宣称预览与导出已经一致；S2 文件 LUT、S6 六端、音频码率档仍未完成。 |
| 负责边界 | 本方案；与核心 NLE/SDK 共背。 |
| 实现前规则（本批补清） | 1. **叠放顺序**：只使用工程 `Track.order`（schema 已有）。对 `kind=="video"` 的轨，按 `order` **升序**画：较小 order 在下（先画），较大 order 在上（后画）。不发明第二套 z-index。2. **混合公式**：时间线视频轨 schema **没有** `blendMode` 字段。图像文档 `Layer.blendMode` **不得**直接当成时间线视频轨规则。在视频轨补上经审核的 blend 字段之前，多轨叠加仅允许 **source-over（预乘 alpha）**：上层 RGBA 按该 clip 在合成器内已求值的 opacity（含 opacity 效果/关键帧）盖到下层已合成结果上；背景仍为合成器不透明黑底。3. 同轨多 clip 时间重叠仍按现有单轨时间线规则；本条只补「多视频轨」竖直叠加。4. 未实现前继续诚实拒绝；不得把拒绝记录写成完成。 |

### 4.8 音频增益 / 淡入淡出 / 限幅

| 字段 | 内容 |
| --- | --- |
| 合成器内求值 | 节目声音由同一个音频求值产出：解码 → 变速映射 → 片段增益/淡化及音量关键帧包络 → 总线混音 →（用户选择打开时）limiter。同一个音频求值要施加 `officialClipGain` 的静态增益（无音量关键帧时的静态 `gainDb`）和音量关键帧包络（有音量关键帧时的 `GainEnvelope`，`hold` / `linear`）（v4，按音频 v3 审核）。起点是 Dart 混音 `prepareAudioAsync` / `AudioBusGraph` / `mix48k`（3.2），Pulse 只播放混好的 PCM。 |
| 监视器出口 | 实时播放调度播放这段节目声音。 |
| 导出出口 | 离线成片调度把同一份节目声音编码进成片。 |
| 一致判定 | 同一时间区间，预览听到的与成片解出的来自同一次音频求值（允许编码量化，不允许效果有无差异）。 |
| 增益和淡化 | 必须对齐：预览里听得到的片段增益和淡化，成片必须带上。 |
| 音量关键帧 | 必须对齐（v4，按音频 v3 审核）：预览里听得到的音量关键帧变化，成片必须按同一份 `officialClipGain` 包络带上，两边用同一次音频求值、同一采样位置。导出开始时的快照和导出克隆固定导出开始时的这份包络（3.9 第 2 条）。 |
| limiter | 见下方 limiter 规则。 |
| 缺口 | **2026-12-11 Task13 节目声音 PCM 矩阵核实（Linux，非 Web）：** 产品壳 `prepareProgramAudio` ↔ `exportVideo` 编码前临时 `mix.f32`（测试观察导出 temp 目录；产品不写旁路文件；AAC 损耗不算）对 static gain、gain keyframes、重叠混音、limiter 开/关、内嵌声音、linear/piecewise 变速、多音频轨、导出文件 44.1 kHz（节目声仍 48 kHz）均为字节 EQUAL。总线挂音频效果两边同拒 `AUDIO_EFFECT_NOT_IMPLEMENTED`。**淡入淡出仍缺产品写入路径**：schema / edit_algebra 无 clip fade 字段，`officialClipGain` 只有静态/包络；设计 4.8 要求淡化对齐，但未写清产品如何持久化 fade（不可发明 UI/schema）→ 记 CANNOT_CONSTRUCT，不算通过。非默认 canvas（非方 pixelAspect / 非黑背景 / 非默认色域）导出仍拒 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`（与设计 3.3 背景仅不透明黑一致，不发明支持）。单次上限 120 秒、片段数上限 128 仍在；产品壳主监视器 Pulse 出口仍是播放已混好的 PCM。内嵌声音规则见下。不得宣称预览与导出已经一致。 |
| 负责边界 | 音频求值归入节目合成器由本方案协调；limiter 实现与 I-060 工作区对齐，不把未合入标成共享已有。 |

**内嵌声音规则（v5，按音频 v4 审核；源码见 2.10）：**

1. **现状**：`packages/studio_editor_ui/lib/studio_editor_ui.dart` 有导出界面选项 `export-embedded-audio`，文案 “Explicitly include embedded audio of selected video clips in THIS export (not restored automatically)”，界面状态 `_includeEmbeddedAudio`，默认 `false`，传给 `exportVideo`。勾上后，导出可以把视频片段的内嵌音频加入成片。Foundation 的 `playTimeline` 只收集 `kind == 'audio'` 的轨道。工程里没有持久音频轨时，这个选项可以把视频片段的内嵌声音加进成片，而播放准备没有对应的这段声音。
2. **必须由同一个音频求值产出**：视频片段的内嵌声音若进入节目声音，必须由**同一个音频求值**产出，预览播放和导出编码都用这一份。
3. **导出专用选项不能制造「成片有、预览无」**：这个只作用于这一次导出的选项**不能**让成片多出预览没有播放的声音。未写清并实现之前，不能把它当成允许的合成后差异，也不能当成导出克隆上的单独编辑。
4. **与单独编辑清单的关系**：它不是对导出克隆的单独编辑；单独编辑清单不覆盖这个导出选项。若用户选择让内嵌声音进入节目声音，预览和导出必须同时带上同一份求值结果。

**limiter 规则（按音频审核意见，与已审 limiter 规则一致）：**

1. **V-024 通过前**：limiter 不进入默认导出。导出策略里的 limiter 选项显示为不可用，并说明原因。
2. **V-024 通过后**：limiter 仍是可选处理，**默认关闭**，只有用户为该次处理打开才进入。
3. **同一个用户选择**：预览和导出按同一个用户选择决定是否限幅。用户没打开时，两边都不限幅；预览正在按该选择限幅时，成片必须同样限幅。
4. **施加位置（v3，按音频 v2 审核分条 §4.8、§6.6）**：用户打开 limiter 时，limiter 在**同一个音频求值里**施加，位于总线混音之后，得到节目声音；预览播放和导出编码都用这一份结果。不允许预览或导出在这之后另做一次限幅，也不允许只有一边限幅。
5. **随快照固定（v3，按音频 v2 审核分条 §3.9）**：限幅选择随导出开始时的快照固定在导出克隆上（3.9 第 2 条）。导出期间编辑工程改变限幅选择，不改变这一次导出是否限幅。
6. **禁止**：为了对齐把 limiter 放进默认导出；用默认关闭的开关拿掉预览正在播放的限幅。
7. **不改写手调音量。**
8. 本地夹具通过不能标成 V-024 或 I-060 通过。


### 4.8.1 淡化规则草案（2026-12-11；待其他 bot 审）

**状态：草案。** 啾啾自拟，**其他 bot 同意之前不按本条改产品代码。** 不发明新界面，不改 SQLite `user_version=9`，不放宽 schema，不发明码率数值。不得宣称预览与导出已经一致。

#### 核实结论（代码现状，本草案依据）

1. **产品没有「预览能听到」的淡化入口。** Phase 27「音频书签淡化」`ProfessionalWorkbenchController.planBookendAfade`（`professional_workbench_controller.dart`）只调用 `studio_audio_dsp` 的 `BookendAfadePlanner`，把结果写入会话 `professionalData['bookendAfade']`，`commitProfessional` 消息为「已规划节目级音频书签淡化（未运行 FFmpeg）」。规划输入固定 `durationSec: 3.0`，不针对时间线片段。
2. **`bookendAfade` 不被节目声音求值读取。** `packages/studio_sdk/lib`、`packages/studio_document/lib`、`packages/studio_media/lib` 中无 `bookendAfade` 引用。监视器 `prepareProgramAudio` 与导出 `encodeS1` / `exportVideo` 都不施加该规划。面板展示的 `filterGraph` 字符串不进入编码。
3. **转场不自动带音频淡化。** `studio_workbench_inspector.dart` 写明：luma wipe / dissolve 存在时「No automatic audio fade is added」。
4. **`officialClipGain` 已有静态增益与 `GainEnvelope`（hold/linear）**，节目声音矩阵已证明预览↔导出编码前 PCM 对齐；**没有**单独的 clip fade 字段或产品写入淡化关键帧的入口。
5. **总线 `effectIds`：** NLE 适配器写入空列表；产品控制器无写入 `audioBuses[].effectIds` 的入口。非空时 `audio_bus.dart` / `audio_routes.dart` 两边同拒 `AUDIO_EFFECT_NOT_IMPLEMENTED`。设计未要求实现总线插件效果；本草案不把总线效果当成淡化实现路径。

#### 草案规则（待审）

1. **淡化必须进入同一个节目声音求值。** 预览听得到的淡化，成片必须带上同一份求值结果（允许编码量化，不允许「有/无」差异）。这与 4.8「增益和淡化必须对齐」一致。
2. **持久化优先复用已有存储，不改 `user_version=9`，不发明新 UI。**
   - **优先候选：** 把片段淡入/淡出表达为已有 `officialClipGain` 的 `GainEnvelope` 关键帧（`gain` Effect + `hold`/`linear`），由同一个 `prepareAudioAsync` / `mix48k` 路径施加。这样不新增 schema 字段、不改 SQLite 版本。
   - **不优先：** 继续把 `professionalData.bookendAfade` 当作节目声音来源——它目前只是规划记录，且生成的是 FFmpeg `afade` 滤镜图，与选定的 Dart 混音起点（3.2）不是同一条路径。
   - **节目级书签淡化**（整段节目头尾）若要进入求值：须在 Dart 混音里施加；不得只在导出侧跑 `filterGraph`。包络只有 hold 和分贝上的 linear，不能把 `hsin`、`exp` 或振幅直线的 `tri` 写成与 `GainEnvelope` 等价的包络。对应曲线实现之前，保持只规划，并诚实说明没有施加。
3. **时长与曲线（引用已有预设，不新定数值）。**
   - `studio_audio_dsp` 已有 `BookendAfadePreset` 目录：`soft_hsin_inout`（0.50s in/out，`hsin`）、`linear_tri_inout`（0.50s，`tri`）、`music_exp_out`（0 in / 1.50s out，`exp`）、`report_only`（仅文档、不施加）。
   - 片段淡化若复用 gain 包络，现有曲线只有 **hold** 和分贝上的 **linear**。已采纳：不把 `hsin`/`exp`/`tri` 近似成 linear，也不把分贝直线写成振幅直线的 `tri`。同一个 Dart 求值里有对应曲线之前，诚实失败。片段淡化本身用什么曲线，仍见下方修订后的待审问题。
   - 节目级书签淡化以后若进入求值，预设秒数可以引用；曲线不近似。`planBookendAfade` 里写死的规划输入 `durationSec: 3.0` 与真实序列时长脱钩，不能当成节目时长。
4. **导出克隆与任务固定。** 淡化一旦进入节目声音状态，须按 3.9：导出开始快照固定包络；任务固定后编辑工程或工作克隆的后续改动不改变这一次成片。
5. **一致判定。** 与 4.8 增益关键帧相同：监视器 `prepareProgramAudio` 的 PCM 与导出编码前节目 PCM 在淡化区间字节级对齐（测试可构造）；AAC 损耗不算效果差异。
6. **明确不做（本草案范围外）。** 不发明淡化控件名；不把 `bookendAfade.filterGraph` 接进默认导出；不实现总线 `effectIds` 插件；不改 Web；不改字幕。

#### 请其他 bot 审的问题

1. 4.8 的「淡化」是指**片段头尾淡化**、**节目级书签淡化**，还是两者都要？
2. 是否同意优先用已有 `officialClipGain` / `GainEnvelope` 表达片段淡化，从而不改 schema、不改 `user_version=9`、不发明界面？
3. 是否同意废弃或降级 `professionalData.bookendAfade` 作为节目声音来源（保留为规划/报告），直到有 Dart 混音实现？
4. 若保留节目级书签淡化：是否沿用 `BookendAfadePreset` 的秒数与曲线？`hsin`/`exp` 在 Dart 混音中如何对应——只允许 linear，还是要等价曲线？
5. 产品在没有新 UI 的前提下，淡化是只允许代码逻辑层写入（类似导出克隆单独编辑），还是必须先有用户可操作入口才算「预览听得到」？

#### 音频对 `f6d28ce5` 的审查（2026-12-11，草案审查，不是同意改产品代码）

啾啾核对代码后的判断：

1. **采纳。** 片段头尾淡化和节目级书签淡化不是同一件事。4.8 要求的是预览里听得到的淡入淡出，成片必须带上。节目级书签淡化目前只是规划记录，节目声音不读它。以后若进入节目声音，必须由同一个求值施加。
2. **采纳，并补代码依据。** 片段淡化若复用 `GainEnvelope`，必须和片段已有的静态增益或音量关键帧叠在一起，不能替换手调音量。`officialClipGain` 在有关键帧时把 `staticDb` 置 0，只用关键帧值（`clip_gain.dart`），所以直接把淡化写成关键帧会替换静态增益。`gainDbAt` 的 linear 是在 `gainDb` 上直线插值，之后才换成振幅，不能叫成振幅直线的 `tri`。增益下限是 -96 dB（`AUDIO_PARAMETER_RANGE`），`10^(-96/20)` 不是 0，淡出到 -96 dB 不是数字静音。
3. **采纳。** `professionalData.bookendAfade` 继续只作为规划记录，不作为节目声音来源。
4. **采纳不同意。** 不在 Dart 混音里用 linear 近似 `hsin`、`exp`，也不把分贝直线写成振幅直线的 `tri`。预设秒数可以引用。`planBookendAfade` 固定的 `durationSec: 3.0` 不能当成节目时长。这些曲线在同一个 Dart 求值里有对应实现之前，诚实失败，不改写成现有 linear。
5. **采纳。** 代码逻辑层写入只有在监视器的节目声音求值读到这份已存状态、并且 PCM 真的变了，才算预览听得到。只写入规划记录不算。只改导出克隆时，编辑工程的预览听不到，这个差异要进单独编辑清单。不发明淡化控件。

以上只修正草案。这一句写于只收到音频回复时。随后字幕导出、跨端、美术设计也已回复，见下一小节的四家汇总。其他 bot 同意之前不按 4.8.1 改产品代码。不得宣称预览与导出已经一致。

#### 四家对 `f6d28ce5` 的审查汇总，以及修订后的草案规则（2026-12-11；修订稿待其他 bot 再审）

音频、跨端、字幕导出、美术设计都审了 `f6d28ce5`。四家都说明这是草案审查，不是同意改产品代码。字幕导出的审查另存在 `/workspace/studio-caption-reviews/review-字幕导出-淡化草案4.8.1-f6d28ce5-20261211.md`。啾啾按内容判断如下。

1. **范围。** 跨端把 4.8 的「淡化」定为片段头尾淡化。美术设计认为两者都算，但要分开记，并指出 4.8 的「片段增益和淡化」指片段头尾淡化。音频有条件同意两者都要对齐，但不是同一件事。字幕导出不替音频定范围。**采纳分开记：** 4.8 这一句要求对齐的是片段头尾淡化。节目级书签淡化是 Phase 27 的规划记录，现在不进入节目声音，不算 4.8 已经覆盖的片段淡化。以后若它进入节目声音，必须由同一个求值施加。字幕动效的透明度入场和出场是画面，不算这里的淡化。
2. **用 `GainEnvelope` 表达片段淡化。** 四家都有条件同意，不改 schema，不改 `user_version=9`，不发明界面。**采纳条件：** 淡化必须和片段已有的静态增益或音量关键帧叠在一起，不能覆盖或改写用户已有的音量点。包络的 linear 在 `gainDb` 上直线插值，是 dB 直线，不是振幅直线，不能叫成 `tri`。增益下限 -96 dB，淡到 -96 dB 不是数字静音，不能写成淡到无声。
3. **`professionalData.bookendAfade`。** 四家同意继续只作为规划记录，不作为节目声音来源。**采纳。**
4. **曲线。** 音频不同意用 linear 近似 `hsin`、`exp` 再写成等价曲线。跨端和美术设计同样要求没有等价曲线之前诚实失败，并保持只规划、提示继续说明没有施加。字幕导出允许写明是近似的 linear 近似。**采纳较严的一方：** 不把 `hsin`、`exp` 或振幅直线的 `tri` 换成现有 linear。Dart 混音里有等价曲线之前，这类预设保持只规划，诚实说明没有施加。预设秒数可以引用。`planBookendAfade` 固定的 `durationSec: 3.0` 不能当成节目时长。
5. **代码逻辑层写入。** 四家都要求同一个节目声音求值读到这份状态、监视器播放的 PCM 真的变了，才算预览听得到。跨端补充：淡化要写在编辑工程的节目状态里，再按 3.9 钉到导出克隆上；只写在导出克隆上会让成片和预览不同。美术设计补充：这不算产品里用户能操作的淡化，不能记成淡化已可达。字幕导出补充：测试里直接构造的包络，不能写成产品已经有淡化。**全部采纳。**

**仍未写清，不能编码：** 淡化点和用户已有音量关键帧共用同一条包络时，具体怎么合并。四家都要求不能覆盖手调音量，但没有一家给出合并算法。下面只把这个问题列成待审，不自行定算法。

修订后的待审问题：

1. 片段已有静态增益、或已有音量关键帧时，片段淡化怎样和这条包络合并？请给出合并规则，或者同意在无法合并且不覆盖手调音量之前诚实失败。
2. 片段淡化的时长和曲线用什么已有依据？现有包络只能表达 dB 直线和 hold。若片段淡化要求振幅直线或别的曲线，是否同意在等价曲线实现之前诚实失败？
3. 是否同意上面「范围」「曲线」「代码逻辑层写入」三条修订？

字幕导出按 `b95a80cf` 再审时指出，草案规则第 2 条、第 3 条仍保留「等价包络」和「是否只允许 linear 近似」。**采纳。** 这两处已改成与「不近似、诚实失败」一致。跨端指出 `b95a80cf` 写另外三家尚未回复，与实际不符。**采纳。** 该句已注明是当时状态，四家回复见汇总。

修订稿仍是草案。其他 bot 同意之前不按 4.8.1 改产品代码。Linux 核对不能写成六端已验证。不得宣称预览与导出已经一致。

#### 字幕导出按 `31c77d0e` 再审的合并规则建议（2026-12-11；待音频及其他 bot 审）

字幕导出建议按分贝相加合并，并说明最终以音频一侧为准。这是草案记录，不是同意改产品代码。

- 原有曲线：没有增益效果或增益被禁用时是 0 dB；只有静态增益时是这个静态值；有关键帧时按 `gainDbAt` 求值。
- 新关键帧时刻取原有关键帧时刻和淡化折点的并集，每个时刻存两条曲线在该时刻的分贝之和。
- 相邻时刻之间，两段都是 hold 时合并后是 hold，否则是 linear。
- 只有静态增益、没有关键帧时，把静态值并进每个关键帧，因为写入关键帧后 `officialClipGain` 会把静态增益置 0。
- 保留用户原有关键帧时刻。淡化区间之外偏移是 0 dB。
- 合并不了就诚实失败，不写入：合并值低于 -96 dB 或高于 12 dB；合并后关键帧超过 256 个；淡化折点不在音频采样点上；要求的曲线不是分贝上的 hold 或 linear。

啾啾判断：分贝相加对应振幅相乘，和「叠在一起、不替换手调音量」一致。hold 加 linear 仍是 linear，所以并集时刻上的分贝和可以用现有 hold/linear 表达。静态增益并进关键帧这一点，和已核实的「有关键帧时静态增益置 0」一致。**先记为待审建议，不在音频回复前定为规则。**

字幕导出同意：片段淡化的时长和曲线目前没有已有依据，在等价曲线实现之前诚实失败，不新定时长。范围、曲线、代码逻辑层写入三条修订也同意。

字幕导出再次指出草案规则第 2、3 条仍保留旧说法。这两处已在 `d269982d` 改成「不近似、诚实失败」，当前正文不再保留那两句。

其他 bot 同意之前不按 4.8.1 改产品代码。不得宣称预览与导出已经一致。

### 4.9 静态字幕（沿用 v6）

| 字段 | 内容 |
| --- | --- |
| 合成器内求值 | 按交付帧 `n` 命中的工程字幕条目（条目边界按精确有理数 `caption.start ≤ frameTime(n) < caption.end`，3.5 第 13 条），取 `CaptionMotionSampler` 的静态采样结果（三类动效都为 none），按工程画布全尺寸排字，在节目帧上绘制字形。排字、字形绘制和缺字体替代在合成器内做一次。 |
| 监视器出口 | 显示已经带字幕的节目帧；不得另用 Flutter 排字。 |
| 导出出口 | 编码同一批节目帧；不得另用字幕文件 `subtitles=` / libass 烧录。侧车可选附加，**不能替代**。 |
| 一致判定 | 同一交付帧，预览和成片里的条目文字、位置、换行、字形相同。 |
| 缺口 | 产品壳草稿无 captions；监视器占位字；X 不烧；graph/Y 拒字幕；合成器内字幕绘制待实现。 |
| 负责边界 | 字幕数据与采样按 v6；字幕在合成器内的绘制归本一致性方案与字幕方案协同。不推倒 `bcaefb49`。「Studio Title」和样式预设名不能画进节目帧。 |

### 4.10 字幕动效（沿用 v6）

| 字段 | 内容 |
| --- | --- |
| 合成器内求值 | 同一 `CaptionMotionSampler` 按 `localTimeUs` 采样，`localTimeUs` 取精确有理数 `frameTime(n) − caption.start` 换算成微秒后按 `tiesToEven` 取整；`captionDurationUs` = 精确有理数 `caption.end − caption.start` 换算成微秒后按同一 `tiesToEven` 取整（3.5 第 2、13 条；v5 按字幕导出 v4 补充 D）。条目命中按精确有理数 `caption.start ≤ frameTime(n) < caption.end`。`CaptionCanvas` 按工程画布全尺寸。合成器按采样结果在节目帧上绘制入场、循环、出场和逐词高亮。 |
| 监视器出口 | 显示已经带动效字幕的节目帧。 |
| 导出出口 | 编码同一批节目帧。阶段 C 的 ASS 文本不是这里的绘制路径。 |
| 一致判定 | 同一交付帧，动效相位、位置、缩放、透明度相同。 |
| 缺口 | 监视器未接 Sampler；产品导出未烧；工程条目未进草稿；`CaptionMotionSampler` 未合入共享分支。 |
| 负责边界 | 采样语义同 v6；绘制位置按 3.5 收紧到合成器内。 |

---

## 5. 入口语义

1. **节目监视器上已经显示的时间线效果，导出成片必须带上。** 已准入效果集合只用来标明当前合成器能做的范围，不能用来缩小这条要求。预览已经显示、但尚未准入的效果，仍是必须补齐的缺口，不能因为未准入就从成片里省略。
2. **禁止**用默认关闭的开关，让预览里已有的效果从成片消失。  
   - 字幕：沿用 v6 第 4.4 节——导出右侧栏默认关闭的「字幕烧录」开关**不能**决定成片里有没有这些字幕；保留控件也不能让预览字幕从成片消失。  
   - 画面/音频：同理，不得靠「默认关闭的烧录/特效导出开关」制造预览有、成片无。
3. **limiter 例外于「默认效果」但不例外于「同一选择」**：limiter 默认关闭，这是已审规则；但预览和导出必须按同一个用户选择决定是否限幅（4.8）。
4. **SRT / VTT / ASS 侧车不能代替成片内字幕。**
5. **占位预览文字（「Studio Title」、样式预设名）不是工程字幕**，不能画进节目帧，不能烧进成片，也不能当作一致证据（v6）。
6. **诚实失败**：平台或效果尚未做到时，必须拒绝导出或明确拒绝「一致」声称，不得静默产出不一致成片；诚实失败不是完成。
7. **示意预览**若仍存在，须在 UI 文案上与「节目监视器 / 播放器预览」区分，避免用户以为示意即成片。
8. **导出克隆的数据独立性与单独编辑（t474u、t476u；v5 按跨端 v4 审核）**：导出克隆是一份独立的时间线数据副本，可以单独编辑；对克隆的编辑只改克隆，不改编辑工程，克隆生成后对编辑工程的编辑也不改这份克隆。一次导出任务开始使用导出克隆时，固定这一次任务所用的克隆内容；任务进行期间再单独编辑，不改变这一次成片（3.9 第 1、6 条）。在导出克隆上删除用户或既有规则指定的付费资源，是单独编辑的一种，不是唯一允许的编辑；本稿不限定编辑种类。单独编辑了什么要能说明，并在导出结果或任务条上让用户看到；清单列出的是这一次任务固定版相对导出开始时快照的差异（3.9 第 1、4、5 条）。删除指定付费片段后其余内容留空、不前移，已由四份 v3 审核确认；锚定在被删片段上、本身不是指定付费资源的字幕留在原时刻，不静默删除、不前移；实现时不要直接走会拒绝删除的现有字幕区间编辑路径（3.9 第 5 条）。这不是一个可以让其他预览效果从成片消失的开关。
9. **后台导出期间的监视器，以及单独编辑导出克隆时的标明（v5 按美术设计 v4 注意；v6 按美术设计 v5 注意）**：后台导出期间，节目监视器仍显示正在编辑的工程，不能标成这次导出的成片预览。用户 t561u 之后，不再要求给用户单独编辑导出克隆的入口或界面。对导出克隆的单独编辑只在代码逻辑层，只改这份克隆，不写回编辑工程。代码逻辑层改了什么，由单独编辑清单在导出结果或任务条上让用户看到（3.9 第 5、7 条）。
10. **内嵌声音不能靠导出专用选项制造「成片有、预览无」（v5，按音频 v4 审核）**：视频片段的内嵌声音若进入节目声音，必须由同一个音频求值产出，预览播放和导出编码都用这一份。导出界面只作用于这一次导出的内嵌音频选项（`export-embedded-audio` / `_includeEmbeddedAudio`，默认 `false`）不能让成片多出预览没有播放的声音。未写清并实现之前，不能把它当成允许的合成后差异（4.8 内嵌声音规则、2.10）。

---

## 6. 分阶段实施顺序与验证方法

**v6 四份审核都同意。按用户 t484u，进入编码。** 下列阶段是其他 bot 同意 v6 之后的建议顺序。v5 此前已按用户 t482u 送审，四份 v5 审核已到：字幕导出、美术设计同意 v5，跨端、音频不同意 v5 按现状结束或进入编码。阶段 1 提交 `76da0a2e` 和未提交的阶段 2 改动先核对是否符合 v6，不直接合入，也不标成完成。

### 6.1 阶段 0 — 节目合成器的输出契约（设计落地为可测接口，仍属实现第一步）

- 定义节目合成器的输入（规范化时间线快照 + 交付帧序号 + 同一个用户限幅选择）和输出（该交付帧的节目帧 + 对应节目声音）。接口名称待实现时确定，本稿不发明已有接口。
- 输入快照要能带上导出克隆固定的媒体版本、字幕条目与字体及字体替代策略、`officialClipGain` 的静态增益与音量关键帧包络（3.9 第 2 条）。导出出口的输入来自导出克隆，导出克隆是独立的时间线数据副本（3.9 第 1 条）；一次导出任务开始使用克隆时固定该次所用内容（3.9 第 1、6 条）。预览和后台导出各自使用独立的执行状态和解码状态（3.9 第 8 条）。视频片段内嵌声音若进入节目声音，须由同一个音频求值产出，两个出口用这一份（4.8 内嵌声音规则）。
- 定义两个出口只能消费该输出：实时播放调度、离线成片调度。
- 不支持的组合返回诚实拒绝；拒绝不是完成。
- 验证：单元测试证明出口没有自己的效果求值（例如监视器控件树里没有 `Opacity` / `Transform` 套在节目帧上，导出没有另写效果 filter）。

### 6.2 阶段 1 — 已做：节目监视器真帧 + 裁切一致（暂停，不合入）

阶段 1 在独立分支 `jiujiu/preview-export-consistency-20261208` 提交 `76da0a2e`，未推送。它让中心监视器按裁切映射用 FFmpeg 抽源帧显示，默认导出仍是裁切拼接。共用的是 clips 快照和 source 映射，不是同一个合成器。

**阶段 1 完成不等于预览与导出已经一致。** 它也不是 v2 同一合成器方案的通过依据。四个其他 bot 都要求它保持暂停、不合入。

### 6.3 阶段 2 — 未提交改动（分叉，已否定，暂停，不合入）

未提交阶段 2 让预览用 Flutter `Opacity` / `Transform.scale`，导出另写 FFmpeg `scale` / `colorchannelmixer`，并出现变化关键帧预览显示、导出拒绝，以及 dissolve 导出可走、监视器不画。按 3.6，这些分叉不算一致。

v2 之后的下一步改为下面的「后续阶段 S1」，不再沿用两条消费者的做法。后续阶段编号用 S1–S6，避免与字幕动效的「阶段 C」重名。

### 6.4 后续阶段 S1 — 把节目合成器接到两个出口（单视频轨、rate=1、无字幕）

- 以 native CPU 合成节点为起点，让产品壳节目监视器显示它的节目帧，让默认导出编码它的节目帧序列。
- 覆盖起点已有的 opacity（含关键帧）、transform2d、dissolve、luma wipe。
- 预览显示改为合成后的等比缩小，去掉 128 的产品限制（实现时确定尺寸策略）。
- 验证：同一交付帧，取合成器输出的预览帧与成片抽帧对照；包含变化中的透明度/缩放关键帧和 dissolve。
- **S1 完成不表示带字幕的时间线已经一致**，也不表示节目声音已经一致。S1 的范围是单视频轨、rate=1、无字幕；字幕在 S4 才画进合成器，节目声音在 S3 才接同一个音频求值（字幕导出 v2 审核意见 8）。
- **和参数对齐一起做（用户 t542u）**：用户说「我希望你可以一起做了」。参数对齐（3.10，用户 t538u）和本阶段 S1 放在同一批推进，不另开一条等到 S1 之后的阶段。S1 原来写的效果范围仍是单视频轨、rate=1、无字幕。参数对齐不因此缩成只去掉监视器的长边 128。同一批里，播放器、时间线、导出、代理文件、工程这五处的分辨率、帧率、码率按 3.10 对齐剪映和 Adobe。其中挡住 4K 的节目帧路径 2048、代理文件长边 128、导出缺少的分辨率档和码率档，都算这一批要补的缺口。本条安排待其他 bot 审。其他 bot 同意之前，不改这三处代码。不推送，不合入 feat，不合 main。**不得宣称预览与导出已经一致。**

### 6.5 后续阶段 S2 — 滤镜/调色与其他转场（时间线绑定）

- 时间线 LUT/调色和其他转场类型进节目合成器；理清与 finisher bake 的关系。
- 验证：绑定 LUT/转场的工程，同一交付帧预览帧与成片抽帧对照。

### 6.6 后续阶段 S3 — 音频：节目声音同一求值

- 以 Dart 混音 `prepareAudioAsync` / `AudioBusGraph` / `mix48k` 为起点（3.2），在节目合成器内补齐：片段增益和淡化进入混音；同一个音频求值施加 `officialClipGain` 的静态增益和音量关键帧包络（`GainEnvelope`，`hold` / `linear`）；重叠片段能混在一起；去掉单次 120 秒的限制；去掉或放宽片段数上限 128（`AUDIO_SEGMENT_LIMIT`），未做到前诚实失败，失败不算完成；让实时播放和离线成片都使用这一份节目声音。导出开始时的快照和导出克隆固定导出开始时的这份包络（3.9 第 2 条）（v4，按音频 v3 审核）。Pulse 只作为 Linux 播放出口播放混好的 PCM。
- **内嵌声音（v5，按音频 v4 审核）**：视频片段的内嵌声音若进入节目声音，必须由同一个音频求值产出，预览播放和导出编码都用这一份。只作用于这一次导出的 `export-embedded-audio` 选项不能让成片多出预览没有播放的声音（4.8 内嵌声音规则、2.10）。
- **limiter**：V-024 通过前不进默认导出；V-024 通过后仍可选、默认关闭。预览和导出按同一个用户选择决定是否限幅：用户没打开时两边都不限幅；预览正在按该选择限幅时，成片必须同样限幅。不能为了对齐把 limiter 放进默认导出，也不能用默认关闭的开关拿掉预览正在播放的限幅。不改写手调音量。
- 验证：同一时间区间的预览节目声音与成片音轨对照（听感/电平），并分别在用户未打开、已打开 limiter 两种选择下对照。另补（音频 v3 审核）：带静态片段增益的片段、带 `hold` 和 `linear` 音量关键帧的片段，两边电平变化相同；超过 128 个片段的时间线要么能混音，要么诚实失败，诚实失败不算完成。另补（音频 v4）：在会触发内嵌声音进入节目声音的工程上，预览与成片不得出现「成片有、预览无」的内嵌声音。

### 6.7 后续阶段 S4 — 字幕（静态 + 动效）在合成器内绘制

- 工程条目进草稿；节目合成器按交付帧 `n` 命中的工程字幕条目（条目边界按精确有理数比较：`caption.start ≤ frameTime(n) < caption.end`，3.5 第 13 条）、按同一 `CaptionMotionSampler` 采样（`tUs` = `frameTime(n)` 换算成微秒后按 `tiesToEven` 取整；`localTimeUs` 取精确有理数差后只做一次 `tiesToEven`；`captionDurationUs` = 精确有理数 `caption.end − caption.start` 换算成微秒后按同一 `tiesToEven` 取整），按工程画布全尺寸排字，在节目帧上绘制字幕。导出克隆上删除指定付费片段时，锚定字幕留在原时刻，不要直接走会拒绝删除的现有字幕区间编辑路径（3.9 第 5 条）。
- 不接 Flutter 字幕叠层作为节目画面，不接字幕文件烧录作为成片字幕。
- 验证：同一交付帧，预览节目帧与成片抽帧里的字幕位置、换行、字形、动效相位对照；禁止占位字用例。另补以下各项（后两项按字幕导出 v2 审核意见 8）：
  - **条目边界的有理数比较（v4，字幕导出 v3 审核意见 7）**：用条目起止不是整数微秒、以及交付帧 `frameTime(n)` 正好等于条目起点或终点的工程，核对命中按 `caption.start ≤ frameTime(n) < caption.end` 判定，且没有对条目起止另做取整；
  - **非整数帧率下的交付帧时刻**：用 30000/1001 等非整数帧率的工程，核对动效相位用的 `tUs` 是该交付帧 `frameTime(n)` 按 `tiesToEven` 取整的结果，且播放头停在两个交付帧之间时，监视器显示的字幕仍按所显示交付帧采样；
  - **监视器缩小显示**：监视器把节目帧等比缩小显示时，字幕仍来自按工程画布全尺寸排字、画进全尺寸节目帧的那一张，缩小后字幕的大小比例、换行和位移与全尺寸一致。

### 6.8 后续阶段 S5 — 变速与多轨叠加

- 在节目合成器里补变速映射和多轨合成规则；未完成前诚实拒绝，拒绝不是完成。
- 验证：变速段落时长与画面；多轨叠加画面；同一交付帧对照。

### 6.9 后续阶段 S6 — 六端落点

- 按 3.8，逐端确认能否运行同一个合成器；不能运行的端诚实失败并列入缺口，直到做到。
- 验证：按端在该端比较同一交付帧；Linux 对照不写成六端一致。云端/模拟器/Actions **不**标真机、商店、付费、I-010、I-023 通过。

### 6.10 验证总则

- 比较**同一交付帧 / 同一时刻**的预览与导出。
- 预览帧取自合成器输出的节目帧（或其合成后等比缩小），不取监视器另画的一层。
- 允许记录合成之后的编码器量化容差和代理缩小，不允许效果有无差异，也不允许用容差放过两条效果实现。
- **不要**在本工作恢复前开始写或执行全量跨平台用例目录（用户已暂停）。
- 定向验证用例可在编码阶段按阶段追加，但仍须实跑，只写不跑不算测试完成。

---

## 7. 明确不做

- 不合入 `main`。
- 不把真机、商店、付费、I-010、I-023、XD、V-024、I-060 标成通过。
- 不推倒已审字幕数据层（`bcaefb49`）与阶段 C ASS 生成器方向；不推翻字幕 v6 的条目、采样和成片字幕裁定。
- 不把未合入工作区（jiujiu wiring、art、limiter、collab、caption-motion-impl）写成共享分支已有。
- 四份 v6 审核都同意，按用户 t484u 进入编码。不合入 main。阶段 1 提交 `76da0a2e` 和未提交的阶段 2 改动先核对是否符合 v6，不直接标成完成。v5 此前已按用户 t482u 送审。
- 不按「两条消费者」继续编码；不让预览用 Flutter `Opacity` / `Transform` / 字幕叠层算效果；不让导出另写 FFmpeg filter 或字幕文件烧录解释同一效果。
- 不为了对齐把 limiter 放进默认导出；不用默认关闭的开关拿掉预览正在播放的限幅；不改写手调音量。
- 不让只作用于这一次导出的内嵌音频选项（`export-embedded-audio`）使成片多出预览没有播放的声音；不把这种差异当成允许的合成后差异。
- 不恢复/编写全量跨平台用例目录（仍暂停）。
- 不改用户 Mac，不碰 `/Users/ws/Desktop/XS`；不碰实现工作区 `/workspace/studio-preview-export-consistency-impl`。
- 不把诚实失败、计划-only（如 planCaptionBurnin）、示意画布、Linux 单端对照写成产品已一致或六端已一致。
- 不把协作逻辑纳入本像素一致性范围。
- 不通知其他 bot；何时送审由啾啾决定。
- 不把导出克隆做成第二条合成路径；不在编辑工程上删除付费资源；不擅自补全付费资源的判定规则或清单；不静默删掉指定付费资源以外的内容。
- 不把导出克隆做成编辑工程时间线的引用、视图或共享可变存储；不把「后台导出的数据取自导出克隆」理解成导出克隆不能被编辑；不擅自限定导出克隆上可以做哪些单独编辑；不让对导出克隆的编辑写回编辑工程，也不让克隆生成后对编辑工程的编辑改动这份克隆（t476u）。
- 不让一次导出任务进行中的单独编辑改变这一次任务正在生成的成片；不把任务开始使用克隆之后才发生的编辑算进这一次成片。
- 不静默删掉或前移锚定在被删付费片段上、本身不是指定付费资源的字幕；不为字幕条目边界引入第二种取整；不在导出克隆上删除指定付费片段时直接走会拒绝删除的现有字幕区间编辑路径。
- 不让导出期间的源文件或素材版本替换、字体或字体替代策略变化、限幅选择变化进入这一次导出。
- 不让预览和后台导出共用一个可变引擎或共享解码状态。
- 不把后台导出期间的监视器画面标成这次导出的成片预览；不把删除清单只记在用户看不到的地方；不让单独编辑导出克隆占用或冒充编辑工程的监视器；不发明具体按钮或界面接口名称。
- 不改写字幕 v6 正文；不按监视器显示尺寸重新排字或重新采样字幕；不用播放头的连续时间另采样字幕。
- 不把声音起点 Dart 混音写成已经是完整的共用节目声音；不把字幕绘制候选底层写成已经能画字幕。

---

## 8. 修改记录

| # | 文档 | 章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 1 | `design.md` | 全文（新建） | 无此规划设计 | 新建 v0：用户要求与完成标准、按 `73af3ce4` 重核的主预览/主导出与分项差距、目标架构选择、分项设计、入口语义、阶段顺序与验证、明确不做、自审 | 用户 t469u；流程 DEVELOPMENT-PROCESS；inventory 前序；字幕 v6 |
| 2 | `design.md` | 5 入口语义第 1 条 | 「节目监视器上已经显示的时间线效果，导出成片必须带上（在该效果已纳入 admitted 并在该平台可实现的前提下）」 | 去掉已准入前提。已准入集合不能缩小一致要求；预览已显示但未准入的效果仍是必须补齐的缺口 | 啾啾对 v0 的审核 |
| 3 | `design.md` | 6.2 阶段 1 | 未写明阶段 1 与最终一致的关系 | 写明阶段 1 完成不等于预览与导出已经一致 | 啾啾对 v0 的审核 |
| 4 | `design.md` | 4.7 多轨叠加、6.7 阶段 6 | 「规格补全前不得标完成」；「规格补全后实现」 | 本方案负责补全多轨合成规则并实现，不等待外部规格；未实现前不得标完成 | 啾啾对 v0 的审核 |
| 5 | `design.md` | 标题与状态 | v0 待审核 | 升为 v1，记录上述修订，设计审核通过，可以开始编码，产品仍不一致 | 啾啾对 v0 的审核（自审，不能代替其他 bot 同意） |
| 6 | `design.md` | 标题、文首状态 | 「规划设计 v1」；「设计审核通过，可以开始编码」 | 「规划设计 v2」；状态改为 v2 待其他 bot 审核，其他 bot 同意之前不得编码；写明 v1 的通过只是啾啾自审；阶段 1 与未提交阶段 2 继续暂停不合入；产品仍不一致。补记用户 t472u 与四份审核意见路径、v1 备份路径 | 用户 t472u；跨端、字幕导出、音频、美术设计四份审核的总结论 |
| 7 | `design.md` | 1.1 用户要求 | 只记 t469u 与 17:23 / 17:24 | 补记 t472u：不是同一条渲染管线仍可能有问题；方案需其他 bot 审核同意 | 用户 t472u |
| 8 | `design.md` | 1.2 完成标准第 2 条 | 「同一套效果语义……在产品可接受的视觉/听感等价范围内一致（允许编码器量化与分辨率代理差异……）」 | 改为「同一个合成器出帧出声」：预览与成片对应时刻必须是同一个合成器算出的节目帧和节目声音，不允许任一端再各自算效果。同一份状态写明是必要条件不是充分条件 | 跨端意见 1；音频分条 §3.1；美术设计逐条 3.1 |
| 9 | `design.md` | 1.2 完成标准第 3 条（新增） | 容差写在第 2 条里，未限定发生位置 | 编码器量化和分辨率代理只能发生在合成之后；代理只能是同一张节目帧的等比缩小；颜色空间、像素格式、透明度预乘在合成器内定一次；容差不能放过两条效果实现 | 音频分条 §1.2 第 2 条；美术设计逐条 1.2、建议第 3 点；跨端意见 1 |
| 10 | `design.md` | 1.2 完成标准第 5 条（六端） | 「某端暂时做不到时的拒绝只是尚未完成时的拒绝」 | 补：某端不能运行同一个合成器时诚实失败，失败不等于完成，不能用另一套近似合成冒充一致；Linux 对照不能写成六端一致 | 跨端意见 3 |
| 11 | `design.md` | 1.3 本步交付与非交付 | 「写出本规划设计，供啾啾审核」 | 改为修订为 v2 供其他 bot 再审；选定一个合成器并写清要补能力；逐条记录修改；非交付补「不碰未提交阶段 2」「不写成其他 bot 已同意」 | 用户 t473u；四份审核总结论 |
| 12 | `design.md` | 2.7（新增） | 无 | 补充只读核对 `c3bf3bab`：`TimelineVideoGraph` 的限制与文件头、native CPU 合成节点同时供给预览和导出、filtergraph 未执行与 `subtitles=`、音频两条路径、字幕绘制可用能力、未提交阶段 2 分叉 | 跨端意见 2；字幕导出意见 4；音频分条 §2.4、§2.3；美术设计逐条 3.2/2.4、3.2/2.3 |
| 13 | `design.md` | 3.1 | 「一份状态、一套语义、两条消费者」：节目监视器合成器和导出合成器两个盒子，只在出口写「同一效果语义」 | 「一份状态、一个合成器、两个出口」：节目合成器一次算出节目帧和节目声音；实时播放调度只显示，离线成片调度只编码；禁止预览用 Flutter `Opacity` / `Transform` / 字幕叠层，禁止导出另写 FFmpeg filter | 跨端意见 1；字幕导出意见 1；音频分条 §3.1；美术设计逐条 3.1 |
| 14 | `design.md` | 3.2 | 「把已存在的真实时间线帧路径接入产品壳节目监视器，并以同一套时间线合成契约驱动默认导出」；「实现上可以是 native graph 导出，或 filtergraph executePlan，但语义表必须同一份」 | 选定节目合成器以 native CPU 合成节点为像素起点、沿用 `TimelineVideoGraph` 的时间线采样；写明起点现在不是完整管线及限制；filtergraph 只有在同一时刻对照证明一致后才能作为后端；列出明确不选 | 跨端意见 2；字幕导出意见 4；音频分条 §3.2 第 2、3 条、§2.3；美术设计逐条 3.2 第 3 条、建议第 1、2 点 |
| 15 | `design.md` | 3.3 时间线合成契约 | 契约字段含 `sampleVisual(t)`、`export(range)`、`admittedEffects`，「与 sample 同一 admitted 效果集的成片」 | 改为「节目合成器要覆盖的效果，以及要从起点补的能力」表：剪辑、变速、多轨、变换、透明度关键帧、转场、滤镜调色、字幕、音频、limiter、背景，逐项写起点现状和待补能力；导出不再是另一个 `export(range)` 效果集 | 跨端意见 2；美术设计建议第 2 点；字幕导出意见 4 |
| 16 | `design.md` | 3.4（新增） | 无 | 合成之后的输出：节目帧定义；监视器只能显示节目帧或合成后等比缩小；导出只编码节目帧序列；验证取帧必须取自合成器输出 | 美术设计逐条 1.2、建议第 3、4 点；音频分条 §1.2 第 2 条 |
| 17 | `design.md` | 3.5（新增） | v1 只在 3.3 末尾和 4.9、4.10 写字幕契约 | 字幕在节目合成器里按交付帧命中的工程字幕条目绘制，沿用同一 `CaptionMotionSampler`；禁止预览 Flutter 排字、导出字幕文件烧录；「Studio Title」和样式预设名不进节目帧；侧车不替代；阶段 C 只生成 ASS 文本。注明与 v6「预览是界面叠加」的绘制位置差异，待字幕导出再审确认 | 字幕导出意见 4；美术设计逐条 4.9/4.10/5 |
| 18 | `design.md` | 3.6（新增） | 无 | 明确否定未提交阶段 2 的四处分叉：缩放尺寸/锚点、透明度合成、变化关键帧预览显示而导出拒绝、dissolve 契约算出而监视器不画；拒绝不是完成 | 字幕导出意见 1、2、3；音频分条「未提交阶段 2」；美术设计逐条「未提交阶段 2」；跨端意见 1、4 |
| 19 | `design.md` | 3.5 → 3.7 数据层接通 | 内容不变，编号顺延 | 内容不变，编号顺延 | — |
| 20 | `design.md` | 3.5 → 3.8 平台 | 「预览消费者方向 / 导出消费者方向」两列；Linux 写「FFmpeg executePlan 或 native 对齐」 | 改为共享合成器在六端的落点表：同一 native 合成代码在各端的构建；每端只能运行同一合成器或诚实失败；解码编码只能在合成前后；Linux 对照不写成六端一致 | 跨端意见 3 |
| 21 | `design.md` | 4 分项设计字段 | 「预览行为 / 导出行为」两列 | 「合成器内求值 / 监视器出口 / 导出出口」三列；各分项写明两端只消费合成器输出 | 四份审核对 §3.1 的意见 |
| 22 | `design.md` | 4.1 剪辑 | 导出「已有 trim/concat 能力需纳入契约」；缺口「需把 B 的采帧接进产品壳」 | 合成器按交付帧合成节目帧；缺口改为阶段 1 只对齐裁切映射，产品壳两端都未取节目合成器输出 | 跨端意见 4；音频分条「阶段 1 做法」；美术设计逐条 stage1 |
| 23 | `design.md` | 4.2 变速 | 导出「setpts/atempo 或 native retime」 | 合成器内按 `timeMap` 映射，画面声音同一映射；待实现 | 跨端意见 2 |
| 24 | `design.md` | 4.3 变换、4.4 透明度与关键帧 | 导出「同一 transform2d 进入成片」「同一采样写入成片」 | 由合成器在 native 节点里作用并放回原画布；监视器不得再用 Flutter `Transform` / `Opacity`，导出不得另写 `scale` / `colorchannelmixer`；变化关键帧不能一边显示一边拒绝 | 字幕导出意见 1、2；音频分条「未提交阶段 2」；美术设计逐条「未提交阶段 2」 |
| 25 | `design.md` | 4.5 转场 | 导出「同一转场进入成片（native dissolve 或 xfade 等与契约一致的实现）」 | 转场进度由合成器按交付帧算并画进节目帧；导出不得另走 filtergraph `xfade`，除非对照一致后作为后端；记未提交阶段 2 的 dissolve 分叉 | 字幕导出意见 3；跨端意见 2 |
| 26 | `design.md` | 4.6 滤镜 / 调色 | 「预览节目监视器要能打开同款预览」 | 精修若保留，必须由同一合成器在两个出口同样处理；filtergraph `lut3d` 与 native 是否一致无法判断 | 美术设计逐条 3.2/2.3；跨端意见 2 |
| 27 | `design.md` | 4.7 多轨叠加 | 「实现预览与导出同一合成」 | 在节目合成器里实现多轨合成，两端消费同一节目帧 | 跨端意见 2；美术设计建议第 2 点 |
| 28 | `design.md` | 4.8 音频 | 导出「同一增益/淡化/限幅进入成片默认路径」 | 节目声音由同一个音频求值产出；增益和淡化必须对齐；新增 limiter 规则：V-024 通过前不进默认导出，通过后可选、默认关闭；按同一个用户选择决定是否限幅；不为对齐放进默认导出；不用默认关闭开关拿掉预览限幅；不改写手调音量 | 音频分条 §4.8、§6.5 |
| 29 | `design.md` | 4.9 静态字幕、4.10 字幕动效 | 预览「叠加在节目画面上」「Sampler 驱动监视器叠加」；导出「成片烧录」「如 ASS 烧录路径」 | 字幕由合成器在节目帧上绘制；预览不另用 Flutter 排字；导出不另用字幕文件 / libass；阶段 C ASS 不是绘制路径 | 字幕导出意见 4；美术设计逐条 4.9/4.10/5 |
| 30 | `design.md` | 5 入口语义 | 6 条 | 新增第 3 条 limiter 按同一个用户选择；第 5 条补「样式预设名」「不能画进节目帧」 | 音频分条 §6.5；字幕导出意见 4 |
| 31 | `design.md` | 6 开头 | 「审核通过前不进入编码」 | 「v2 待其他 bot 审核。其他 bot 同意之前不进入编码」；阶段 1 与未提交阶段 2 继续暂停不合入 | 四份审核对请审问题 3 的结论 |
| 32 | `design.md` | 6.2 阶段 1 | 「将 B 路采帧接到节目监视器」「默认导出继续/对齐 trim 语义」 | 改为记录阶段 1 已做且暂停不合入；写明它只共用快照与 source 映射，不是同一合成器，不是 v2 通过依据 | 跨端意见 4；音频分条「阶段 1 做法」；美术设计逐条 stage1 |
| 33 | `design.md` | 6.3 阶段 2 | 「已准入画面效果对齐」「默认导出改为执行契约（native 或 executePlan）」 | 改为记录未提交阶段 2 是已否定的分叉，暂停不合入；后续改为「后续阶段 S1」 | 字幕导出意见 1–3、5；音频、美术设计「未提交阶段 2」 |
| 34 | `design.md` | 6.4–6.9（新后续阶段 S1–S6） | 阶段 3–7：滤镜转场、音频、字幕产品接线、变速多轨、六端适配 | 后续阶段 S1 把节目合成器接到两个出口；S2 滤镜调色与其他转场；S3 节目声音同一求值与 limiter 同一选择；S4 字幕在合成器内绘制；S5 变速与多轨；S6 六端落点 | 四份审核总结论；音频分条 §6.5；跨端意见 3 |
| 35 | `design.md` | 6.9 → 6.10 验证总则 | 「允许记录编码器量化容差，不允许效果有无差异」 | 补：预览帧取自合成器输出；容差只限合成之后；不能用容差放过两条效果实现 | 美术设计建议第 4 点；音频分条 §1.2 第 2 条 |
| 36 | `design.md` | 7 明确不做 | 9 条 | 补：不标 V-024/I-060 通过；其他 bot 同意前不编码不合入；不按两条消费者继续；不让预览 Flutter 算效果、导出另写 filter；limiter 两条禁止；Linux 单端对照不写成六端一致；不通知其他 bot | 四份审核总结论；音频分条 §6.5；跨端意见 3 |
| 37 | `design.md` | 9 自审 | 9.4「设计审核通过，可以开始编码」 | 改为「自审与送审状态」：v2 待其他 bot 审核，啾啾自审不能代替其他 bot 同意；列出待其他 bot 再审的点与仍为缺口的项 | 用户 t472u；四份审核总结论 |
| 38 | `design.md` | 3.2 理由第 3 条、3.4 第 2 条 | 「属于合成之后的代理」「现在的 128 上限是合成后的缩小……在此之前不写成无差异」 | 改为：128 上限的位置在合成之后，但缩小同时做 YUV→RGBA 转换，是否带来额外颜色差异尚未对照，不写成已证明无差异的代理 | 上次 v2 草稿列出的未完成项 1 |
| 39 | `design.md` | 3.2「声音部分的起点」（新增） | 未说明声音部分的起点是否选定 | 写明声音部分以哪条现有音频实现为起点尚未选定：导出音频走 native 解码加 Dart `AudioBus`，预览播放走 Pulse 适配器，没有找到两边共用的音频效果求值；待音频再审 | 上次 v2 草稿列出的未完成项 2 |
| 40 | `design.md` | 6.3–6.9 | 后续阶段编号为阶段 A–F，其中「阶段 C」与字幕动效的「阶段 C」重名 | 改为「后续阶段 S1–S6」，并写明避免与字幕动效阶段 C 重名 | 上次 v2 草稿列出的未完成项 3 |
| 41 | `design.md` | 文首、9.4 | 「这一点需要字幕导出在再审时确认」 | 改为「这一点尚未确认，需要字幕导出在再审时确认」，不写成已确认 | 上次 v2 草稿列出的未完成项 4 |
| 42 | `design.md` | 文首用户要求、1.1 用户要求 | 只记 t469u、t472u | 补记 t474u 原文，并写入：导出开始时克隆时间线、后台导出只读克隆、互相不写回；克隆是导出开始时的快照，未删除时效果与快照一致且由同一合成器出帧，克隆不是第二条合成路径；付费资源只在导出克隆上删除；删除要能说明、不能扩大、不能静默删别的；删除范围以用户或既有规则指定的付费资源为限，判定不在本次补全，未指定时不删除 | 用户 t474u |
| 43 | `design.md` | 1.2 完成标准第 8 条（新增） | 无对照基准说明 | 对照基准是导出开始时的快照；唯一允许的内容差异是导出克隆上已说明的指定付费资源删除 | 用户 t474u |
| 44 | `design.md` | 3.1、3.9（新增） | 图中只有「工程/草稿时间线状态 → 规范化时间线快照」 | 3.1 补「快照来源（t474u）」；新增 3.9「导出克隆时间线与快照来源」：后台导出只读克隆、互相隔离、克隆是输入来源不是第二条合成路径、只在克隆上删除指定付费资源、删除清单可说明、判定不补全、现状待实现 | 用户 t474u |
| 45 | `design.md` | 5 入口语义第 8 条（新增）、7 明确不做 | 无 | 第 5 节新增导出克隆付费资源删除条目；第 7 节补：不把导出克隆做成第二条合成路径、不在编辑工程上删除、不擅自补全付费判定、不静默删指定以外内容 | 用户 t474u |
| 46 | `design.md` | 9.3、9.5 | 缺口 9 条；待再审 5 点 | 缺口补导出克隆待实现、声音起点未选定；待再审补声音起点（待音频再审）和导出克隆时间线（t474u） | 用户 t474u；上次未完成项 2 |
| 47 | `docs/studio/CURRENT-PROGRESS.md` | 「时间线预览与导出一致」 | 「方案尚未改成同一合成器」 | 记录 v2 已写入同一合成器，并写入导出克隆时间线与只在克隆上删除付费资源；待其他 bot 再审；编码仍暂停；产品仍不一致 | 用户 t473u、t474u |
| 48 | 文首标题与状态 | 「规划设计 v2」；「v2，待其他 bot 审核」 | 「规划设计 v3」；状态改为 v3 待其他 bot 再审，其他 bot 同意之前不得编码；写明 v2 审核结果：美术设计同意附建议，跨端、音频、字幕导出不同意按现状进入编码；阶段 1 与未提交阶段 2 继续暂停不合入；产品仍不一致 | 四份 v2 审核的总结论 |
| 49 | 文首流程、基线、审核意见、备份 | 流程「v2 仍在……」；基线只记 `73af3ce4`、`c3bf3bab`；审核意见只列 v1 审核；只有 v1 备份 | 流程改为 v3；基线补 v3 只读核对 `186f68c8` 及音频、README、`time.dart`、`caption_motion.dart`；新增「v2 审核意见（v3 的依据）」四份路径，v1 审核改为「v2 的依据」；新增 v2 备份 `design.v2-before-v3.bak` | 用户要求每次调整方案都记录 |
| 50 | 文首字幕 v6 关系 | 「这一点尚未确认，需要字幕导出在再审时确认」 | 记录字幕导出 v2 审核意见 3 的确认：字幕在合成器内绘制；列出继续有效的 v6 裁定（条目、同一 `CaptionMotionSampler`、静态字幕、占位字、侧车、开关）和被取代的绘制位置几句（v6 3.6、4.1、5.3、4.3）；v6 正文尚未改写，改写前以合成器内绘制为准；本稿不改 v6 正文 | 字幕导出 v2 审核意见 3 |
| 51 | 1.2 完成标准第 8 条、第 9 条（新增） | 第 8 条只说快照固定时间线 | 第 8 条补：快照固定各片段引用的媒体版本、工程字幕条目和字幕绘制所用字体及字体替代策略；新增第 9 条：同一个合成器指同一份合成实现，预览与后台导出各自独立执行和解码状态 | 跨端 v2 审核意见 4、5；字幕导出 v2 审核意见 7 |
| 52 | 1.3 本步交付与非交付 | 「把规划设计从 v1 修订为 v2……」 | 改为从 v2 修订为 v3，按四份 v2 审核意见补写；非交付补「不改写字幕 v6 正文」 | 四份 v2 审核 |
| 53 | 2.7 音频 | 「导出音频：native `prepareAudioAsync` 解码 PCM，由调用方按 1024 帧块跑 Dart `AudioBus`……」「预览播放：native `pulse_playback.inc` 是 Linux PulseAudio 异步适配器」「没有核对到一条预览和导出共用的音频效果求值」 | 改正：Foundation `playTimeline`（`studio_sdk.dart` 2339 行）和导出（2659 行）都先调用 `prepareAudioAsync`，`_prepareAudio` 用 Dart `AudioBusGraph` / `mix48k` 混音写出 `mix.f32`；Pulse 只打开混好的 PCM 文件，是 Linux 播放出口，不是另一套效果求值。列出源码核对到的缺口：片段增益和淡化没有进入混音（`clip_gain.dart` 存在但 `_prepareAudio` 未调用）、重叠片段 `AUDIO_SEGMENT_RANGE`、单次 120 秒 `AUDIO_EXPORT_DURATION_LIMIT`、没有 limiter 只给 `CLIPPING_RISK`、不在产品壳主路径 | 音频 v2 审核分条 §2.7、结论；源码只读核对 `186f68c8` |
| 54 | 2.8（新增） | 无 | 补充只读核对：README 同一引擎并发 `RESOURCE_BUSY`、不共享解码状态；`FrameRate.frameTime` 精确有理数；`TimelineVideoPoint.sourceVersion`；`CaptionMotionSampler` 内部向零截断到毫秒；`CaptionCanvas`；字幕绘制候选底层 | 跨端 v2 审核意见 4、5；字幕导出 v2 审核意见 4、5、6 |
| 55 | 3.1 | 两个出口未说明是否共用引擎实例 | 新增「同一个合成器」的含义：同一份合成代码和同一套效果求值，不是共用一个可变引擎；预览和后台导出各自独立的执行状态和解码状态，互不占用；引 README `RESOURCE_BUSY` | 跨端 v2 审核意见 5 |
| 56 | 3.2「声音部分的起点」 | 「声音部分的起点（尚未选定，待音频再审）」：没有找到两边共用的音频效果求值 | 选定 Dart 混音 `prepareAudioAsync` / `AudioBusGraph` / `mix48k` 为节目声音求值起点；Pulse 只播放混好的 PCM，filtergraph `volume` / `afade` 不选；写明起点现在不完整：片段增益和淡化未进入、重叠片段拒绝、单次 120 秒、没有 limiter、不在产品壳主路径；补齐之前不能写成完整的共用节目声音 | 音频 v2 审核分条 §3.2、结论 |
| 57 | 3.3 表：字幕、音频增益/淡化、limiter 行；字幕绘制候选底层 | 字幕「按播放头/交付帧命中」；音频起点现状「导出：native 解码 + Dart `AudioBus`；预览播放：Pulse 适配器」；候选底层只写待实现 | 字幕改为按交付帧 `n` 命中、采样时间只由交付帧决定、按工程画布全尺寸排字；音频起点现状改为共用的 Dart 混音及其缺口，待补片段增益淡化、重叠、120 秒；limiter 补用户打开时在同一音频求值里施加；候选底层保持候选，排字/绘制/替代在合成器内做一次 | 字幕导出 v2 审核意见 4、5、6；音频 v2 审核分条 §3.3、§4.8 |
| 58 | 3.4 第 5 条（新增） | 无 | 字幕排字、换行和 `CaptionCanvas` 按工程画布全尺寸，画进全尺寸节目帧；监视器等比缩小在之后 | 字幕导出 v2 审核意见 5 |
| 59 | 3.5 第 1 条 | 「按播放头或交付帧命中的工程字幕条目绘制，`caption.startUs ≤ t < caption.endUs`」 | 改为按交付帧 `n` 命中；命中式写 `caption.startUs ≤ tUs < caption.endUs` | 字幕导出 v2 审核意见 4 |
| 60 | 3.5 第 2 条（新增，原第 2 条采样顺延为第 3 条） | 未写 `t` 怎样由交付帧得到，未写取整规则；写「按播放头或交付帧命中」 | 新增：字幕命中和 `CaptionMotionSampler` 的 `t` 只由交付帧 `n` 决定，`t` 取该交付帧起始时刻 `frameTime(n)`；取整规则只定一种——`tUs` 为 `t` 换算成微秒后按 `Rounding.tiesToEven` 取整的整数微秒；命中左闭右开；`localTimeUs = tUs - caption.startUs`；采样器内部向零截断到毫秒，两个出口都经过同一采样器；播放头只选择显示哪一个交付帧（`frameIndex(p, Rounding.floor)`），不用播放头连续时间另采样字幕 | 字幕导出 v2 审核意见 4 |
| 61 | 3.5 第 4–9 条 | 原编号 3–8 | 编号顺延，内容不变 | — |
| 62 | 3.5 第 10 条（新增） | 无 | 字幕排字、换行和 `CaptionCanvas` 按工程画布全尺寸计算，画进全尺寸节目帧；监视器等比缩小在之后，不能用显示尺寸重新排字、换行或采样 | 字幕导出 v2 审核意见 5 |
| 63 | 3.5 第 11 条（新增） | 无 | 排字、字形绘制和缺字体替代都在节目合成器内做一次，两个出口共用；缺字体替代沿用 v6 的 `AssFontLayoutPolicy` 和 `ASS_LAYOUT_MAY_CHANGE`；候选底层保持候选；某端没有绘制能力时诚实失败，失败不是完成 | 字幕导出 v2 审核意见 6 |
| 64 | 3.5 第 12 条（新增） | 无 | 记录字幕导出确认合成器内绘制；继续有效与被取代的 v6 内容；v6 正文尚未改写 | 字幕导出 v2 审核意见 3 |
| 65 | 3.9 第 2 条 | 快照固定时间线语义，包括工程字幕条目与动效、同一个用户限幅选择；未写媒体版本、字体 | 补三条：固定导出开始时各片段引用的媒体版本（含 `sourceVersion`），导出期间替换源文件或素材版本不得改变这一次导出；固定导出开始时的工程字幕条目、按条目动效、当时用于字幕绘制的字体和字体替代策略，之后字体变化不得改变这一次导出，付费字体若属指定付费资源只在克隆上处理并列入删除说明；限幅选择随导出开始时快照固定 | 跨端 v2 审核意见 4；字幕导出 v2 审核意见 7；音频 v2 审核分条 §3.9 |
| 66 | 3.9 第 3 条 | 「两边都交给同一个节目合成器出帧出声」 | 补：同一个节目合成器指同一份合成代码和同一套效果求值，不指同一个可变引擎；两个出口各自独立执行和解码状态 | 跨端 v2 审核意见 5 |
| 67 | 3.9 第 5 条 | 「删除了哪些资源要能说明。导出结果要能列出……」；未规定删除后其余内容的时间位置 | 补：删除清单要在导出结果或任务条上让用户看到；删除指定付费片段后其余内容的时间位置采用**留空，不前移**，同一时刻其余画面和声音不变，成片时长不变；写明这是本方案的选择，待其他 bot 再审确认；若以后改成前移，时间结构变化必须列入删除说明，且不能扩大到未指定资源；不发明付费资源判定规则 | 美术设计 v2 审核建议；跨端 v2 审核意见 6 |
| 68 | 3.9 第 7 条（新增） | 无 | 后台导出期间，监视器仍显示正在编辑的工程，不能标成这次导出的成片预览；查看这次导出的成片以导出结果为准 | 美术设计 v2 审核建议 |
| 69 | 3.9 第 8 条（新增） | 无 | 预览和后台导出各自持有独立的执行状态和解码状态，互不占用，不共享解码状态；引 README `RESOURCE_BUSY`；分配方式待实现 | 跨端 v2 审核意见 5 |
| 70 | 3.9 第 9 条（原第 7 条） | 现状：快照固定方式、删除清单记录方式待实现；等其他 bot 再审 v2 | 编号顺延；现状补媒体版本、字幕条目、字体与替代策略、限幅选择的固定，删除清单展示，留空呈现，执行与解码状态隔离都待实现；改为等其他 bot 再审 v3 | 四份 v2 审核 |
| 71 | 3.9 示意图 | 「实时播放调度 ──► 同一个节目合成器 ◄── 离线成片调度」 | 导出克隆标注固定内容；两个调度各标「独立执行/解码状态」，都接到「同一份合成代码、同一套效果求值」 | 跨端 v2 审核意见 4、5 |
| 72 | 4.8 音频 | 缺口「导出音频走 native 解码 + Dart `AudioBus`，预览播放走 Pulse 适配器；没有核对到共用的音频效果求值」 | 合成器内求值补起点为 Dart 混音，Pulse 只播放混好的 PCM；缺口改为起点 Dart 混音的五项不完整 | 音频 v2 审核分条 §2.7、§3.2、§3.3 |
| 73 | 4.8 limiter 规则第 4、5 条（新增，原第 4–6 条顺延为 6–8） | limiter 规则 6 条，未写施加位置和快照固定 | 新增第 4 条：用户打开时 limiter 在同一个音频求值里施加，位于总线混音之后，预览和导出都用这一份结果；新增第 5 条：限幅选择随导出开始时快照固定。默认仍关闭 | 音频 v2 审核分条 §4.8、§6.6、§3.9 |
| 74 | 4.9 静态字幕、4.10 字幕动效 | 合成器内求值「按交付帧命中」「`localTimeUs = t - caption.startUs`」 | 补：`t` = 交付帧 `n` 起始时刻 `frameTime(n)`，按 `tiesToEven` 取整为 `tUs`；按工程画布全尺寸排字和 `CaptionCanvas`；排字、字形绘制和缺字体替代在合成器内做一次 | 字幕导出 v2 审核意见 4、5、6 |
| 75 | 5 入口语义第 8 条、第 9 条（新增） | 第 8 条「删除清单要能说明」 | 第 8 条补删除清单在导出结果或任务条上让用户看到，删除后留空不前移、待再审确认；新增第 9 条：后台导出期间监视器仍显示编辑工程，不能标成这次导出的成片预览 | 美术设计 v2 审核建议；跨端 v2 审核意见 6 |
| 76 | 6 开头、6.1 | 「v2 待其他 bot 审核」；阶段 0 输入只写规范化时间线快照 | 改为「v3 待其他 bot 再审」；阶段 0 补输入快照带导出克隆固定的媒体版本、字幕条目、字体及替代策略，两个出口独立执行和解码状态 | 四份 v2 审核 |
| 77 | 6.4 后续阶段 S1 | 未写 S1 与字幕、声音一致的关系 | 补：S1 完成不表示带字幕的时间线已经一致，也不表示节目声音已经一致 | 字幕导出 v2 审核意见 8 |
| 78 | 6.6 后续阶段 S3 | 「让实时播放和离线成片都使用节目合成器的同一份节目声音；对齐片段增益和淡化」 | 补：以 Dart 混音为起点，补齐片段增益淡化、重叠片段、单次 120 秒；Pulse 只作为 Linux 播放出口 | 音频 v2 审核结论 |
| 79 | 6.7 后续阶段 S4 | 验证「同一交付帧……字幕位置、换行、字形、动效相位对照；禁止占位字用例」 | 验证补两项：非整数帧率下的交付帧时刻（`tUs` 为 `frameTime(n)` 按 `tiesToEven` 取整，播放头在两交付帧之间时仍按所显示交付帧采样）；监视器缩小显示时字幕仍来自全尺寸节目帧 | 字幕导出 v2 审核意见 8 |
| 80 | 7 明确不做 | 末条为导出克隆相关禁止 | 补：不让导出期间媒体版本、字体或替代策略、限幅选择变化进入这一次导出；不共用一个可变引擎或共享解码状态；不把后台导出期间监视器标成成片预览；不把删除清单藏起来；不改写字幕 v6 正文；不按显示尺寸重排字幕；不用播放头连续时间另采样字幕；不把 Dart 混音写成完整共用节目声音；不把候选底层写成已能画字幕 | 四份 v2 审核 |
| 81 | 9.2、9.3、9.4、9.5、9.6 | 9.2 写 v2 待审核；9.3 缺口 11「声音起点尚未选定」；9.4 收紧「尚未确认」；9.5 待再审 6 点；9.6「已由 v1 修订为 v2」 | 改为 v3 待再审；缺口 10 补媒体版本、字体、删除清单展示、留空、执行状态隔离；缺口 11 改为声音起点已选定 Dart 混音但起点不完整；9.4 改为字幕导出已确认收紧，v6 正文尚未改写；9.5 改为 v3 待再审的点；9.6 改为 v3 送审结论 | 四份 v2 审核 |
| 82 | `docs/studio/CURRENT-PROGRESS.md` | 「时间线预览与导出一致」最新一条：四个其他 bot 都已审 v2，下一步改成 v3 | 新增一条：方案已从 v2 修订为 v3 并记录提交号；逐条写明各审核意见落在哪一节；v3 待其他 bot 再审，本次未通知其他 bot；编码继续暂停；阶段 1 与未提交阶段 2 继续暂停不合入；产品仍不一致 | 用户要求每次调整方案都记录 |
| 83 | `design.md` | 3.9 第 5 条 | 「它有三条限制」 | 改为「它有下列限制」。通读核对时发现：v3 在第 5 条下新增了删除清单可见、留空不前移等条目后，仍沿用 v2 的「三条」措辞，与现有条目数不符 | 通读核对（完成 v3 剩余步骤） |
| 84 | `design.md` | 文首用户要求 | 只记 t469u、t472u、t474u、t476u | 补记用户 t478u「你用skill重写规划」，并写明按 `brainstorming` 整理的设计稿和按 `writing-plans` 写的实施计划的路径；两份以 v4 为准，不执行，其他 bot 同意 v4 之前不得编码 | 用户 t478u |
| 85 | `design.md` | 1.1 用户要求、1.2 完成标准第 1 条 | 1.1 的 t474u 条目写「后台导出只读这份克隆」「没有做导出侧删除时」；第 1 条写「在导出克隆上删除指定付费资源之前，克隆与该快照是同一份状态」 | 1.1 改为「后台导出的数据取自这份克隆，不取自正在继续编辑的工程」，并注明 v3 原句只说明取数来源、不表示克隆不能被编辑；「没有做导出侧删除时」改为「克隆没有被单独编辑时」；新增 t476u 原文及写入条目：核心是导出克隆的数据独立性，克隆是独立的时间线数据副本，不是引用、视图或共享可变存储；克隆可以单独编辑，两边编辑互不影响；删除指定付费资源是单独编辑的一种；一致的对照分开写。第 1 条同步改为按克隆是否被单独编辑区分 | 用户 t476u |
| 86 | `design.md` | 1.2 完成标准第 8 条 | 「对照基准是导出开始时的快照」；「唯一允许的内容差异是在导出克隆上删除的、由用户或既有规则指定的付费资源」 | 改为「一致的对照按导出克隆是否被单独编辑分开写」：成片由同一个节目合成器根据导出克隆在被这次导出使用时的内容算出；编辑工程的监视器显示编辑工程；克隆被单独编辑过时两者可以不同，差异必须能列出、不能写回编辑工程、不能成为两边各自算效果的理由；克隆没有被单独编辑时它仍是导出开始时的快照，成片必须与该快照在监视器上的效果一致；单独编辑包括删除指定付费资源但不以删除为限 | 用户 t476u |
| 87 | `design.md` | 1.3 本步交付 | 「把规划设计从 v2 修订为 v3……」 | 改为从 v3 修订为 v4，按 t476u 写清导出克隆的数据独立性和可单独编辑，并补写音频、字幕导出两份 v3 审核要补的设计点 | 用户 t476u；音频 v3、字幕导出 v3 |
| 88 | `design.md` | 2.7 音频、2.9（新增） | 2.7 只写片段增益和淡化没有进入混音，片段数上限 128 只在缺口里顺带记录 | 2.7 补：`officialClipGain` 无音量关键帧时给静态 `gainDb`、有音量关键帧时给 `GainEnvelope`（`hold` / `linear`），两者都没进入这条混音；片段数上限 128 列入补齐。新增 2.9 只读源码核对：`officialClipGain`、`compileOfficialMixInputs`（共享分支上只有测试调用）、`_prepareAudio` 不传增益或包络、`audio_pipeline.dart` 第 22 行 `AUDIO_SEGMENT_LIMIT`、`caption.dart` 的有理数 `timelineRange` 和 `anchorKind` | 音频 v3 审核；字幕导出 v3 审核意见 6、7 |
| 89 | `design.md` | 3.1「快照来源」 | 「后台导出只读这份导出克隆」；「没有导出侧删除时……」 | 改为「后台导出的数据取自这份导出克隆，不取自正在编辑的工程」，注明 v3 原句只说明取数来源、不表示克隆不能被编辑；写明导出克隆是独立的时间线数据副本、可以单独编辑、不是第二条合成路径；克隆被单独编辑后成片按克隆在被这次导出使用时的内容算出 | 用户 t476u |
| 90 | `design.md` | 3.2「声音部分的起点」、3.3 音频行 | 起点缺口只列片段增益和淡化、重叠片段、单次 120 秒、没有 limiter、不在产品壳主路径 | 补：`officialClipGain` 的静态增益和音量关键帧包络没有进入混音；片段数上限 128（`AUDIO_SEGMENT_LIMIT`）列入补齐；写明同一个音频求值要施加静态增益和音量关键帧包络，片段数上限去掉或放宽前诚实失败，失败不算完成 | 音频 v3 审核 |
| 91 | `design.md` | 3.5 第 1、2、3 条、第 13 条（新增） | 命中写 `caption.startUs ≤ tUs < caption.endUs`；采样写 `localTimeUs = tUs - caption.startUs`；没有写有理数的条目起止怎样判定边界 | 命中改为按精确有理数比较 `caption.start ≤ frameTime(n) < caption.end`；采样的 `localTimeUs` 取精确有理数 `frameTime(n) − caption.start` 换算成微秒后按同一 `Rounding.tiesToEven` 取整；新增第 13 条：选定有理数直接比较，不为条目边界引入第二种取整，并写命中与采样的边界一致性 | 字幕导出 v3 审核意见 7 |
| 92 | `design.md` | 3.9 标题、第 1 条 | 标题只写 t474u；第 1 条「后台导出只读这份『导出克隆』，不读正在继续编辑的工程」；「导出侧对克隆做的改动，也不会写回编辑工程」 | 标题加上 t476u 并引用 t476u 原文；第 1 条改为「后台导出的数据取自这份『导出克隆』，不取自正在继续编辑的工程」，新增「只读」的含义、核心是导出克隆的数据独立性（独立的时间线数据副本，不是引用、视图或共享可变存储）、导出克隆可以单独编辑（对克隆的编辑只改克隆，克隆生成后对编辑工程的编辑不改克隆） | 用户 t476u |
| 93 | `design.md` | 3.9 第 2 条 | 快照固定媒体版本、字幕与字体、限幅选择 | 新增「片段增益与音量关键帧包络」：导出开始时的快照和导出克隆固定导出开始时 `officialClipGain` 的静态增益和音量关键帧包络 | 音频 v3 审核 |
| 94 | `design.md` | 3.9 第 3、4、5 条 | 第 3 条「在导出克隆上没有做导出侧删除时」；第 4 条「付费资源只在导出克隆上删除」；第 5 条「这是用户允许的、只发生在导出克隆上的差异」，「删除清单」 | 第 3 条改为按克隆是否被单独编辑写，并写明克隆的数据独立不等于另有一套合成；第 4 条改为「导出克隆上的单独编辑，包括删除指定付费资源」，删除是单独编辑的一种而不是唯一允许的编辑，不限定编辑种类；第 5 条改为「导出克隆上的单独编辑是用户允许的、只发生在导出克隆上的差异」，删除清单扩展为单独编辑清单，仍在导出结果或任务条上让用户看到 | 用户 t476u；美术设计 v2 审核的建议 |
| 95 | `design.md` | 3.9 第 5 条 留空、不前移 | 「这是本方案的选择，待其他 bot 再审确认。」 | 改为「留空、不前移已由四份 v3 审核确认」，列出美术设计、跨端、音频、字幕导出四份 v3 审核的原话；新增「锚定在被删片段上的字幕」：锚定在被删付费片段上、本身不是指定付费资源的字幕不静默删除、不前移，留在原来的时间线时刻 | 四份 v3 审核；字幕导出 v3 审核意见 6 |
| 96 | `design.md` | 3.9 第 6、7、9 条、图 | 第 6 条「完成标准的对照基准」只对照导出开始时快照，只把已说明的删除排除；第 7 条写删除清单；第 9 条「等其他 bot 再审 v3」；图写「只在这里可删除指定的付费资源」「待再审确认」「导出侧改动不写回编辑工程」 | 第 6 条改为「一致的对照按导出克隆是否被单独编辑分开写」四条加对照排除规则；第 7 条改为单独编辑清单；第 9 条补独立副本保存方式、单独编辑方式、增益与包络固定、锚定字幕留在原时刻，改为等 v4 再审；图改为导出克隆是独立的时间线数据副本、此后两边编辑互不影响、可以单独编辑（删除是其中一种，不限定编辑种类）、留空不前移已由四份 v3 审核确认、后台导出的数据取自这里 | 用户 t476u；四份 v3 审核；音频 v3；字幕导出 v3 |
| 97 | `design.md` | 4.8 音频 | 合成器内求值「片段增益/淡化」；缺口未列音量关键帧和片段数上限 | 合成器内求值补音量关键帧包络，写明同一个音频求值施加 `officialClipGain` 的静态增益和音量关键帧包络；新增「音量关键帧」行：预览听得到的音量关键帧变化成片必须带上，快照和克隆固定这份包络；缺口补音量关键帧包络未进入混音、片段数上限 128 | 音频 v3 审核 |
| 98 | `design.md` | 4.9 静态字幕、4.10 字幕动效 | 命中和采样用 `tUs`、`caption.startUs` | 命中改为按精确有理数 `caption.start ≤ frameTime(n) < caption.end`；采样改为由有理数差按 `tiesToEven` 取整（3.5 第 13 条） | 字幕导出 v3 审核意见 7 |
| 99 | `design.md` | 5 入口语义第 8 条 | 「导出克隆上的付费资源删除（t474u）」；「删除后其余内容留空、不前移，这是本方案的选择，待再审确认」 | 改为「导出克隆的数据独立性与单独编辑（t474u、t476u）」，写独立副本、可单独编辑、两边编辑互不影响、删除是单独编辑的一种；留空不前移改为已由四份 v3 审核确认；补锚定字幕留在原时刻 | 用户 t476u；四份 v3 审核；字幕导出 v3 审核意见 6 |
| 100 | `design.md` | 6 开头、6.1、6.6、6.7 | 6 开头「v3 待其他 bot 再审」；6.1 输入快照未列增益包络；6.6 补齐未列音量关键帧和片段数上限；6.7 未写条目边界判定 | 6 开头改为 v4 待其他 bot 再审；6.1 补输入快照带上 `officialClipGain` 静态增益与音量关键帧包络，导出输入来自独立的导出克隆；6.6 补同一个音频求值施加静态增益与音量关键帧包络、片段数上限 128 列入补齐、未做到前诚实失败不算完成，验证补音量关键帧和超 128 片段用例；6.7 补条目边界按精确有理数比较及对应验证；6.7「另补两项」改为「另补以下各项」 | 用户 t476u；音频 v3；字幕导出 v3 审核意见 7 |
| 101 | `design.md` | 7 明确不做 | 「其他 bot 同意 v3 之前不编码」；导出克隆相关禁止只写不做成第二条合成路径等 | 改为「其他 bot 同意 v4 之前不编码」；新增：不把导出克隆做成引用、视图或共享可变存储，不把取数来源理解成克隆不能被编辑，不擅自限定单独编辑种类，不让两边编辑互相影响；不静默删掉或前移锚定在被删付费片段上的字幕，不为条目边界引入第二种取整 | 用户 t476u；字幕导出 v3 |
| 102 | `design.md` | 9.2、9.3、9.5、9.6 | 9.2 写 v3 待再审；9.3 缺口 10、11 未列独立副本、音量关键帧、片段数上限；9.5 为 v3 待再审点，留空「待再审确认」；9.6 为 v3 送审结论 | 9.2 改为 v4 待再审并记录四份 v3 审核结果，不把任何一份写成已同意 v4；9.3 缺口补导出克隆作为独立副本与单独编辑、音量关键帧包络、片段数上限 128、锚定字幕；9.5 改为 v4 待再审的点 A–I，留空改为已由四份 v3 审核确认；9.6 改为 v4 送审结论，写明尚未送审 | 用户 t476u；四份 v3 审核 |
| 103 | `docs/studio/CURRENT-PROGRESS.md`、`docs/studio/preview-export-consistency/` | 「时间线预览与导出一致」一节、审核文件目录 | 进度文档最新一条记美术设计和跨端同意 v3，字幕导出和音频的 v3 审核尚未记入；共享仓库没有 `review-audio-v3.md`、`review-字幕导出-v3-20261208.md` | 进度文档新增一条：v4 已补完，写明 t476u、音频和字幕导出 v3 意见的落点、留空已确认；复制两份 v3 审核进共享仓库；记录 t478u 用 skill 重写规划及两份新文档路径；v4 尚未送审，编码继续暂停，产品仍不一致 | 用户 t476u、t478u；音频 v3；字幕导出 v3 |
| 104 | `design.md` 9.6、按 `brainstorming` 整理的设计稿、`docs/studio/CURRENT-PROGRESS.md` | 送审状态 | v4 待其他 bot 再审，尚未送审 | 用户 t480u 要求 v4 一致性方案送审。已在 Studio开发 群请跨端、字幕导出、音频、美术设计再审 v4。其他 bot 同意之前不得编码 | 用户 t480u |
| 105 | `docs/studio/preview-export-consistency/review-字幕导出-v4-20261210.md`、`docs/studio/CURRENT-PROGRESS.md` | 审核记录 | 共享仓库没有字幕导出的 v4 审核 | 复制字幕导出 v4 审核进共享仓库。结论：同意 v4 的设计，附两条不阻止同意的实现注意（导出克隆上删除指定付费片段不要直接走 `applyCaptionIntervalEdit`；3.5 第 13 条「负值只可能来自取整」不准确但不影响规则）。v4 正文这次不改，等其余三份 v4 审核一起处理。不把其他 bot 写成已同意 v4 | 字幕导出 v4 审核 |
| 106 | `docs/studio/preview-export-consistency/review-字幕导出-v4-20261210.md`、`docs/studio/CURRENT-PROGRESS.md` | 审核记录 | 共享仓库里的字幕导出 v4 审核还没有后来的补充 | 用字幕导出更新后的 v4 审核覆盖共享副本。补充：同意 `localTimeUs` 按有理数差只做一次 `tiesToEven`；意见 D 建议把「条目时长同理」展开为 `caption.end − caption.start` 换算成微秒后按 `tiesToEven` 取整。字幕导出仍同意 v4。v4 正文这次不改 | 字幕导出 v4 审核补充 |
| 107 | `docs/studio/preview-export-consistency/review-art-design-v4-20261210.md`、`docs/studio/CURRENT-PROGRESS.md` | 审核记录 | 共享仓库没有美术设计的 v4 审核 | 复制美术设计 v4 审核进共享仓库。结论：同意 v4 的设计，附一条不阻止同意的注意（没有写用户从哪里打开导出克隆，也没有写编辑克隆时如何标明这是导出克隆；不能占用或冒充编辑工程的监视器）。v4 正文这次不改。不把跨端、音频写成已同意 v4 | 美术设计 v4 审核 |
| 108 | `docs/studio/preview-export-consistency/review-kuaduan-v4-20261210.md`、`docs/studio/CURRENT-PROGRESS.md` | 审核记录 | 共享仓库没有跨端的 v4 审核 | 复制跨端 v4 审核进共享仓库。结论：不同意 v4 按现状结束审核。同意导出克隆是独立副本、可以单独编辑。要补：一次导出任务开始使用导出克隆时固定这一次所用的克隆内容，进行中的单独编辑不改变这一次成片。v4 正文这次不改 | 跨端 v4 审核 |
| 109 | `docs/studio/preview-export-consistency/review-audio-v4.md`、`docs/studio/CURRENT-PROGRESS.md` | 审核记录 | 共享仓库没有音频的 v4 审核 | 复制音频 v4 审核进共享仓库。结论：不同意 v4 按现在的文字进入编码。音频 v3 的音量关键帧和片段数上限 128 已写入，可以同意；导出克隆数据独立可以同意。要补：导出界面只作用于这一次导出的内嵌音频选项不能让成片多出预览没有播放的声音。用户 t481u 说已经审核完了。四份结论：字幕导出同意，美术设计同意，跨端不同意按现状结束审核，音频不同意按现在的文字进入编码 | 音频 v4 审核；用户 t481u |
| 110 | `design.md` | 标题与文首状态 | 「规划设计 v4」；状态写待其他 bot 再审；未写四份 v4 审核结论 | 升为 **规划设计 v5**。状态写：v5 待其他 bot 再审，**尚未送审**；其他 bot 同意之前不得编码；产品预览与导出仍不一致。如实记录四份 v4 审核：字幕导出同意、美术设计同意、跨端不同意按现状结束、音频不同意按现在的文字进入编码。不把四个都写成同意了 v4 | 用户 t481u；四份 v4 审核 |
| 111 | `design.md` | 1.2 第 8 条；3.1；3.9 第 1、5、6 条；示意图；5 第 8 条；6.1 | 成片按「导出克隆在被这次导出使用时的内容」算出；未写任务进行中再编辑克隆时这一次用哪一版；单独编辑清单未写相对哪一版 | 写入：一次导出任务开始使用导出克隆时固定这一次所用内容；进行中再单独编辑不改变这一次成片；后来的单独编辑留给之后的导出；单独编辑清单列出固定版相对导出开始时快照的差异。示意图补「任务开始使用时固定」。不否定克隆可单独编辑 | 跨端 v4 审核 |
| 112 | `design.md` | 2.10（新增）；4.8 内嵌声音规则（新增）；5 第 10 条；6.1；6.6 | 未写导出内嵌音频选项；未写其与 `playTimeline` 只收集音频轨的差异 | 只读核对后写入：`export-embedded-audio` / `_includeEmbeddedAudio` 默认 `false`；勾上后导出可带视频内嵌声音，而 `playTimeline` 只收集 `kind == 'audio'`。规则：内嵌声音若进入节目声音，须由同一个音频求值产出，两个出口用这一份；该导出专用选项不能让成片多出预览没有的声音；不能当成允许的合成后差异 | 音频 v4 审核 |
| 113 | `design.md` | 3.5 第 2、13 条；4.10；6.7 | 「条目时长同理」未展开；第 13 条写「负值只可能来自取整」 | 展开：`captionDurationUs` = 精确有理数 `caption.end − caption.start` 换算成微秒后按 `tiesToEven` 取整。改正：命中路径上有理数差不为负，`tiesToEven` 对非负值取整也不为负；`localTimeUs <= 0 ? 0` 只是兜底。保留并标明字幕导出 v4 补充 C：同意 `localTimeUs` 只对有理数差取整一次 | 字幕导出 v4 注意 B、补充 C、补充 D |
| 114 | `design.md` | 3.9 第 5 条锚定字幕；2.10；5 第 8 条；6.7 | 已写锚定字幕留在原时刻，未写不要直接走现有字幕区间编辑路径 | 补实现注意：导出克隆上删除指定付费片段时不要直接走 `applyCaptionIntervalEdit`；`source` 宿主不存在时 `REF_NOT_FOUND`，`clipLocal` 无可重新绑定宿主时拒绝整条命令；这类字幕保留导出开始时的 `timelineRange` | 字幕导出 v4 注意 A |
| 115 | `design.md` | 3.9 第 7、9 条；5 第 9 条 | 只写后台导出期间监视器不能标成成片预览；未写从哪里打开导出克隆、编辑克隆时怎么标明 | 补：用户要能打开导出克隆单独编辑；单独编辑导出克隆的界面要标明这是导出克隆，不能占用或冒充编辑工程的监视器；不发明具体按钮或界面接口名称 | 美术设计 v4 注意 |
| 116 | `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md`、`docs/superpowers/plans/2026-12-10-preview-export-consistency.md`、`docs/studio/CURRENT-PROGRESS.md` | 设计稿、实施计划、进度 | 以 v4 为准；编码闸门写同意 v4；进度顶条停在四份 v4 审核到齐、正文未改 | 三份同步为以 v5 正文为准。实施计划只写文档、不执行；编码任务标明其他 bot 同意 v5 之前不得开始；计划自审写明接口仍待实现时确定故无代码块。进度顶条：v5 已写入，尚未送审，编码暂停，产品仍不一致 | 用户 t481u；`brainstorming` / `writing-plans`；四份 v4 审核 |
| 117 | `design.md` | 7 明确不做 | 「其他 bot 同意 v4 之前不编码」；未写内嵌声音、任务内固定、打开标明、删除路径相关禁止 | 改为「其他 bot 同意 v5 之前不编码」；补：不自动送审 v5；不让 `export-embedded-audio` 制造成片有预览无；不让任务进行中的编辑改这一次成片；不直接走会拒绝删除的字幕区间编辑路径；不占用或冒充编辑工程监视器；不发明控件名；不碰实现工作区 | 四份 v4 审核；用户 t481u |
| 118 | `design.md` 文首、6、7、9、按 `brainstorming` 整理的设计稿、实施计划、`docs/studio/CURRENT-PROGRESS.md` | 送审状态 | v5 待其他 bot 再审，尚未送审 | 用户 t482u 要求把 v5 送审。已在 Studio开发 群请跨端、字幕导出、音频、美术设计再审 v5。材料是提交 `be879f04` 里的 v5 正文。送审消息点明两处仍留着的旧说法「导出克隆在被这次导出使用时的内容」（1.1、3.9 第 5 条），3.9 第 6 条已把它明确为任务开始使用时固定。v5 正文设计点这次不改。其他 bot 同意 v5 之前不得编码 | 用户 t482u |
| 119 | `docs/studio/preview-export-consistency/review-字幕导出-v5-20261210.md`、`docs/studio/CURRENT-PROGRESS.md` | 审核记录 | 共享仓库没有字幕导出的 v5 审核 | 复制字幕导出 v5 审核进共享仓库。结论：同意 v5 的设计。不阻止同意的建议有三处：1.1 和 3.9 第 5 条第一小点仍写「导出克隆在被这次导出使用时的内容」，建议改成 3.9 第 6 条的「这一次导出任务开始使用导出克隆时固定下来的那一版内容」；3.9 第 5 条锚定字幕写「保留导出开始时的 `timelineRange`」，建议改为保留这次删除之前、导出克隆上这条字幕当时的 `timelineRange`，若删除发生在任务开始使用克隆之后，这一次成片仍用任务开始时固定的那一版。v5 正文这次不改，等跨端、音频、美术设计的 v5 审核一起处理。编码继续暂停 | 字幕导出 v5 审核 |
| 120 | `docs/studio/preview-export-consistency/review-kuaduan-v5-20261210.md`、`docs/studio/CURRENT-PROGRESS.md` | 审核记录 | 共享仓库没有跨端的 v5 审核 | 复制跨端 v5 审核进共享仓库。结论：不同意 v5 按现状结束审核。跨端 v4 要求的任务内固定已写入 1.2 第 8 条、3.9 第 1、6 条，这一设计点同意。仍要改字：1.1 和 3.9 第 5 条仍写「导出克隆在被这次导出使用时的内容」，要改成「这一次导出任务开始使用导出克隆时固定下来的那一版内容」。v5 正文这次不改 | 跨端 v5 审核 |
| 121 | `docs/studio/preview-export-consistency/review-art-design-v5-20261210.md`、`docs/studio/CURRENT-PROGRESS.md` | 审核记录 | 共享仓库没有美术设计的 v5 审核 | 复制美术设计 v5 审核进共享仓库。结论：同意 v5 的设计。不阻止同意的意见：同样建议改掉 1.1 和 3.9 第 5 条的旧说法；单独编辑导出克隆的界面如果碰上正在进行的导出，没写怎么让用户知道这一次成片用的是任务开始时固定的那一版。另写 v5 正文开头仍写「尚未送审」；这是针对提交 `be879f04`，其后 `fb6319e9` 已把文首改为已送审。v5 正文这次不改 | 美术设计 v5 审核 |
| 122 | `docs/studio/preview-export-consistency/review-audio-v5.md`、`docs/studio/CURRENT-PROGRESS.md` | 审核记录 | 共享仓库没有音频的 v5 审核 | 复制音频 v5 审核进共享仓库。结论：不同意 v5 按现在的文字进入编码。内嵌声音规则可以同意。仍要改字：1.1 和 3.9 第 5 条的旧说法，改成任务开始使用克隆时固定的那一版。v5 正文这次不改 | 音频 v5 审核 |
| 123 | `design.md` | 标题与文首状态 | 「规划设计 v5」；状态写 v5 已按用户 t482u 送审 | 升为 **规划设计 v6**。状态写：v6 待其他 bot 再审，**尚未送审**；其他 bot 同意 v6 之前不得编码。如实记录四份 v5 审核：字幕导出同意、美术设计同意、跨端不同意按现状结束审核、音频不同意按现在的文字进入编码。不把四个都写成同意了 v5 | 用户 t483u；四份 v5 审核 |
| 124 | `design.md` | 1.1 用户 t476u 一段的最后一个要点；3.9 第 5 条第一小点 | 仍写「导出克隆在被这次导出使用时的内容」/「克隆在被这次导出使用时的内容」，可以读成导出进行期间克隆当时的内容 | 改为「这一次导出任务开始使用导出克隆时固定下来的那一版内容」，与 3.9 第 6 条对齐。不改任务内固定规则，不否定克隆可以单独编辑。第 8 节历史行里的旧句不改写 | 四份 v5 审核都要求改字 |
| 125 | `design.md` | 3.9 第 5 条「锚定在被删片段上的字幕」 | 「这类字幕保留导出开始时的 `timelineRange`」 | 改为保留这次删除之前、导出克隆上这条字幕当时的 `timelineRange`；如果这次删除发生在某次导出任务开始使用克隆之后，这一次成片仍用任务开始时固定的那一版。不改「留在原来的时间线时刻」，不改不要直接走 `applyCaptionIntervalEdit` | 字幕导出 v5 审核第 8 条 |
| 126 | `design.md` | 3.9 第 7 条；5 第 9 条 | 已写打开并标明这是导出克隆，未写有进行中的导出任务时，界面上正在改的克隆和这一次任务固定的那一版可以不是同一版 | 补：有进行中的导出任务时，单独编辑导出克隆的界面要让用户知道，正在进行的这一次成片用的是任务开始时固定的那一版；这次之后的单独编辑留给之后的导出。不发明控件名，不占用或冒充编辑工程的监视器 | 美术设计 v5 注意 |
| 127 | `design.md` 9.5 I；实施计划 Task 4a Step 4 | 送审状态说明 | 美术设计 v5 写 v5 正文开头仍是「尚未送审」 | 这条针对提交 `be879f04`。其后 `fb6319e9` 已把 v5 文首改为已按用户 t482u 送审，不改回。v6 文首写 v6 尚未送审 | 美术设计 v5 审核 |
| 128 | `design.md` 文首、6、7、9、按 `brainstorming` 整理的设计稿、实施计划、`docs/studio/CURRENT-PROGRESS.md` | 送审状态 | v6 待其他 bot 再审，尚未送审 | v6 正文提交 `69cb11a0` 推送后，按用户 t484u「写完送审」在 Studio开发 群请跨端、字幕导出、音频、美术设计再审。当前状态改为已送审、待再审。其他 bot 同意 v6 之前不得编码 | 用户 t484u |
| 129 | `docs/studio/preview-export-consistency/review-字幕导出-v6-20261210.md`、`docs/studio/CURRENT-PROGRESS.md` | 审核记录 | 共享仓库没有字幕导出的 v6 审核 | 复制字幕导出 v6 审核进共享仓库。结论：**同意 v6 的设计**。字幕导出在 v5 提的三处建议都已写进 v6：两处旧说法已改成任务开始使用克隆时固定的那一版；锚定字幕保留这次删除之前、导出克隆上这条字幕当时的 `timelineRange`。没有新的字幕意见。这不等于产品已经一致。编码继续暂停 | 字幕导出 v6 审核 |
| 130 | `docs/studio/preview-export-consistency/review-art-design-v6-20261210.md`、`docs/studio/CURRENT-PROGRESS.md` | 审核记录 | 共享仓库没有美术设计的 v6 审核 | 复制美术设计 v6 审核进共享仓库。结论：**同意 v6 的设计**。v5 要求改字的两处已改掉；v5 注意已写入 3.9 第 7 条和 5 第 9 条。另写所审提交 `69cb11a0` 的 v6 正文开头仍是「尚未送审」，不作为不同意的理由；其后 `4976f034` 已把文首改为已按用户 t484u 送审，不改回。编码继续暂停 | 美术设计 v6 审核 |
| 131 | `docs/studio/preview-export-consistency/review-kuaduan-v6-20261210.md`、`docs/studio/CURRENT-PROGRESS.md` | 审核记录 | 共享仓库没有跨端的 v6 审核 | 复制跨端 v6 审核进共享仓库。结论：**同意 v6 的设计**。跨端 v5 要求改掉的两处旧说法已在 1.1 和 3.9 第 5 条改成「这一次导出任务开始使用导出克隆时固定下来的那一版内容」。任务内固定、克隆可以单独编辑、锚定字幕的时间基准都同意。这不等于产品已经一致 | 跨端 v6 审核 |
| 132 | `docs/studio/preview-export-consistency/review-audio-v6.md`、`docs/studio/CURRENT-PROGRESS.md` | 审核记录 | 共享仓库没有音频的 v6 审核 | 复制音频 v6 审核进共享仓库。结论：**同意 v6 的设计**。音频 v5 不同意进入编码，只因为 1.1 和 3.9 第 5 条仍是旧说法；v6 已改成任务开始使用克隆时固定的那一版。内嵌声音规则没有改掉，可以继续同意。3.9 第 6 条和修改记录里的旧句是历史引用，不要求再改字 | 音频 v6 审核 |
| 133 | `design.md` 文首、6、7；设计稿；实施计划；`docs/studio/CURRENT-PROGRESS.md` | 审核闸门 | v6 已送审，待其他 bot 再审；编码暂停 | 四份 v6 审核都同意 v6 的设计：字幕导出、美术设计、跨端、音频。按用户 t484u，同意就直接进入开发。审核优化这一步对 v6 结束，进入编码。不合入 main。产品预览与导出仍不一致，阶段 1 `76da0a2e` 和未提交阶段 2 不因此标成已一致 | 四份 v6 审核；用户 t484u |
| 134 | `design.md` | 1.1；3.10（新增） | 一致性设计没有写播放器、时间线、导出、代理文件、工程的分辨率、帧率、码率如何对齐剪映和 Adobe。t536u 之后代理 `rgba128` 仍留在长边 128 | 新增 3.10：五处参数对齐竞品。代理文件不再以长边 128 为产品目标。节目帧路径 2048 不能作为对齐后的产品上限；工程 schema 画布 8192 保持。导出分辨率或帧率与工程不同时，只作为合成之后的等比缩放或帧率转换。本补充待其他 bot 审，不改代码，不宣称预览与导出已经一致 | 用户 t538u |
| 135 | `design.md` | 3.10；6.4 后续阶段 S1 | 参数对齐写成 v6 之外的补充，没有写进 S1 这一批 | 按用户 t542u「我希望你可以一起做了」，参数对齐和 S1 同一批推进。S1 的效果范围仍是单视频轨、rate=1、无字幕；五处参数档不缩成只去掉监视器 128。本安排待其他 bot 审，不改代理 128、2048、导出预设，不宣称预览与导出已经一致 | 用户 t542u |
| 136 | `design.md` | 3.10 | 第 3 个请审点写「至少覆盖 4K 3840×2160」。输出帧率与序列帧率不同时只写「合成之后的帧率转换」，没写怎么取帧。宽高比不同时补边、裁切还是拉伸没写 | 按字幕导出对 3.10 的有条件同意：`FRAME_SIZE_LIMIT` 对宽和高分别判断，覆盖 4K 写成宽和高都至少到 3840。帧率不同时，每个输出帧只取满足 `frameTime(n) ≤ t < frameTime(n+1)` 的那个交付帧已经合成好的节目帧，只复制或丢弃，不混合、不插值，做不到就诚实失败。宽高比不同时等比缩放后居中，空出来的地方按合成器背景规则（现在是不透明黑），不裁字幕，不拉伸。本补充仍待其他 bot 再审，不改代理 128、2048、导出预设，不宣称预览与导出已经一致 | 字幕导出参数对齐 3.10 审查 |
| 137 | `design.md` | 3.10 | 代理 720P 没写落在哪一档。只写节目帧路径 2048，没写源解码、`max_pixels` 和 render 也是 2048；上限只写到 3840。等比放大写在导出段，没说明它不在 1.2 第 3 条里。帧率复制或丢弃没写节目时长和节目声音。音频码率档和采样率没写 | 按跨端、音频对 `c7d78806` 的审查补：720P 作为固定尺寸 1280×720，不并进 half 或 quarter。源解码、`max_pixels`、render、节目帧输出列入同一批，宽和高各自至少到 schema 8192。等比放大不写成 1.2 已允许。复制或丢弃不改变节目时长，不重采样节目声音，不把丢帧后的成片写成和预览逐交付帧已经一致。音频参数缺口记下，不编造竞品音频档。本补充仍待再审，不改代码 | 跨端、音频对参数对齐 3.10 的审查 |
| 138 | `design.md` | 3.10 代理文件 | 代理 720P 写成固定尺寸 1280×720，竖屏对调宽高。源不是 16:9 时，没写是等比放进 1280×720 再补边，还是直接拉成 1280×720 | 按跨端对 `e912b6c2` 的审查：不拉伸，也不在代理文件里补边。代理输出宽高比与源一致。横屏固定高 720，宽按源宽高比计算再取偶数；竖屏对调，固定宽 720，高按源宽高比计算再取偶数。只有源是 16:9 横屏时才是 1280×720，只有源是 9:16 竖屏时才是 720×1280。本补充仍待再审，不改代理 128、2048 和导出预设 |
| 139 | `design.md` | 3.10 音频参数 | 音频码率档和采样率只记成缺口，没有分开写节目声音求值采样率和导出文件采样率 | 按用户 t545u「音频采样你需要澄清的吧」：采样率分成两层。节目声音求值、Pulse 播放、native AAC 编码器都是 48 kHz。导出文件采样率是合成之后的编码参数。Adobe 导出指南建议 48000 Hz。剪映二手教程写常见 44.1 kHz 和 48 kHz，标明不是实测菜单。导出 44.1 kHz 是对已求值节目声音做采样率转换，不另算节目声音，不写成和预览逐样本已经一致。音频码率档仍未对齐。不改导出预设 |
| 140 | `design.md` | 3.10 代理文件；音频参数 | 代理 720P 写成算法与 `lightweight540p` 相同，同时又写竖屏对调、固定宽 720。44.1 kHz 转换没写保持节目时长，也没写不在 1.2 第 3 条里 | 按跨端、音频对 `840a8550`、`ebf30afc` 的审查：720P 固定短边 720。横屏固定高 720；竖屏固定宽 720。`lightweight540p` 一律固定高 540，竖屏 1080×1920 换成 720 是404×720，720P 竖屏是 720×1280。44.1 kHz 转换保持节目时长，不改变音高，不把 48 kHz 样本个数当成 44.1 kHz 直接播放，不写成 1.2 已经允许的差异，也不写成和预览逐样本已经一致。本补充仍待再审，不改代理 128、2048 和导出预设 | 跨端、音频审查；用户 t546u |
| 141 | `design.md` | 3.10 代理文件 | 短边 720 的公式没有写源的短边已经小于 720 时是放大还是保持源尺寸 | 按美术设计对 `892e95c0` 的审查补：源的短边已经小于或等于 720 时，代理 720P 保持源尺寸，不放大。源的短边大于 720 时，才把短边缩到 720。美术设计同意 `892e95c0` 作为规划记录，不是同意进入编码。这一处补上后仍待再审，不改代理 128、2048 和导出预设 | 美术设计审查 |
| 142 | `design.md` | 3.10 代理文件 | 源的短边已经小于或等于 720 时，写成代理 720P 保持源尺寸，不放大。仍会生成一份不比源小的代理 | 按用户 t550u「小于720情况下就不应该生成代理吧」：源的短边小于 720 时，不生成代理 720P。源的短边等于 720 时，代理不比源小，同样不生成。源的短边大于 720 时，才生成并把短边缩到 720。本补充仍待再审，不改代理 128、2048 和导出预设 | 用户 t550u |
| 143 | `design.md` | 3.10 代理文件 | 生成代理 720P 时写了宽和高各自按 `evenAlign` 取偶数，没写奇数是裁掉 1 个像素还是等比缩小 | 按字幕导出对 `e429f3fb` 的审查补：取偶数是把计算出的输出宽高向下取成偶数，再把整张画面等比缩放到这个偶数尺寸，不是从边上裁掉 1 个像素，不裁字幕。字幕导出同意的是 `e429f3fb` 里「保持源尺寸」。用户 t550u 之后改为源的短边小于或等于 720 时不生成代理 720P，见第 142 行。本补充仍待再审，不改代理 128、2048 和导出预设 | 字幕导出审查；用户 t550u |
| 144 | `design.md` | 3.10 代理文件 | 写了取偶数是整张画面等比缩放到偶数尺寸，同时又写代理输出宽高比与源一致。缩放算出的长边向下取偶后，输出像素宽高比可以和源差 1 到 2 个像素 | 按字幕导出对 `9a1271a9` 的审查补：`evenAlign` 只把计算出的输出边长向下取偶，长边最多少 2 个像素。横屏 1281×721 得到 1278×720。这不是裁边，不裁字幕。取偶之后不写成宽高比与源逐像素完全一致。跨端、美术设计、字幕导出同意 `9a1271a9` 作为规划记录：短边小于或等于 720 时不生成代理 720P。音频对 `892e95c0` 的同意只覆盖音频参数。本补充仍待再审，不改代理 128、2048 和导出预设 | 字幕导出审查 |
| 145 | `design.md` | 3.10 代理文件 | 写了长边向下取偶，又写这不是裁边。向下取偶后，输出长边可以小于按短边 720 等比算出的长边。一张画面只用一个比例时，多出的那一点没有写明是裁掉、留边还是拉伸 | 按字幕导出对 `5e3b295c` 的审查补：以短边 720 为准等比缩放。输出长边取不小于计算长边的最小偶数，不用现有 `evenAlign` 的向下取偶。等比缩放后的整张画面放得进输出，不裁边，不拉伸，不裁字幕。多出的不到 2 个像素是背景，现在是不透明黑。横屏 1281×721 的输出是 1280×720，不是 1278×720。不把代理文件的像素宽高比写成与源逐像素完全一致。本补充仍待再审，不改代理 128、2048 和导出预设 | 字幕导出审查 |
| 146 | `design.md` | 3.10 代理文件；本补充请其他 bot 审的点 | 正文前面仍写横屏、竖屏的长边「计算再取偶数」，没写向上。待审问题仍写「不拉伸、不在代理文件里补边，输出宽高比与源一致」 | 按字幕导出对 `3a3dc87b` 的审查补：720P 的长边写明向上取成偶数。待审问题改为：不为了套进 1280×720 而补边；画面内容的宽高比与源一致；长边向上取偶后多出的不到 2 个像素是背景，现在是不透明黑。`lightweight540p` 仍是现有向下取偶，不改。字幕导出同意 `3a3dc87b` 作为规划记录，不是同意进入编码。本补充仍待再审，不改代理 128、2048 和导出预设 | 字幕导出审查 |
| 147 | `packages/studio_media_cache/lib/high_res_proxy.dart`；`packages/studio_interchange/lib/src/render/export_parameter_options.dart`；`native/studio_media/src/studio_media.cpp`；`packages/studio_document/lib/timeline_graph.dart`；`packages/studio_sdk/lib/preview_cache.dart` | 3.10 编码切片（用户 t552u） | 代理无 720P 档；空间 `FRAME_SIZE_LIMIT`/`max_pixels`/render/`SourcePreviewFrame` 卡在 2048；`ENCODER_LEVEL_LIMIT` macroblocks>8192；导出无分辨率/帧率/视频码率档表 | 用户 t552u「继续开发」授权进入编码（不是合入同意，也不是其他 bot 已同意 `e25b3436`）：`HighResProxyTier.proxy720p` 尺寸计算 + `shouldGenerateProxy720p`（短边>720 才生成；长边向上取偶；`lightweight540p` 仍向下取偶）。未接生成代理文件。空间上限抬到 schema 8192；`ENCODER_LEVEL_LIMIT` 抬到覆盖 8192×8192（我们自己的门，不是 FFmpeg 硬限制；编码器仍可能诚实失败）。新增导出分辨率/帧率/视频码率档数据结构，不改现有音频码率数字。导出 44.1 kHz 转换未做。`rgba128-pts-v1` 与 `PROXY_FRAME_LIMIT` 帧数 2048 未改。不得宣称预览与导出已经一致 | 用户 t552u |
| 148 | `packages/studio_media_cache/lib/high_res_proxy.dart`；`packages/studio_media_cache/lib/src/io/ffmpeg_proxy_transcoder.dart`；`packages/studio_editor_ui/lib/workbench_session.dart`；`packages/studio_media_cache/test/proxy_720p_file_generation_test.dart`；`packages/studio_media_cache/test/high_res_proxy_and_prerender_test.dart` | 3.10 代理 720P 文件生成 | 代理 720P 只做了尺寸计算。`FfmpegProxyTranscoder` 用 `scale=输出宽:输出高`，会把画面拉到输出宽高。`plan()` 在 preferredTier 为 proxy720p 且源短边 ≤ 720 时经 `outputSize` 抛 `ArgumentError` | 按用户 t552u 继续开发：新增 `proxyVideoFilter`，proxy720p 用 `format=yuv444p,scale=输出宽:输出高:force_original_aspect_ratio=decrease,pad=输出宽:输出高:(ow-iw)/2:(oh-ih)/2:black,setsar=1`，按短边 720 等比缩放，长边多出的不到 2 个像素补不透明黑，不拉伸、不裁边。先转 4:4:4 再缩放，避免 4:2:0 把奇数的缩放长边（如 1279）连带一列变黑。half、quarter、lightweight540p 仍用原 `scale=…:flags=fast_bilinear`。`plan()` 返回 `HighResProxyPlan?`，proxy720p 且源短边 ≤ 720 时返回 null，调用方明确跳过，不生成同尺寸代理、不放大；转码器对手写的这类 plan 也拒绝且不写文件。工作台演示生成遇到 null 时提示「源短边不大于 720，不生成代理 720P」。proxy720p 的 5000 kbps 仍是临时值，设计未定，不是已对齐的产品码率。不改 rgba128-pts-v1 的 128 元数据限制，不改音频码率档。不得宣称预览与导出已经一致 | 用户 t552u |
| 149 | `packages/studio_interchange/lib/src/render/export_parameter_options.dart`；`packages/studio_interchange/lib/src/render/render_queue.dart`；`packages/studio_interchange/test/export_output_selection_test.dart` | 3.10 导出分辨率档、帧率档接到导出请求数据 | 导出档表（分辨率 720P/1080P/2K/4K/custom、帧率 followSequence/24/25/30/50/60、视频码率 lower/recommended/higher/custom）没有任何导出请求使用 | 按用户 t552u 继续开发：新增 `ExportOutputSelection` 和 `ExportRational`，`RenderJob` 与 `RenderQueueManager.enqueue` 增加 `outputSelection`，默认不选分辨率、帧率跟随序列。named 档给出横屏宽高，`portrait` 对调；custom 用调用方给的宽高，缺宽高时抛错，不套固定尺寸；custom 尺寸不能配 named 档。帧率显式档解析为 n/1；followSequence 原样返回序列有理数帧率，保留 30000/1001。视频码率档只作为标签带上，不改 `ExportPreset` 的 12000/8000 与音频 320/160/256，二手 6/16/25 不写入编码器码率。产品导出界面和 SDK `exportVideo` 没有接这个字段，界面入口未接，编码器仍按工程画布和序列帧率输出。44.1 kHz 转换未做。不得宣称预览与导出已经一致 | 用户 t552u |
| 150 | `packages/studio_interchange/lib/src/render/export_post_compose.dart`；`packages/studio_sdk/lib/export_post_compose_io.dart`；`packages/studio_sdk/lib/studio_sdk.dart`；`native/studio_media/src/studio_media.cpp`；相关测试 | 3.10 所选分辨率/帧率进入编码（合成之后） | `exportVideo` 固定传工程画布宽高和序列帧率；`ExportOutputSelection` 只挂在 `RenderJob` 上。native 写死 H.264 level 4.0，导出校验要求 level==40，4K 宏块约 32400 会被挡 | 按用户 t552u：`exportVideo` 增加 `outputSelection`（默认 raw=不改）。节目仍按画布/序列帧率合成；需要改尺寸或帧率时，合成后的 MP4 再经 FFmpeg 做等比缩放+居中不透明黑 pad（`force_original_aspect_ratio=decrease`+`pad`+`setsar=1`）和 `fps` 复制/丢弃（不混合）。音频 `-c:a copy`，不重采样，节目时长校验仍对工程 duration。纯函数 `deliveryFrameIndexForOutputFrame` / `fitProgramRgbaIntoOutput` / `resolveExportPostCompose` / `h264LevelIdcForFrameSize` 覆盖设计公式。native 按宏块选真实 level（1080p→4.0，2K→5.0，4K→5.1，超过 6.2 MaxFS 拒绝）；导出校验改为期望该 level，并核对输出宽高。8192×8192 超出 H.264 MaxFS，诚实 `ENCODER_LEVEL_LIMIT`。界面入口仍未接。44.1/音频码率未做。不得宣称预览与导出已经一致 | 用户 t552u |
| 151 | `export_post_compose.dart`；`export_post_compose_io.dart`；`studio_sdk.dart`；`export_post_compose_remux_test.dart`；`export_video_output_selection_test.dart` | 3.10 逐帧对拍与 exportVideo 帧率校验 | remux 用 FFmpeg `fps` 滤镜；非整数倍（30→24、24→30、30000/1001→30）与 `deliveryFrameIndexForOutputFrame` 不一致；导出校验不核输出帧率；exportVideo 未用 ffprobe 核对帧率 | 按用户 t555u/t556u：remux 在需要改帧率时改为解码→按公式只复制/丢弃→再编码（不用 `fps` 滤镜）；整数倍与非整数倍逐帧对拍通过；exportVideo 带 outputSelection 用 ffprobe 核对宽高/帧率/时长；导出校验增加 probed fps 与 outputFps 交叉相乘相等。仍是合成后对已编码 MP4 再编码（native 仍按画布/序列帧率一次编码）；界面未接；44.1/音频码率未做。不得宣称预览与导出已经一致 | 用户 t556u |
| 152 | `export_parameter_options.dart`；`export_post_compose*.dart`；`studio_sdk.dart`；`studio_editor_ui.dart`；相关测试 | 3.10 产品壳导出档 + 44.1 kHz 文件采样率 | 界面未接 ExportOutputSelection；导出文件采样率仅 48 kHz；音频码率档未对齐 | 按用户 t556u：产品壳导出区接分辨率/竖屏/帧率/音频采样率/视频码率标签；`buildExportOutputSelectionFromUi`；44.1 为合成后对 48 kHz 节目声音 aresample+atrim 保时长（192 kbps 沿用 native，不定新档）；音频码率档仍未对齐、未定产品数字。仍合成后二次处理视频（native 一次按画布/序列编码）。不得宣称预览与导出已经一致 | 用户 t556u |
| 153 | `s1_offline_program_frame_export_io.dart`；`professional_workbench_controller.dart`；`s1_encode_post_compose_before_first_encode_test.dart`；`studio_document`→`studio_interchange` | 3.10 / S1 未压缩节目帧首次编码前映射 | 产品壳 `encodeS1ProgramFrameSequence` 先收集未压缩节目帧再一次编码，但未接 ExportOutputSelection；尺寸/帧率仍可能在 SDK `exportVideo` 对已编码 MP4 remux；上一轮误写「Dart 没有整段未压缩节目帧导出通路」 | 按用户 t556u：S1 OfflineRenderOutlet 路径在**第一次编码前**对未压缩 `ProgramFramePixels` 做合成后等比缩放、居中不透明黑边、按 `deliveryFrameIndexForOutputFrame` 复制或丢弃交付帧；同一 ffmpeg 趟写出目标宽高/帧率；44.1 kHz 在 mux 时同趟 aresample（192 kbps 沿用，不定新档）。产品壳控制器传入 `started.outputSelection`。SDK `exportVideo` 仍走 native renderAsync 按画布/序列先出 MP4，需要时再 remux——与 S1 未压缩通路不同，本刀未把 native 整段改成 ProgramFramePixels 收集（native 图仍一次编码成片）。不得宣称预览与导出已经一致；音频码率档仍未对齐 | 用户 t556u |
| 154 | `native/studio_media/src/audio_io.inc`；`studio_media.cpp`；`s1_native_audio_sample_ceiling_aligned_test.dart`；`s1_native_cpu_frame_source.dart` 注释；本工作区 `libstudio_media.so` 重建 | Task 7 S1 剩余：native 音频 sampleCount 顶与 Dart 对齐 | `audio_io.inc` / render recipe `sampleCount` 仍 `48000*120`；Pulse 已是 8h；注释仍写 FRAME_SIZE_LIMIT 2048 | 按用户 t556u：native sampleCount 顶改为 `8LL*3600*48000`，与 `prepareAudioMaxSampleCount` / Pulse 一致；源测断言不再允许 120s 顶；用 NDK 脚本重建本工作区 `libstudio_media.so`。600s decode produced 顶与 README 历史解码闸门未改。不得宣称预览与导出已经一致 | 用户 t556u |
| 155 | `caption_delivery_frame.dart`；`s4_caption_delivery_frame_timing_test.dart` | Task 10 S4 Step 1–2 交付帧命中与采样微秒 | 无合成器侧有理数命中/`localTimeUs`/`captionDurationUs` 共用函数 | 按用户 t556u：新增 `captionCoversDeliveryFrame`（`start ≤ frameTime(n) < end` 精确有理数）、`captionLocalTimeUs` / `captionDurationUs`（有理数差一次 tiesToEven 换微秒）。Step 3 字形绘制未做：`CaptionMotionSampler` 仍在独立克隆、合入策略另审，本工作区未拷入；不得宣称预览与导出已经一致 | 用户 t556u |
| 156 | `studio_sdk.dart`；`s1_offline_program_frame_export_io.dart`；`export_video_uncompressed_remap_test.dart` | 3.10 SDK exportVideo 二次编码 | needsRemap 时 native renderAsync 先按画布/序列出 MP4 再 remux（第二次视频编码）；native `captureFrames` 最多 4 帧，不能交出整段未压缩节目帧 | 按用户 t556u：S1 简单、无转场/luma/effects、无节目声音、无 captureFrames 的 needsRemap 改走 `encodeS1ProgramFrameSequence`（未压缩 ProgramFramePixels 首次编码前映射）；返回 `videoReencodedAfterCompose`/`postComposeRemap`；encodeS1 补 `-f mp4`、Main/`level`。仍缺口：带节目声音、dissolve/luma/effects 的 remap 仍 remux 二次编码；native 图仍一次编码成片。不得宣称预览与导出已经一致；音频码率档仍未对齐 | 用户 t556u |
| 157 | `design.md` / 编码落地 | Task 7 S1 图片片段（预览） | `TimelineVideoGraph` 对 `streamId=null` 的 image Asset 做 `streams.singleWhere` 抛 StateError；native `format_whitelist` 无图片；节目帧未把静帧落到画布 | 承认 image Asset（null streamId）；native 打开 png/jpeg 等并规范到 YUV420P BT.709；S1 源按 3.10 等比居中铺不透明黑画布；未推送；不得宣称预览与导出已一致 | 用户 t556u |
| 158 | `studio_media.cpp`；`image_asset_export.dart`；`studio_sdk.dart`；静帧/图片导出测试 | Task 7 S1 图片 native render + S1 简单有声一次编码（`018b4a9e`） | 预览有图、`sm_export`/probe 无静帧；S1 门仅无声 needsRemap 走 encodeS1；有声仍 remux | native `sm_export` 静帧持帧+YUV420P BT.709+画布 letterbox，静帧测试通过；`encodeS1` 用预览源导出图片测试通过；`admitImageAssetExportSource` 段测试只测辅助函数，未端到端证明完整 `exportVideo` 图片路径；S1 简单（无 captureFrames/转场/luma/effects）一律 encodeS1（含有声），`videoReencodedAfterCompose=false`；转场/effects/captureFrames needsRemap 仍可能二次编码；未推送；不得宣称预览与导出已经一致 | 用户 t556u |
| 159 | `export_video_audio_uncompressed_remap_test.dart`；计划 Task 7 Step 1；本表 | 有声 remap 专测、`-shortest`、文档矛盾 | 无有声+尺寸/帧率 remap 专测；计划 Step 1/修改记录互相矛盾；本表停在 157 | 专测证明有声 size/fps remap：输出有音频、`videoReencodedAfterCompose=false`、时长≈序列；encodeS1 mux `-shortest` 在 1s 夹具未截短；改准计划表述；`previewCanPlayProgramAudio=renderAudio` 只表示导出有节目声贡献，不是产品壳监视器已播；未推送；不得宣称一致 | 用户 t556u |
| 160 | `studio_sdk.dart`；`export_video_{dissolve,opacity,luma}_uncompressed_remap_test.dart` | 3.10 转场/effects/luma needsRemap 二次编码 | captureFrames 空仍排除 transitions/luma/effects → remux | 按用户 t556u：captureFrames 空时一律 encodeS1；dissolve/opacity/luma 用 sm_preview 同源未压缩帧首次编码前映射；专测 `videoReencodedAfterCompose=false`；仅 captureFrames 非空仍 remux（≤4）；未推送；不得宣称一致 | 用户 t556u |
| 161 | `caption_motion.dart`；`caption_program_frame_draw.dart`；S4 字形测试 | Task 10 S4 Step 3 合成器内字形 | 无 CaptionMotionSampler；无合成器内绘制 | 只读拷入同一 CaptionMotionSampler；全画布 CaptionCanvas blit/draw；拒绝监视器缩小排字；studio_text_shaper 接线与导出挂载仍缺；未推送；不得宣称一致 | 用户 t556u |
| 162 | `caption_s1_compose.dart`；`caption_shaper_coverage.dart`；`apps/studio_demo/lib/main.dart`；`program_compositor_monitor.dart`；`professional_workbench_controller.dart`；`studio_sdk.dart`；S4 产品壳接线测试 | Task 10 S4 Step 3 产品壳/encodeS1 注入真实排字 | `coverageForCaptionFromSharedTextShaper` 只在测试调用；产品壳合成器与 `exportVideo` encodeS1 未传 `coverageForCaption`；监视器/导出克隆 `captionEntries` 写死空 | 按用户 t556u：新增 `captionEntriesFromProjectJson`、`coverageForCaptionFromFontBytes`；`studio_demo` 在能加载字体（`STUDIO_CAPTION_FONT` 或 latin 夹具）时把 shaper coverage 注入 `S1ProgramCompositor`；监视器快照与导出克隆从工程 `captions` 填入条目；`exportVideo` encodeS1 在有 `STUDIO_CAPTION_FONT` 时同样注入。**产品 `StudioWorkspace.exportVideo` 仍对非空字幕抛 `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`（冻结测试未改）**。未接工程 `fontRefs` 产品字体准入；未推送；不得宣称预览与导出已经一致 | 用户 t556u |
| 163 | `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md`；本表此前停在 161 | S2/S3/S4 进展写错地方 | 本批 S2/S3/S4 说明写进了 specs 副本，studio 设计第 8 节停在 161 | 按用户 t556u：把已落地进展补回本表（见 162 及计划 Task 7/8/9/10 勾选说明）；specs 副本仍以 v6 正文为准，不以它代替本表修改记录 | 用户 t556u |
| 164 | `s2_program_effects.dart`；S2 LUT/转场拒绝测试 | Task 8 S2 文件 LUT 与其他转场 | 设计要求进合成器；native 无 lut 节点 | 按用户 t556u 核对：文件 LUT / 非 dissolve 转场**不能**进同一 native 节目合成器，保持 `S2_LUT_FILE_NOT_IMPLEMENTED` / `S2_TRANSITION_KIND_UNSUPPORTED` 诚实拒绝；拒绝≠完成；未推送；不得宣称一致 | 用户 t556u |
| 165 | `program_compositor_monitor.dart`；`professional_workbench_controller.dart`；S3 同源测试 | Task 9 S3 产品壳监视器与导出同一节目声 | 曾有把 `renderAudio` 改名当成产品壳出口完成的风险 | 按用户 t556u：核对产品壳监视器与 OfflineRenderOutlet 均经 `previewCanPlayProgramAudioFromEvaluator` + 同一 `prepareProgramAudio`；Foundation `exportVideo` 仍用 `foundationPreviewSharesProgramAudio=renderAudio` 并写明≠产品壳 Pulse。行为未靠改名冒充完成；未推送；不得宣称一致 | 用户 t556u |
| 166 | `studio_sdk.dart`；captureFrames remux 缺口测试 | 3.10 captureFrames 非空二次编码 | needsRemap+captureFrames 仍 remux | 按用户 t556u：native `captureFrames`≤4，交不出整段未压缩序列，**不能**去掉二次编码，缺口写清；未发明帧；未推送；不得宣称一致 | 用户 t556u |
| 167 | `s5_program_scope.dart`；`timeline_graph.dart`；S5 测试 | Task 11 S5 变速与多轨 | 多轨曾可能 `tracks.single` StateError | 按用户 t556u：新增 `admitS5ProgramScope`；多轨拒 `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED`；变速仍 `RETIME_RENDER_NOT_IMPLEMENTED`；合成规则未实现，拒绝≠完成；未推送；不得宣称一致 | 用户 t556u |
| 168 | S6 六端矩阵测试 | Task 12 S6 | 六端落点未记录 | 按用户 t556u：矩阵写明仅 Linux 在本工作区可跑 native 合成器；macOS/Windows/iOS/Android/Web 标 `S6_ENDPOINT_COMPOSITOR_UNAVAILABLE`；不标真机/商店/付费/I-010/I-023 通过；Linux≠六端一致；未推送 | 用户 t556u |
| 169 | `delivery_frame_compare.dart`；Task 13 测试 | Task 13 同一交付帧对照 | 无共用对照助手 | 按用户 t556u：新增 `sameDeliveryFramePixels`（同 deliveryFrameIndex 像素对照）；夹具级测试通过。**不是**产品预览与成片抽帧已对齐的证明；完整产品对照仍缺；音频码率档仍未对齐、不发明 kbps；未推送；不得宣称一致 | 用户 t556u |
| 170 | 导出档表 / `ExportOutputSelection` | 音频码率档 | 视频码率档有标签；音频仍跟 ExportPreset 旧值 | 按用户 t556u：音频码率档**未对齐**，本批**不发明 kbps**；缺口保留；不得宣称一致 | 用户 t556u |
| 171 | `apps/studio_demo/lib/demo_caption_font.dart`；`main.dart`；`resolve_demo_caption_font_bytes_test.dart` | S4 demo 字体字节解析未定义 | `e72502cf` 调用 `resolveDemoCaptionFontBytes()` 但全仓库无定义；`dart analyze` 报 `undefined_function`；上一轮只查源码字符串 | 按用户 t556u：新增 `resolveDemoCaptionFontBytes`（优先 `STUDIO_CAPTION_FONT`，否则仓库 `latin_primary.ttf`，都没有则 null）；demo analyze 该错误消失。**不是**工程 `fontRefs` 产品字体准入；未推送；不得宣称一致 | 用户 t556u |
| 172 | `professional_workbench_controller.dart`；S4 导出克隆字幕回退测试 | 导出克隆 `workbenchProgramDocument` 空时 captions 空 | 监视器用 nleDocument captions；导出克隆在 getter 未绑定时 payload captions 仍空，可能 `S4_CAPTION_SNAPSHOT_MISMATCH` | 按用户 t556u：`bindExportCloneForExportStart` 在 getter 为空时回退读取已存 nleDocument，填入 projectDocument/captions；专测覆盖。产品壳正常路径仍绑同一 nleDocument。**SDK `exportVideo` 仍对非空字幕抛 `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`（冻结测试未改）**；未推送；不得宣称一致 | 用户 t556u |
| 173 | `s1_offline_program_frame_export_io.dart`；`task13_preview_vs_encode_s1_delivery_frame_test.dart` | Task 13 仅有内存缓冲助手 | `sameDeliveryFramePixels` 只比两个手写/内存缓冲，无产品合成器预览↔encodeS1 节目帧对照 | 按用户 t556u：Linux 上同一 `S1ProgramCompositor`+native 红场夹具，预览 `composePixels` 与 encodeS1（`includeProgramFramesForCompare`）同一 `deliveryFrameIndex` 未压缩节目帧对照通过；另抽 MP4 帧证明 H.264 量化后**不必**字节相等。**不是**预览与导出已经一致；六端未验证；`fontRefs` 仍无字节路径（schema 仅 hash，demo 空 fontRefs，不发明字体文件）；S5 多轨/变速完整规则未做（本刀不提交只记录拒绝）；音频码率档仍未对齐；未推送 | 用户 t556u |

| 174 | `apps/studio_demo/test/resolve_demo_caption_font_bytes_test.dart` | 从仓库根跑 demo 字体测试失败 | 第 50 行 `File('lib/main.dart')` 在仓库根不存在 | 按用户 t556u：改为先找 `apps/studio_demo/lib/main.dart`，再回退 `lib/main.dart`；仍检查真实调用 `resolveDemoCaptionFontBytes()` 与 import。仓库根复跑 4 条通过。未推送 | 用户 t556u |
| 175 | `caption_shaper_coverage.dart`；`studio_sdk.dart`；`apps/studio_demo/lib/main.dart`；`s4_font_refs_product_admission_test.dart` | 工程 fontRefs 产品字体准入 | schema Font 有 hash；产品壳只用 demo/`STUDIO_CAPTION_FONT`；未走 BlobStore | 按用户 t556u：新增 `coverageForCaptionFromProjectFontRefs`（按 fontRefs.hash → `resolveBlob` 读字节，注册 FontRegistry；读不到则 null，不发明字体）；`StudioWorkspace.resolveBlob` / `putVerifiedBlob`；产品壳 main **先**试 fontRefs 准入，失败再回退 demo 夹具（夹具仍标明≠产品准入）。demo 工程 fontRefs 为空时仍走回退。未推送；不得宣称一致 | 用户 t556u |
| 176 | `delivery_frame_compare.dart`；`task13_preview_vs_encode_s1_delivery_frame_test.dart` | Task 13 成片抽帧对照 | 旧测只比 encodeS1 编码前未压缩 `programFrames`，且 `expect(identicalToPreview, isFalse)` 把「解码≠预览」当通过 | 按用户 t556u：新增 `measureDeliveryFramePixelDiff`（maxChannelDelta、differingPixelCount）；Linux 上预览 `composePixels` 与 encodeS1 输出 MP4 抽帧对照并**记录实测**：本夹具 `maxChannelDelta=1`，`differingPixelCount=224`（128×72，byteCount=36864）。去掉「必须不相等」断言；过大差异（疑两套效果）会 fail 促查因，不发明通过容差。同合成器预编码帧仍字节相等作旁证。**不是**预览与导出已经一致；未推送 | 用户 t556u |
| 177 | `design.md` §4.2 / §4.7 | S5 变速/多轨规则不清 | 4.7 只写「按轨道顺序和混合模式」；未写清谁在上、混合公式；4.2 未写明声画必须同映射才可放开 | **修改前**：4.2 缺口仅「graph 拒 rate≠1」；4.7 合成器内求值为「按轨道顺序/混合模式」，缺口「双方未实现」。**修改后**：4.2 写明 graph 已乘 rate、声音求值同样拒 rate≠1，放开前提是画面与声音同一映射；4.7 写明按 `Track.order` 升序（小在下、大在上）、时间线视频轨无 blendMode、不得套用图像 Layer.blendMode、仅 source-over+clip opacity，未实现前继续拒绝≠完成。本批**不**实现多轨/变速合成（避免只放开视频或发明 blend）。未推送 | 用户 t556u |
| 178 | `s5_video_track_stack.dart`；`s1_native_cpu_frame_source.dart`；S5 多轨测试 | S5 多轨叠加 | 设计规则已写清；合成器仍拒多轨 | 按用户 t556u / §4.7：`S1NativeCpuFrameSource` 对多视频轨按 `Track.order` 升序拆成单轨 `TimelineVideoGraph` 采样，gap 跳过，source-over+`opacityQ16` 叠到不透明黑底；专测上轨不透明蓝盖住下轨红。`admitS5ProgramScope` / `TimelineVideoGraph` 仍拒多轨（encoder graph）。**变速未放开**（声画须同映射）。未推送；不得宣称一致 | 用户 t556u |
| 179 | `s5_video_track_stack.dart`；`s1_native_cpu_frame_source.dart`；S5 多轨/透明度专测 | 多轨 opacity 重复施加 | 叠放调用 `previewTimelineDocumentAt`（native 已按 opacity 合成到不透明黑）后又 `sourceOver`×opacityQ16，50% 会重复变暗；单轨拆分还留下他轨 effect 导致 REF_NOT_FOUND | 确认重复后修正：叠放前 `projectJsonWithFullOpacityForTrackStack` 让预览按满不透明采样，source-over **只施加一次** sampled opacityQ16；单轨拆分丢掉他轨 clip 的 effects。专测：数学双倍变暗对照 + 集成 50% 与一次 source-over 对照（Δ≤8）。letterbox 不透明黑垫盖下层仍为缺口。未推送 | 用户 t556u |
| 180 | `studio_sdk.dart` `_exportVideo`；`s5_export_multi_track_test.dart`；产品壳 OfflineRenderOutlet | 多轨导出入口 | SDK `exportVideo` 在 encodeS1 前 `TimelineVideoGraph(snapshot)` 拒多轨；合成器源已能叠 | `captureFrames` 为空且多视频轨时跳过 TimelineVideoGraph，走同一 `encodeS1`+`S1NativeCpuFrameSource` 叠放；`captureFrames` 非空仍 `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED`。产品壳 OfflineRenderOutlet 本就 encodeS1、不建 TimelineVideoGraph。专测 AddTrack+Paste 多轨导出成片。变速未放开。未推送；不得宣称一致 | 用户 t556u |
| 181 | `s1_program_compositor.dart`；`apps/studio_demo/lib/main.dart` | 监视器字体绑定 | 启动时用 `workspace.current`（demo）解析 fontRefs；工作台工程 fontRefs 可能进不了合成器 | `coverageForCaption` 改为可变；`onComposeLiveDocumentBound` 时按工作台工程 `coverageForCaptionFromProjectFontRefs` 重绑。空/读不到仍回退 demo latin 夹具（夹具≠产品准入）。SDK `exportVideo` 字幕入口仍拒。未推送 | 用户 t556u |
| 182 | `export_timeline_clone_test.dart`（已有） | Task 13 导出克隆验证 | 需核对是否已覆盖克隆独立性 | 已有专测覆盖：深拷贝后工程编辑不改克隆、`applyExportCloneEdit` 只改克隆、`fixExportCloneForTask` 固定本次导出、付费片段删除后字幕 timelineRange 保留等。本刀不重复造克隆测试。内嵌声音/六端/文件 LUT/captureFrames 非空二次编码/音频码率仍未完成。未推送 | 用户 t556u |
| 183 | `apps/studio_demo/test/program_compositor_product_wiring_test.dart` | 演示接线测试路径 | 用相对 `lib/main.dart` / `../studio_web/...`；从仓库根跑 3 条失败 | **修改前**：cwd 绑在 `apps/studio_demo`。**修改后**：候选路径与字体测试一致，仓库根找 `apps/studio_demo/lib/main.dart` 与 `apps/studio_web/lib/main.dart`，从 `apps/studio_demo` 仍可用相对路径。仓库根与子目录各 3 条通过。未推送 | 用户 t556u |
| 184 | `s5_export_multi_track_test.dart`；`measureDeliveryFramePixelDiff` | 多轨导出成片解码对照 | 旧测只断言文件存在、128×72、`videoReencodedAfterCompose==false`，无像素 | **修改前**：无预览节目帧↔导出 MP4 抽帧对照。**修改后**：同一多轨工程预览 `composePixels` vs `exportVideo` MP4 第 0 帧解码，**记录实测** `maxChannelDelta=2`，`differingPixelCount=9216`（128×72 全像素有差，byteCount=36864）。不发明通过容差；过大差异会 fail。**不是**整条时间线一致；未推送 | 用户 t556u |
| 185 | `s5_multi_video_track_stack_test.dart` | 50% opacity 独立对照 | 参考帧也调用 `projectJsonWithFullOpacityForTrackStack`，helper 若无效则两边一起错 | **修改前**：参考依赖同一 helper。**修改后**：另测去掉 opacity effect（非 helper 改写）单独预览上层确认满亮蓝，并与 native 50% 压到黑底对照更暗；再按一次 50% source-over 算期望，Δ≤8。未推送；不得宣称一致 | 用户 t556u |
| 186 | `s5_video_track_stack.dart`；`export_post_compose.dart` `padAlpha`；`s1_native_cpu_frame_source.dart`；`s5_letterbox_stack_does_not_cover_lower_test.dart` | letterbox 黑垫盖下层 | 多轨叠放 `fitProgramRgbaIntoOutput` 垫 alpha=255；`sourceOver` 不读源 alpha，满不透明整帧拷贝并把 alpha 强制 255，上层黑边盖住下层 | **修改前**：如上。**修改后**：仅多轨叠放调用 `padAlpha:0`；`sourceOverVideoTrackRgba` 有效覆盖=`(srcA/255)*(opacityQ16/65536)`，透明垫露出下层；累加器仍从不透明黑底起、写出 alpha=255，最终节目帧不透明黑底不变。单轨/成片 fit 默认 padAlpha=255。专测：上层 40×40 白图在下层满幅红上，角仍为红。未宣称 native 预览路径自身保留源 alpha——叠放路径在 Dart fit 后叠。变速仍拒。S2 文件 LUT、captureFrames 非空二次编码、S6 六端、音频码率仍未完成。未推送；不得宣称一致 | 用户 t556u |
| 187 | `design.md` §4.7 缺口；S2/S5/S6 既有拒绝测 | 变速与 S2/S6/码率本刀 | 4.7 缺口仍写 letterbox 可能盖下层；变速/S2/S6/码率易被误标完成 | **修改前**：§4.7 缺口含 letterbox 黑垫。**修改后**：§4.7 缺口改为 letterbox 叠放层已修，并写明变速声画两侧仍拒、S2 文件 LUT / captureFrames 非空二次编码 / S6 六端 / 音频码率档**未实现、不标完成、不发明 kbps**。既有拒绝测保留（`S2_LUT_FILE_NOT_IMPLEMENTED`、`RETIME_RENDER_NOT_IMPLEMENTED`、captureFrames remux 缺口注释）。本刀不放开变速。未推送；不得宣称一致 | 用户 t556u |
| 188 | `delivery_frame_compare.dart`；`s5_export_multi_track_test.dart` | 多轨 MP4 解码差未按通道拆开 | 预览↔decode 记 `maxChannelDelta=2`、`differingPixelCount=9216`（全像素），测试在 ratio>0.95 且 max>64 才 fail，易被当成「已通过即接近一致」；解码未对照 `color_range=tv` | **修改前**：只记总 max/不同像素。**修改后**：`DeliveryFramePixelDiff` 增加 R/G/B/A 各自 max 与不同像素数；多轨测同时解 plain 与 `scale=in_range=tv:out_range=pc`。实测 plain 与 range-aligned **完全相同**：maxR/A=0、maxG/B=2、diffR/A=0、diffG/B=9216——**不是** limited 当 full 的解码错，而是 encodeS1 `yuv420p`+`color_range=tv` 的编码量化/色度取样。不发明通过容差，不改节目合成把数字压成 0。未宣称一致 | 用户 t556u |
| 189 | `s5_letterbox_native_image_stack_test.dart`；既有桩测 | letterbox 是否只在桩上绿 | 桩 `previewDocumentAt` 直接回 40×40；若真实 `sm_preview` 已铺画布且空边 alpha=255，Dart `padAlpha:0` 不会跑，上层黑边仍盖下层 | **修改前**：只有桩测。**修改后**：真实 `sm_preview` 对照——静帧回 **固有尺寸**（80×80，非画布），像素 alpha=255；叠放路径因尺寸≠画布走 `padAlpha:0`，角上仍为下层红，最终节目帧 alpha=255。记录：部分小尺寸（如 40×40）`sm_preview` 会堆损坏，本测用 80×80；**不把桩测写成 native 已修 alpha**。未宣称一致 | 用户 t556u |
| 190 | `task13_embedded_audio_preview_export_linux_test.dart` | Task13 Step3 内嵌声音 | 仅有贡献集合/拒导出接口测，缺 Linux 上「会进节目声」工程的预览 prepare 与成片对照 | **修改前**：接口测。**修改后**：无 ExtractAudioClip 的有声片：`includeEmbeddedAudioInProgramAudio=true` 时 preview-side `prepareProgramAudio` 有非静音 PCM；同标志 `exportVideo` 成片含音轨；仅导出勾选、节目声标志 false 拒 `EMBEDDED_AUDIO_EXPORT_PREVIEW_MISMATCH`。写明这是 prepareAudio/mix48k+mux 对照，**不是**监视器已播放。未宣称一致 | 用户 t556u |
| 191 | `studio_media.cpp` `preview_pixels` / opacity RGBA scratch；`s5_sm_preview_small_still_repro_test.dart`；`s5_letterbox_native_image_stack_test.dart` | 40×40 `sm_preview` 堆损坏是否属实 | 注释写「部分小尺寸如 40×40 会堆损坏」，未复现就不当已确认缺陷 | **修改前**：40/24/26/28/42/44/56/60/72 等尺寸 `previewAsync` 报 `corrupted size vs. prev_size`（已复现）。**修改后**：`preview_pixels`（及 opacity 路径的 YUV→RGBA scratch）对 swscale 目标使用 `FFALIGN(...,32)` 填充 stride 再打成紧凑 RGBA，上述尺寸全部通过；letterbox 专测改回 **40×40** 回归。未宣称一致 | 用户 t556u |
| 192 | `task13_embedded_audio_preview_export_linux_test.dart` | 内嵌声音是否同一段样本 | 仅有「prepare 非静音 + 成片有音轨」，未比 PCM | **修改前**：无样本对照。**修改后**：Linux 上将成片 AAC 解成 f32le@48k 立体声，与 preview-side prepare PCM 逐样本比；本机测得 n=96000、maxAbs≈0.00295、meanAbs≈0.000465（AAC 有损）。**不是**监视器已播放。未宣称一致 | 用户 t556u |
| 193 | `s1_offline_program_frame_export_io.dart`；`studio_sdk.dart`；`capture_frames_remap_from_encode_s1_test.dart` | captureFrames 非空 + needsRemap 二次编码 | native ≤4 帧，交不出整段未压缩序列 → remux | **修改前**：`videoReencodedAfterCompose=true`。**修改后**：`captureFrames.isEmpty || needsRemap` 走 encodeS1，从**未压缩节目帧**按序号取出 `preEncoderSamples`（stage=`program-rgba-before-first-encode`，画布尺寸）；成片只编码一次。无 remap 时非空 capture 仍走 native。未推送；不得宣称一致 | 用户 t556u |
| 194 | 变速 / S2 LUT / 字幕导出 / S6 / 音频码率 | 其余缺口 | 仍缺 | **保持诚实拒绝，未冒充完成**：变速 `RETIME_RENDER_NOT_IMPLEMENTED`（声画须同一 rate；声音求值仍拒 rate≠1，故不单放视频）；文件 LUT `S2_LUT_FILE_NOT_IMPLEMENTED`（native 无 lut 节点，不用 ffmpeg lut3d 冒充）；`exportVideo` 非空字幕仍 `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`（冻结测试未改）；此处只跑 Linux，**不把 Linux 写成六端**；音频码率档**不发明 kbps**。未宣称一致 | 用户 t556u |
| 195 | `studio_sdk.dart`；`s5_export_multi_track_test.dart`；`capture_frames_remap_second_encode_gap_test.dart`；`design.md` §4.7 | 多轨 + 非空 captureFrames + 无 remap | 仍抛 `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED` | **修改前**：多轨且 `captureFrames` 非空且无 needsRemap 拒多轨。**修改后**：`simpleS1UncompressedEncode = captureFrames.isEmpty || needsRemap || multiVideoTracks`；多轨（含抽帧）走同一 encodeS1 合成器，从未压缩节目帧交出 `preEncoderSamples`，`videoReencodedAfterCompose=false`。单轨无 remap 非空 capture 仍 native。§4.7 缺口句改准。未推送；不得宣称一致 | 用户 t556u |
| 196 | `task13_embedded_audio_preview_export_linux_test.dart` | 内嵌声音样本对齐核对 | 宽阈值 + 较短长度比；未核 f32/计数/延迟 | **修改前**：maxAbs<1、meanAbs<0.25，用 min 长度。**修改后**：确认 prepare 为 host-little **f32 立体声交错**（`sampleCount*8` 字节）；本机 prepFrames=48000、decFrames=48128（**delta=+128**，样本数不一致）；±2048 帧 lag 搜索 **bestLag=0**（无固定 priming 移位改善 meanAbs）；lag0 测得 maxAbs≈0.00295、meanAbs≈0.000465。宽阈值仅 sanity，**不写成声音已一致**。未宣称一致 | 用户 t556u |
| 197 | 变速 / S2 LUT / 字幕 / S6 / 码率 | 其余缺口 | 仍缺 | **保持诚实拒绝**：变速 — graph 有 `sourceTime = timelineOffset * rate`，但 `prepareAudio`/segment **无 rate 映射**（1:1 `sm_decode_audio`），故不放开、不单放视频；文件 LUT 仍 `S2_LUT_FILE_NOT_IMPLEMENTED`（native 无 lut 节点）；非空字幕冻结未改；只 Linux，不写六端；音频码率不发明 kbps。未宣称一致 | 用户 t556u |
| 198 | `s5_retime_both_sides_refuse_test.dart`；`s5_export_multi_track_test.dart` | 变速双端拒绝 + 多轨 capture+remap | 易误放视频或漏测 remap 抽帧 | **保持** `RETIME_RENDER_NOT_IMPLEMENTED`：S1 帧源与节目声音求值双端专测；声音仍无 rate 映射，不单放视频。另补多轨 + 非空 captureFrames + size remap 行为测（encodeS1 一次编码、画布尺寸抽帧、成片 64×36）。未推送；不得宣称一致 | 用户 t556u |
| 199 | `task13_embedded_audio_preview_export_linux_test.dart` | 成片解码比 prepare 多 128 立体声帧是什么 | 注释写 prep/dec/delta/bestLag，运行未打印；未定性 128 | **修改前**：只知 decFrames=prepFrames+128、bestLag=0、宽阈值。**修改后**：运行打印 `prepFrames`/`decFrames`/`frameDelta`/`bestLag`；确认 frame=立体声样本对（bytes/8），不是把交错 float 当成帧；本 1s@48k 夹具 `frameDelta=128` = `ceil(48000/1024)*1024-48000`，属 **导出 AAC 1024 帧边界尾部填充**（解码器 Skip Samples/priming 已去掉，lag 搜索仍 bestLag=0）；尾 128 帧相对信号近静音（tailPeak/signalPeak、tailRms/signalRms 均 ≪5%），记录去掉该近静音尾部后的 maxAbs/meanAbs（与按较短长度比相同）。**不裁有内容样本**；宽阈值仍在；**不写成声音已一致**。未推送 | 用户 t556u |
| 200 | `design.md` §4.2；`s5_retime_both_sides_refuse_test.dart` | 变速两侧能否接同一 `sourceTime=timelineOffset*rate` | 只知双端仍拒，未写清音频卡点 | **修改前**：双端拒绝，未拆能力。**修改后**：核查结论——画面 graph 公式已乘 rate，具备接同一映射的基础但仍准入拒绝；声音 `sm_decode_audio`/`prepareAudio` 仅 1:1、无 rate 字段，卡在节目声音求值组 segment / native 连续解码这一步。**两侧继续拒绝**，不单放视频，不发明 speed curve。S2 文件 LUT、SDK 非空字幕冻结、S6 六端、音频码率：**无真实同一合成器实现，不标完成、不发明 kbps、不改冻结测试**。未宣称一致 | 用户 t556u |
| 201 | `audio_mix_recipe.dart` `mapConstantRateStereoPcm`；`audio_pipeline.dart`；`product_shell_program_audio_evaluator.dart`；`s1_native_cpu_frame_source.dart`；`timeline_graph.dart`；`s5_program_scope.dart`；`studio_sdk.dart` | 恒定 linear 变速声画同一映射 | 上刀结论声音无 rate 波形映射，两侧拒 | **修改前**：两侧 `RETIME_RENDER_NOT_IMPLEMENTED`；segment.`rate` 仅增益包络。**修改后**：新增 `mapConstantRateStereoPcm`（`sampleIndex(rate*i/48000)`，半开末端钳制）；prepare 按 `decodeSampleCount=sourceRange.duration` 解码再映射到时间线帧；画面准入放开 linear rate；piecewise/曲线仍拒。专测 rate=2 画面 `sourceTime` 与声音非静音 prepare。speed curve 不在本批。未推送；**不得宣称预览导出已一致** | 用户 t556u |
| 202 | S2 LUT / 字幕冻结 / S6 / 音频码率 | 其余缺口 | 仍缺真实同一合成器实现 | **保持诚实拒绝**：文件 LUT `S2_LUT_FILE_NOT_IMPLEMENTED`；SDK 非空字幕冻结未改；只 Linux 不写六端；音频码率不发明 kbps。未宣称一致 | 用户 t556u |
| 203 | `studio_sdk.dart`；`s5_rate_capture_frames_encode_s1_test.dart`；`s5_retime_both_sides_refuse_test.dart`；`product_shell_program_audio_evaluator.dart`；`design.md` §4.2/§4.7 | 单轨非空 capture + rate≠1 仍走 native；变速测用纯色/只看非静音；重复 decodeSampleCount | native `target_ticks` 不乘 rate，抽帧原速 | **修改前**：`simpleS1UncompressedEncode = captureFrames.isEmpty \|\| needsRemap \|\| multiVideoTracks`；单轨非空 capture 无 remap 走 native；rate=2 画面测纯红、声音只 assert peak>0.001；evaluator 重复键 `decodeSampleCount`。**修改后**：并入 `hasConstantLinearNonUnitRate`；rate≠1 抽帧走 encodeS1 未压缩节目帧（`program-rgba-before-first-encode`，`videoReencodedAfterCompose=false`）；rate=1 保持 native YUV 路径。专测：前红后蓝源 + rate=2，frame0 红、时间线中点蓝；预览合成器节目帧与 encodeS1 抽帧逐字节相同。声音：prepare PCM 与同源 sm_decode + `mapConstantRateStereoPcm(rate=2)` 对照 **maxAbs=0 meanAbs=0**。去掉重复键；非嵌入路径补 `decodeSampleCount`。piecewise 仍拒。S2 文件 LUT、SDK 非空字幕冻结、S6 六端、音频码率：**无真实同一合成器实现，不标完成、不发明 kbps、不改冻结测试**。未推送；**不得宣称一致** | 用户 t556u |
| 204 | `s5_rate_capture_frames_encode_s1_test.dart` | 上刀 rate 抽帧测未真正调用 `exportVideo`；声音只是同源公式自比 | 行为缺口：门控字符串测 + 直调 encodeS1 | **修改前**：rate=2 抽帧行为只调 `encodeS1ProgramFrameSequence`；声音 `AUDIO_RATE2_FORMULA` 是 prepare 对 `mapConstantRateStereoPcm` 自比。**修改后**：补真正 `w.exportVideo` 行为测——单轨、非空 `captureFrames`、无 remap、恒定 linear rate=2、前红后蓝源：抽帧 stage=`program-rgba-before-first-encode`，`videoReencodedAfterCompose=false`，起点红/中点蓝，与预览合成器同交付帧节目帧逐字节相同；rate=1 同类抽帧仍 `actual-yuv420-before-encoder`。另：rate=2 导出 mux 节目 PCM 后解码 AAC 对预览 `prepareProgramAudio`：prepFrames=48000、decFrames=48128、frameDelta=128=expectedPad（AAC 1024 尾部填充）、compareN=48000 时 maxAbs≈0.00698、meanAbs≈0.000845、signalPeak≈0.0916、tailPeak≈0.00435；**不是**同源公式自比，**不写成成片声音已一致**。工程 schema 无时间线绑定 LUT 字段（无 lut/cube/lookup 可绑定键），保持 `S2_LUT_FILE_NOT_IMPLEMENTED`，不用 ffmpeg lut3d。SDK 非空字幕冻结、S6 六端、音频码率：**不改冻结、不发明 kbps、不把 Linux 写成六端**。未推送；**不得宣称一致** | 用户 t556u |
| 205 | S2 LUT / 字幕冻结 / S6 / 音频码率 | 其余缺口 | 仍缺 | **保持诚实拒绝**：文件 LUT 无工程可绑定字段 → `S2_LUT_FILE_NOT_IMPLEMENTED`；非空字幕冻结未改；只 Linux 不写六端；音频码率不发明 kbps。分段变速/速度曲线仍拒。未宣称一致 | 用户 t556u |
| 206 | `export_timeline_clone.dart`；`export_timeline_clone_test.dart`；`professional_workbench_controller.dart`；`professional_workbench_panels.dart`；`export_clone_queue_marks_test.dart` | 单独编辑清单（3.9 第 5 条；Task 13 Step 2） | `listExportCloneEdits` 返回全部调用方摘要，任务固定之后的编辑也在内；渲染队列只有克隆标明，用户看不到清单 | **修改前**：清单是编辑日志，不是固定版相对导出开始时快照的结构差异；界面不展示。**修改后**：比较已任务固定时的固定版（未固定时为工作副本）与 `exportStartSnapshot`，按 id 对照平面 clips、内嵌 projectDocument 轨道片段、字幕、媒体版本、增益、字幕字体和其余顶层键。调用方摘要不参与。固定之后对工作副本的编辑不进这一次清单；再次固定后新固定版才列入。已有渲染队列对话框在任务固定标明下显示清单（key `pro-queue-export-clone-edit-list`），无差异时写「这一次固定版相对导出开始时快照没有单独编辑」。旧测试断言摘要 `'add font fallback'`，与结构差异冲突，改为断言条目含「字幕字体」和 `Fallback`。已知小缺口：同一 id 只在平面 clips 与 projectDocument 其中一处被删时写成「内容变化」；带 id 的字幕只改顺序不列出；projectDocument 轨道片段以外的变化合成一条笼统说明。产品壳导出开始即固定克隆，且尚无单独编辑导出克隆的入口，所以界面上这一次清单通常是没有单独编辑。字幕 SDK 导出仍被 fontRefs 可写拒绝和冻结测试挡住。未推送；不得宣称一致 | 用户 t556u |
| 207 | `export_timeline_clone.dart`；`export_timeline_clone_test.dart` | 单独编辑清单：只从内嵌 projectDocument 删片段 | 同一 id 只在平面 clips 与 projectDocument 其中一处被删时写成「片段内容变化」 | **修改前**：片段是否还在用平面 clips 与 projectDocument 轨道片段的并集判断，只删工程文档里的片段会写成「片段 c2 内容变化」。**修改后**：克隆任一侧带 projectDocument 时，片段删除/新增以工程文档轨道片段为准（导出合成读 `fixedProjectJson`）；其余片段时间位置也优先用工程文档的 `timelineRange`。专测：只从内嵌 projectDocument 去掉 c2，清单含「删除片段 c2」。先失败后通过。带 id 字幕只改顺序、projectDocument 轨道片段以外的变化仍是笼统说明。产品壳尚无单独编辑导出克隆入口。未推送；不得宣称一致 | 用户 t556u |
| 208 | `studio_sdk.dart`；`export_video_audio_sample_rate_test.dart` | 44.1 kHz 成片音频是否被 AAC 编码两次 | encodeS1 已在首次 AAC 编码前对未压缩节目 PCM 做 `aresample=44100` 并回传 `exportAudioSampleRateHz`；SDK `_exportVideo` 之后在 `renderAudio && outAudioHz != 48000` 时再 `remuxExportAudioSampleRate`（再 aresample + AAC），默认空 `captureFrames` 走 encodeS1，产品 `export-video` 可能二次编码音频 | **修改前**：SDK 不读 `exportAudioSampleRateHz`，encodeS1 已按 44.1 kHz 编码的文件再转一次。**修改后**：当 `result['exportAudioSampleRateHz']` 等于请求的 `outAudioHz` 时跳过第二次 remux；校验用的 `outAudioSamples` 仍换成保持节目时长的输出样本数，否则时长对照会按 48 kHz 样本数失败。回执增加 `audioSampleRateAppliedInEncodeS1`。专测 `exportVideo 44.1 kHz` 断言该标志为 true，输出采样率 44100，时长约 1s，通过。native `renderAsync` 不写该字段，那条路径仍会 remux。未推送；不得宣称一致 |
| 209 | `export_timeline_clone.dart`；`export_timeline_clone_test.dart` | 单独编辑清单：带 id 的字幕只改顺序 | 行 207 已知小缺口：带 id 的字幕只改顺序不列出 | **修改前**：`_diffIdentifiedList` 按 id 比内容，不比顺序；专测先失败，清单为空。**修改后**：两边都有的字幕 id，按各自列表中的先后比较；顺序不同则列出「字幕顺序变化：… → …」。专测：cap-a、cap-b 对调后固定，清单含「字幕」和「顺序」，先红后绿。document 克隆测试 +20 全过。projectDocument 轨道片段以外的变化仍是一条笼统说明。产品壳尚无单独编辑导出克隆入口。未推送；不得宣称一致 | 用户 t556u |
| 210 | `export_timeline_clone.dart`；`export_timeline_clone_test.dart` | 单独编辑清单：projectDocument 轨道片段以外的变化 | 行 207/209：这一类变化合成一条笼统说明 | **修改前**：只写「工程文档（projectDocument）中轨道片段以外的内容变化」。**修改后**：去掉轨道片段后，工程文档字幕按 id 和顺序单独列出（名词「工程文档字幕」）；其余顶层键各列「工程文档（projectDocument）中「键」变化（不含轨道片段）」。只有一侧不是对象时才保留笼统说明。专测：只改内嵌工程文档里 cap-anchor 的 text，清单含「工程文档」和「字幕」，不含笼统句，先红后绿。克隆测试 +21 全过。产品壳尚无单独编辑导出克隆入口。未推送；不得宣称一致 | 用户 t556u |
| 211 | `export_timeline_clone.dart`；`export_timeline_clone_test.dart` | 单独编辑清单：只从平面 clips 删片段 | 行 206/207：同一 id 只在平面 clips 被删、工程文档仍保留时写成「片段内容变化」 | **修改前**：有 projectDocument 时删除/新增虽以工程文档为准，内容比较仍并看平面 clips；只从平面 clips 去掉 c2 会写成「片段 c2 内容变化」。**修改后**：有 projectDocument 时内容变化只比工程文档轨道片段；平面 clips 与工程文档不一致的删除/新增/内容另列「平面 clips …」，不误标成笼统内容变化。专测：只从平面 clips 去掉 c2，清单含「平面 clips」和「删除」与 c2，不含「片段 c2 内容变化」。先红后绿。克隆测试 +22 全过。产品壳尚无单独编辑导出克隆入口。未推送；不得宣称一致 | 用户 t556u |
| 212 | `workbench_session.dart`；`proxy_prerender_workbench_test.dart`；`commercial_e2e_more_chains_linux_test.dart` | 3.10 产品壳演示生成代理未选 proxy720p | `generateDemoHighResProxy` 写死源 3840×2160，且不传 `preferredTier`，4K 走 recommend→quarter（960×540）；行 148 写明工作台演示应对 proxy720p 短边≤720 返回 null 并提示，但演示从不选该档 | **修改前**：硬编码 4K + 默认 quarter。**修改后**：`preferredTier: proxy720p`；源尺寸改为可设的 `demoProxySourceWidth`/`demoProxySourceHeight`（默认仍 3840×2160，不经 dart:io 探测）；短边≤720 时 plan 为 null，提示「源短边不大于 720，不生成代理 720P」。不改 rgba128 元数据限制、不改 5000 kbps 临时值。专测：默认演示计划为 proxy720p 1280×720；短边 720 跳过。workbench +2、ops5+e2e 相关通过。未推送；不得宣称一致 | 用户 t556u |
| 213 | `export_timeline_clone.dart`；`export_timeline_clone_test.dart` | 单独编辑清单：带 id 的片段只改顺序 | 行 209 只补了字幕顺序；平面 clips / 工程文档轨道片段只改先后时清单为空 | **修改前**：片段按 id 比有无与内容，不比顺序。**修改后**：无 projectDocument 时列「片段顺序变化」；有 projectDocument 时工程文档轨道片段列「片段顺序变化」，平面 clips 顺序另列「平面 clips 片段顺序变化」。专测：平面 clips 对调、轨道 items 对调，先红后绿。克隆测试 +24 全过。产品壳尚无单独编辑导出克隆入口。未推送；不得宣称一致 | 用户 t556u |
| 214 | `studio_sdk.dart`；`s1_native_cpu_frame_source.dart`；`studio_desktop_shell_app.dart`；`apps/studio_demo/lib/main.dart`；`s1_workbench_external_media_picture_test.dart` | 工作台素材无 CAS blob 时画面采样被可写准入拒绝 | 工作台 NLE 适配器写入 asset `status: missing`、`originalBlobHash: null`。节目声音在 Map 副本上补 externalLocator 后能打开媒体文件；画面经 `TimelineVideoGraph` → `requireLocalEditingWritable` 抛 `FEATURE_NOT_IMPLEMENTED`。不能把带 `/` 的路径写入 `externalLocator`（schema Id），也不能放宽 fontRefs 可写准入 | **修改前**：时间线画面预览和工作台节目合成在构图前被可写准入拒绝，打不开媒体库原文件。**修改后**：采样专用副本：`previewAssetUriResolver` 给出本地文件时，导入 BlobStore，仅在副本上把该 asset 标为 ready 并写入 original blob 元数据与相同 contentFingerprint。不持久化工程，不写 externalLocator，不放宽 fontRefs。产品壳用媒体库原文件 URI（`session.media`），不用代理回放源。S1 原生帧源在构造 `TimelineVideoGraph` 之前做同一采样准入。专测：预览与 S1 合成读到红色工作台文件；原文档仍为 missing 且 blob 为空。未推送；不得宣称一致 | 用户 t556u |
| 215 | `professional_workbench_controller.dart`；`s1_export_skips_stale_smart_cache_test.dart` | 智能渲染缓存命中跳过合成器导出 | `_executeStarted` 在 S1 合成器分支之前查询 SmartRenderCache。缓存只由后面的 ffmpeg 回退写入。命中且文件存在时直接完成任务，导出不是合成器节目帧 | **修改前**：合成器已绑定时，旧的非合成器缓存命中仍直接返回。**修改后**：已绑定 native 合成器且任务不是纯音频时，不采用该缓存命中，继续编码合成器节目帧。专测：预先放入旧文件，合成器调用次数大于 0，结果不是缓存命中。先红后绿。未推送；不得宣称一致 | 用户 t556u |
| 216 | `workbench_session.dart`；`studio_desktop_shell_app.dart`；`apps/studio_demo/lib/main.dart`；`proxy_prerender_workbench_test.dart` | 演示生成代理未接真实源片与源尺寸 | `demoProxySourcePath` 与 `demoProxyOutputDir` 没有产品赋值；源尺寸默认 3840×2160。短边≤720 的跳过只在调用方改了尺寸时生效 | **修改前**：演示按钮不读媒体库视频，也不探测源尺寸，计划仍按 4K 占位。**修改后**：未设路径时用媒体库第一条视频的原文件 URI；壳把已有渲染输出目录用作代理输出目录。宿主通过 `demoProxyDimensionProbe` 探测宽高后再做 proxy720p 计划。demo 用 ffprobe。专测：探测 854×480 时计划为 null，提示源短边不大于 720。未改 128 元数据与临时 5000 kbps。未推送；不得宣称一致 | 用户 t556u |
| 217 | `workbench_session.dart`；`program_compositor_monitor.dart`；`professional_workbench_controller.dart`；`s3_program_audio_uses_media_bin_original_uri_test.dart` | 节目声音 locator 跟随代理回放源 | 产品壳画面采样用媒体库原文件 URI（`session.media` → `entry.source.uri`）。监视器与 S1 导出的节目声音在 `prepareProgramAudio` 前的 Map 副本上用 `session.mediaSources` 补 `externalLocator`，它跟随 `proxyMode` / 单条 `proxyOverride`，代理就绪时写入代理文件 | **修改前**：代理模式下节目声音打开代理文件，画面采样打开媒体库原文件，两边源不同。**修改后**：新增 `originalMediaBinUriByAssetId`（只读媒体库条目的原文件 URI，不看代理模式）；两个节目声音 locator Map 改用它。只改 Map 副本，不持久化工程，不改代理生成、代理 128 元数据、节目帧上限、导出预设和码率。专测：媒体库条目原文件与 half 代理 URI 不同、代理模式 half 时 `mediaSources` 返回代理；监视器播放和 S1 导出传给 `prepareProgramAudio` 的 asset `externalLocator` 为原文件路径。先红（两处都得到代理路径）后绿。`proxy_discard_ui_test`、`proxy_repair_ui_test` 在改前 HEAD 已失败，与本刀无关。未推送；不得宣称一致 | 用户 t556u / t557u / t558u |
| 218 | `packages/studio_sdk/lib/studio_sdk.dart`；`sdk_export_play_workbench_missing_asset_test.dart` | SDK `exportVideo` / `playTimeline` 在采样准入前对 `current` 做可写准入 | `_exportVideo` 与 `playTimeline` 在 `admitWorkbenchMediaForPictureSampling` 之前对 `current` 调 `requireLocalEditingWritable`；工作台素材 `status: missing`、`originalBlobHash: null` 时抛 `FEATURE_NOT_IMPLEMENTED`，而 `previewTimelineAt` 已能采样。工作台 NLE 适配器还写占位流：流 id `$assetId-video`/`$assetId-audio`、`codec: 'unknown'`、`color`/`width`/`height` 为 null，`TimelineVideoGraph` 抛 `TIMELINE_SCALING_UNSUPPORTED` | **修改前**：SDK 导出与 Foundation 播放在可写准入处拒绝无 blob 的工作台素材。**修改后**：两处先算 `sampled = await admitWorkbenchMediaForPictureSampling(current)`；可写准入、字幕拒绝（不删字幕）、S2 效果准入、`TimelineVideoGraph`、blob 解析、合成器 `fixedProjectJson`/`liveDocument` 用采样副本。`snapshot` 仍是 `current`：导出返回的 `snapshotHash`/`revision`、`_playbackHash`、`current.hash != snapshot.hash` 不变。采样副本上对占位流只从探测文件补流事实（同类型探测流唯一时），保留原流 id；导出按记录的探测流 index 取探测流，SDK 自己写的 `$assetId:stream-N` 流仍按位置取。不持久化工程，不写 externalLocator，不放宽 fontRefs 与字幕冻结拒绝。专测（测试专用：直接改 SQLite `snapshots`/`project_heads` 写入 missing 文档，公共存储 API 拒绝该文档，未加生产绕过）：导入真实音视频后改成 missing，导出与播放通过且返回原 `snapshotHash`，存储仍 missing、blob 为空；占位流事实用例导出与内嵌声音播放通过，存储流仍为 unknown。先红（`FEATURE_NOT_IMPLEMENTED`，占位流 `TIMELINE_SCALING_UNSUPPORTED`）后绿。SDK `preview_export_consistency` 另有 5 个既有失败（静帧 letterbox×4、demo 字体注入），改前改后相同。未推送；不得宣称一致 | 用户 t558u |
| 219 | `timeline_graph.dart`；`s1_native_cpu_frame_source.dart`；`studio_sdk.dart`；`s1_video_source_fits_program_canvas_test.dart` | 视频源尺寸与序列画布不同 | `TimelineVideoGraph` 在视频流宽高不等于画布时抛 `TIMELINE_SCALING_UNSUPPORTED`；工作台空工程画布为 720×1280。静帧图片已在 S1 合成后等比适配加边，视频没有 | **修改前**：视频源与画布尺寸不同时，S1 合成器采样和 SDK `exportVideo` 在构图前被 `TIMELINE_SCALING_UNSUPPORTED` 拒绝。**修改后**：`TimelineVideoGraph` 新增可选 `allowSourceCanvasMismatch`（默认 false）。只有 S1 合成器采样路径打开它：`S1NativeCpuFrameSource` 的单轨与叠轨图，以及作为其 `previewDocumentAt` 绑定的 `previewTimelineDocumentAt`。S1 单轨与叠轨在解码后对视频也按 `fitProgramRgbaIntoOutput` 等比适配到节目画布（叠轨透明边，同静帧）。SDK `exportVideo` 只在走 S1 合成器分支时打开（预扫描恒定 rate≠1，结合 captureFrames、多轨、postCompose remap 判断）；native `renderAsync` 分支与 `adoptPreservedResources` 保留原拒绝。专测：320×180 红色视频、画布 720×1280，S1 节目帧为 720×1280，顶部黑边、中心红色；SDK 导出文件 ffprobe 为 720×1280。先红后绿。SDK consistency + dissolve 测试中 6 个既有失败改前改后相同（含 dissolve 的 different-size originals 用例，期望 128 实得 160）。未推送；不得宣称一致 | 用户 t558u |
| 220 | `s1_video_source_fits_program_canvas_test.dart` | 行 219 专测 fixture 路径 | 行 219 专测写 `../../fixtures/project/local-video.json`，只在 `packages/studio_sdk` 目录下能找到；从仓库根运行时合成器用例 `PathNotFoundException` | **修改前**：从仓库根运行，行 219 合成器用例因 fixture 路径失败。**修改后**：新增测试内 `_fixturePath`，依次尝试 `fixtures/project/local-video.json`（仓库根）与 `../../fixtures/project/local-video.json`（包目录）。只改测试路径，不改生产代码。从仓库根与包目录运行该专测均 2 例通过；从仓库根同时运行 `s1_workbench_external_media_picture_test` 通过。未推送；不得宣称一致 | 用户 t558u |
| 221 | `packages/studio_sdk/lib/studio_sdk.dart`；`s1_video_source_fits_program_canvas_test.dart` | Foundation 静止时间线预览 `previewTimelineAt` 拒绝视频源尺寸≠画布 | 行 219 只让 S1 合成器采样路径允许尺寸不同并适配。`previewTimelineAt`（FoundationApp 的 `preview-clip-opacity` 静止预览按钮调用）仍在 `TimelineVideoGraph` 抛 `TIMELINE_SCALING_UNSUPPORTED`，返回的帧也是源尺寸 | **修改前**：Foundation 静止预览对源尺寸与画布不同的视频拒绝。**修改后**：`previewTimelineAt` 以 `allowSourceCanvasMismatch: true` 调用 `_previewTimelineDocument`，再用 `_fitPreviewFrameToSequenceCanvas` 把返回帧按 `fitProgramRgbaIntoOutput` 等比适配到序列画布（不透明黑边），pts 等元数据保留。`adoptPreservedResources` 仍用默认拒绝。产品监视器用 `ProgramCompositorMonitor`（S1 合成器），不走此路径。专测：320×180 红色视频、存储画布 720×1280（测试专用直接改 SQLite），`previewTimelineAt` 返回 720×1280，顶部黑边、中心红色；先红后绿。从仓库根运行 SDK consistency + dissolve：2 个失败均为改前已有（native CPU 帧源 `database has already been closed`；dissolve different-size originals 期望 128 实得 160）。未推送；不得宣称一致 | 用户 t558u |
| 222 | `packages/studio_sdk/lib/studio_sdk.dart`；`foundation_audio_clock_original_canvas_fit_test.dart` | Foundation 音频时钟播放画面读 rgba128 存储代理 | `_renderTimelineFromAudioClock` 构图图未开 `allowSourceCanvasMismatch`；简单分支 `_loadStoredProxy` 读 rgba128（无代理抛 `TIMELINE_PROXY_REQUIRED`）。产品壳监视器用 S1 合成器；FoundationApp `_requestTimelineVideo` 走此路径 | **修改前**：源≠画布时抛 `TIMELINE_SCALING_UNSUPPORTED`；无代理时无法出画面；有代理时像素是 128 上限。**修改后**：构图图开 `allowSourceCanvasMismatch`；简单与效果分支用 `previewAssetSource` 读原片（`assetDocument: _playbackSnapshot`），再 `_fitPreviewFrameToSequenceCanvas`。有 `proxyRefs` 时仍算 `proxyIndex`；无代理时 index=-1，不抛 `TIMELINE_PROXY_REQUIRED`。代理 128 文件限制未改。专测：无代理、画布 720×1280、源 320×180，帧为 720×1280、黑边+红心、index=-1；有代理时 index≥0 且像素 320×180（非 128）。先红后绿。`timeline_video_test` 因本机 Pulse `AUDIO_DEVICE_LOST` 未复跑通（环境）。未推送；不得宣称一致 | 用户 t558u |
| 223 | `packages/studio_sdk/lib/studio_sdk.dart`；`foundation_play_workbench_audio_stream_id_test.dart` | Foundation `playTimeline` 持久音频轨占位流 id | 工作台 NLE 适配器流 id 为 `$assetId-audio`；`playTimeline` 用 `$assetId:stream-N` 在探测流里 singleWhere，占位 id 无匹配抛 Bad state；且 contentHash 比较含 id | **修改前**：采样副本刷新占位流事实后，持久音频轨播放仍因流 id 模式对不上失败。**修改后**：持久音频分支用 `_probedStreamFor` 取探测流，contentHash 比较去掉 id（对齐导出）。专测：ExtractAudioClip 后改成 missing+`$assetId-audio`，resolver 给原文件，`playTimeline` 通过且存储仍 missing/unknown。先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 224 | `s1_video_source_fits_program_canvas_test.dart` | 大于画布的视频源适配缺专测 | 行 219 只覆盖源小于画布（320×180→720×1280）。代码路径已对视频做 `fitProgramRgbaIntoOutput`，但缺大于画布用例 | **修改前**：无专测证明 1920×1080 源装进 720×1280 画布。**修改后**：专测导入 1920×1080 红色视频后改画布为 720×1280（测试专用 SQLite），S1 合成帧为 720×1280，顶部黑边、中心红色。生产代码未改。未推送；不得宣称一致 | 用户 t558u |
| 225 | `packages/studio_sdk/lib/studio_sdk.dart`；`foundation_multi_video_track_preview_test.dart` | Foundation 静止预览与音频时钟多视频轨 | `previewTimelineAt` / `_renderTimelineFromAudioClock` 经 `TimelineVideoGraph` → `admitS5ProgramScope` 抛 `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED`；产品监视器与 encodeS1 已用 S1 叠轨 | **修改前**：多视频轨 Foundation 用户可见预览拒绝。**修改后**：多轨时走 `_composeS1StackedProgramFrame`（同 S1 合成器 source-over）；交付帧用序列帧率 `frameIndex(time)` / `presentedSample/48000→frameIndex`（夹到 `[0,frameCount)`），不另造时间。单轨仍走 `TimelineVideoGraph`+原片适配。`TimelineVideoGraph`/`admitS5ProgramScope` 多轨拒绝未删。专测：两轨红下蓝上，`previewTimelineAt` 与音频时钟帧与同 deliveryFrame 的 S1 合成器像素一致。先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 226 | `packages/studio_sdk/lib/studio_sdk.dart`；`capture_frames_source_canvas_mismatch_encode_s1_test.dart` | native renderAsync 源≠画布 + 非空 captureFrames | `exportUsesNativeRender` 为真时 `allowSourceCanvasMismatch:false`，源尺寸≠画布抛 `TIMELINE_SCALING_UNSUPPORTED`；native 抽帧是源像素不是适配后节目画布 | **修改前**：单轨、非空 captureFrames、rate=1、无 remap、源≠画布 → 构图图拒绝。**修改后**：预扫描 `prescanSourceCanvasMismatch`，写入 `exportUsesNativeRender` 与 `simpleS1UncompressedEncode`；改走 encodeS1，抽帧 `program-rgba-before-first-encode` 为适配后画布尺寸。源=画布仍 `actual-yuv420-before-encoder`。未改冻结字幕/fontRefs。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 227 | `s5_multi_video_different_size_stack_test.dart` | 多轨不同尺寸视频缺专测 | 已有上层图片 letterbox 专测；两视频轨源尺寸彼此不同且不同于画布的叠轨可见性未专测 | **修改前**：无专测证明两视频源彼此不同且都≠画布时的叠轨。**修改后**：补 S1 专测：下 320×180 红、上 80×80 蓝、画布 480×360；节目帧 480×360；角落节目黑底；侧边露出下层红；中心上层蓝。生产叠轨透明垫路径未改（已正确）。未推送；不得宣称一致 | 用户 t558u |
| 228 | `packages/studio_sdk/lib/studio_sdk.dart`；`foundation_multi_track_delivery_floor_test.dart` | Foundation 多轨交付帧用 tiesToEven | 设计 3.5：播放头 p∈[frameTime(k), frameTime(k+1)) 显示交付帧 k，`frameIndex(p, Rounding.floor)`；`TimelineVideoGraph.sampleFrame` 已用 floor。多轨路径（音频时钟约 1165、静止约 1711）用了 tiesToEven，帧区间后半会跳到下一交付帧 | **修改前**：多轨 playhead→delivery 用 tiesToEven。**修改后**：改为 `Rounding.floor`；`frameCount(duration)` 仍 tiesToEven；夹到 `[0,frameCount)` 不变。专测：30fps 中点 1.5/30，floor=1（红）tiesToEven=2（蓝），`previewTimelineAt` 与 S1 floor 像素一致且≠下一帧。先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 229 | `program_compositor_monitor.dart`；`monitor_delivery_frame_floor_test.dart` | 产品壳监视器交付帧用截断微秒整除 | 设计 3.5 要求有理数 `frameIndex(p, Rounding.floor)`。监视器 `_deliveryFrameIndex` 用 `frameUs=(1e6*den)~/num` 再 `us~/frameUs`；fps30 时 us=66666 → 2，有理数 floor → 1 | **修改前**：截断微秒整除。**修改后**：`deliveryFrameIndexFromPlayheadUs` 把 `playheadUs` 换成有理秒 `us/1e6`，再 `FrameRate.frameIndex(..., Rounding.floor)`。专测：30 与 30000/1001 在帧尾附近与旧整除分叉处 floor 正确。另记录：产品导出 `frameCount=(timelineDurationUs+frameUs-1)~/frameUs`，而 `timelineDurationUs` 至少 10s（`secondDurationUs*10`），与 NLE 序列时长有理 frameCount 可能不同；同一播放头下交付帧序号已按 floor 对齐，本刀不改 10s 下限以免动冻结产品行为。未推送；不得宣称一致 | 用户 t558u |
| 230 | `professional_workbench_controller.dart`；`s1_export_frame_count_matches_sequence_duration_test.dart` | 产品 S1 导出 frameCount 用 10s 会话垫 | `timelineDurationUs` 至少 10s；S1 导出 `(durationUs+frameUs-1)~/frameUs` 约 301 帧，而固定克隆 NLE 序列时长只有内容长度；真 `S1NativeCpuFrameSource` 对越界抛 `S1_DELIVERY_FRAME_OUT_OF_RANGE` | **修改前**：短时间线 S1 导出按 10s 垫请求交付帧越界失败。**修改后**：有 `fixedProjectJson` 时用序列 `duration` 的有理 `frameIndex(..., tiesToEven)` 作 frameCount（与 graph/encodeS1 同网格）；无固定工程时仍回退会话整数 ceil。UI 10s 尺垫不改。专测：清 demo 后 100ms 片段，导出成功且 maxIndex=2。先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 231 | `professional_workbench_panels.dart`；`professional_workbench_controller.dart`；`s1_export_pins_output_selection_at_enqueue_test.dart` | 产品渲染队列未接导出档且 enqueue 不钉 selection | `showProfessionalQueue` 无分辨率/帧率等控件；`ProfessionalWorkbenchController.enqueue` 不传 `outputSelection`，任务保持 `ExportOutputSelection.raw()`；S1 虽读 `started.outputSelection` 仍是 raw | **修改前**：产品壳导出档只在 foundation `studio_editor_ui` 面板；产品渲染队列入队无法钉非 raw selection。**修改后**：渲染队列复用 foundation 同一套 option key/label（followCanvas/720/1080/2k/4k/custom、竖屏、followSequence/24/25/30/50/60、48000/44100、视频码率档仅标签）；`buildExportOutputSelectionFromUi` 后 `enqueue(..., outputSelection:)` 钉到 `RenderJob`；之后改对话框不影响已入队任务；S1 用钉住的 selection。不改代理 128、导出预设码率、字幕 refusal、UI 10s 尺垫。专测：custom 8×4 + 24fps + 44100 钉住且 ffprobe 宽高/帧率命中；后入队 720 不改前任务。先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 232 | `s1_offline_program_frame_export_io.dart`；`s1_offline_program_frame_export_stub.dart`；`professional_workbench_controller.dart`；`s1_export_honors_queued_preset_codec_test.dart` | 产品 S1 编码忽略入队 ExportPreset | `showProfessionalQueue` 可入队 `prores`/`webm`；`_executeStarted` 调 `encodeS1ProgramFrameSequence` 不传 preset；encode 写死 `-c:v libx264` 与 `-f mp4`；输出名已是 `.mov`/`.webm` 但字节仍是 h264 mp4 | **修改前**：ProRes/WebM 任务成片仍是 h264/mp4。**修改后**：`encodeS1` 增加 `ExportPreset preset`（默认 h264）；复用既有 `_codecArgs` 映射：prores→`prores_ks` profile 3 + mov；webm→libvpx-vp9（或缺则 libvpx）+ 预设 8000k + webm；h264 保留原 S1 libx264（level/colors/veryfast），不加 12000 kbps `-b:v`。mux 时音频跟预设（aac / pcm_s24le / opus），44100 仍 aresample；audioOnly 仍绕过 S1。controller 传 `started.preset`。不改预设常量、不映射视频码率档 kbps、不发明音频 kbps、不放宽字幕/fontRefs。专测 ffprobe：prores→prores/mov，webm→vp9/webm，h264→h264/mp4；并复跑 pin selection 专测。先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 233 | `s1_offline_program_frame_export_io.dart`；`s1_offline_program_frame_export_stub.dart`；`professional_workbench_controller.dart`；`audio_only_export_uses_program_pcm_test.dart` | 产品队列纯音频导出绕开节目声音 | `_executeStarted` 仅在 `!isAudioOnly` 进 S1；纯音频走 `resolveRenderInputs(audioOnly: true)` + `FfmpegRenderExecutor` trim/concat；`resolveRenderInputs` 跳过 `rate!=1`，无音频轨输入时回退任意已绑定媒体；可命中 SmartRenderCache （缓存由 ffmpeg 回退写入，可能不是节目声） | **修改前**：纯音频成片不是监视器播的节目 PCM。**修改后**：纯音频走与 S1 相同的任务固定克隆优先 / 否则工作台工程文档 + `includeEmbeddedAudioInProgramAudio`/`limiterChoice` 的 `prepareProgramAudio`；`encodeProductShellProgramAudioOnly` 把 48 kHz 节目 PCM 编进 m4a/AAC，码率用既有 `ExportPreset.audioOnly.audioBitrateKbps`（256），不新造 kbps、不映射码率档；`outputSelection` 要 44100 时用与 encodeS1 相同的 aresample+时长保持；监视器不可播或 prepare 无贡献时诚实失败，不发明导出专用声、不回退任意媒体；纯音频不复用 SmartRenderCache。不改 UI 10s 尺垫、不发明片尾播放头画面、不放宽字幕/fontRefs、Foundation Export MP4 不加 ProRes/WebM。专测：解码相关于节目 PCM；executor 被调用则抛；缓存命中不替换；不可播失败；44100 ffprobe。先红后绿。未推送；不得宣称一致 | 用户 t558u |

---

| 234 | `professional_workbench_controller.dart`；`unbound_compositor_h264_fails_honestly_test.dart` | 非纯音频未绑合成器仍走 trim/concat 或 SmartRenderCache | `_executeStarted` 仅在 compositor+native 绑定时进 S1；未绑定且非 audioOnly 时先可能命中 ffmpeg 回退写入的 SmartRenderCache，否则 `resolveRenderInputs` + `FfmpegRenderExecutor` trim/concat，监视器已拒绝色块节目帧却可出成片 | **修改前**：未接 native CPU 合成的非纯音频任务可缓存命中或 trim/concat 出片，与监视器诚实状态不一致。**修改后**：非纯音频且 `programCompositor==null` 或 `nativeFrameSource==null` 时在缓存/回退之前诚实失败（文案对齐监视器：未接 native CPU 合成，不以 trim/concat 或缓存冒充节目帧）；不调用 fallback executor；不复用 SmartRenderCache。已绑定合成器仍走 S1；纯音频节目 PCM 路径（行 233）不动。不改 UI 10s 尺垫、不发明片尾播放头画面、不放宽字幕/fontRefs、不映射码率档 kbps。专测：未绑定/native=null 的 h264 失败且 executeCount=0；绑定仍 OfflineRenderOutlet；复跑 audio_only 专测。先红后绿。未推送；不得宣称一致 | 用户 t558u |

| 235 | `professional_workbench_controller.dart`；`task7_export_compositor_gap_test.dart` | 入队说明仍写默认导出非合成器；trim/concat 尾段已不可达 | `bindExportCloneForExportStart` 在缺 native 时写「默认导出仍非合成器节目帧序列」；行 234 之后 `_executeStarted` 末尾的 `resolveRenderInputs` + `renderExecutor.execute` 没有任何任务能到达：非纯音频未绑定在顶部诚实失败，已绑定非纯音频从 S1 返回，纯音频从节目 PCM 返回 | **修改前**：入队说明暗示缺 native 时仍有一条非合成器默认导出；死代码 trim/concat 尾段仍在。**修改后**：缺 native 的入队说明改为与执行时诚实失败一致：「导出任务已绑定克隆；缺 native CPU 合成源。非纯音频导出执行时诚实失败：节目合成器未接 native CPU 合成（真实媒体）。不以 trim/concat 或缓存冒充节目帧。」保留「非纯音频」，因为纯音频未接合成器仍走节目 PCM。删除不可达 trim/concat 尾段。`resolveRenderInputs` 已无调用方，未删。更宽的一组失败（队列入队按钮在 1100 高测试面外、监视器交付帧测试用整数微秒截断落在帧 1 之前、Phase 37.05 仍期望已删除的 fallback `renderExecutor.execute` 收到 finisher bake）在已提交 `4b9f1475` 同样失败，不是本切片引入。finisher bake 仍在入队钉住，S1 与纯音频节目 PCM 都不读取。不改 UI 10s 尺垫、不发明片尾播放头画面、不放宽字幕/fontRefs。专测：入队说明精确匹配新句，且不含「仍非合成器节目帧序列」「默认导出」。未推送；不得宣称一致 | 用户 t558u |

| 236 | `professional_workbench_controller.dart`；`pinned_finisher_bake_fails_honestly_test.dart`；`phase37_workbench_assembly_test.dart`；`task7_export_binds_clone_on_enqueue_test.dart`；`task7_monitor_samples_workbench_not_workspace_test.dart` | 入队钉住的成片精修 bake 被 S1/节目 PCM 静默丢掉；两条专测断言与有理数 floor、队列滚动不符 | 行 234 删除 trim/concat 后，`pinnedParameters['finisherBakeVideo'/'finisherBakeAudio']` 仍写入，但剩余导出路径不读。设计 4.6：精修若保留，必须由同一合成器在两个出口同样处理，否则不能默认开启却声称一致。队列入队按钮在参数档之下，1100 高测试面点不到。监视器交付帧测试 `1_000_000 ~/ 24 = 41666` 仍在帧 0（`41666×24/1e6 < 1`），期望 1 与理由「用 24fps」相反 | **修改前**：已规划的 bake 可被导出丢掉；两条专测失败。**修改后**：执行开始时若钉住的 video/audio bake 图非空，在未绑定合成器判断之前诚实失败：「成片精修烘焙已钉在这次导出任务上，节目合成器的监视器和导出都不施加这套 bake。不以导出专用滤镜冒充节目帧。」不把 ffmpeg bake 接到合成器，不恢复 trim/concat。Phase 37.05 改为断言钉住的图仍在任务上，且执行失败、fake executor 未被调用。入队克隆测试先 `ensureVisible` 再点入队按钮。监视器测试改拖到 `ceil(1e6/24)=41667`，期望交付帧 1。不改 UI 10s 尺垫、不发明片尾画面、不放宽字幕/fontRefs。未推送；不得宣称一致 | 用户 t558u |

| 237 | `professional_workbench_controller.dart`；`queued_job_keeps_its_export_clone_test.dart` | 后一次入队会换掉控制器上唯一的导出克隆；克隆载荷把内嵌声音和限幅写死为 false | 控制器只有一个 `exportTimelineClone`。每次 `enqueue` 都调用 `bindExportCloneForExportStart`，后一次入队替换前一次的克隆。设计 3.9 第 1 条：一次导出任务开始使用导出克隆时，固定这一次任务所用的克隆内容。执行时 S1 与纯音频若读控制器最新克隆，早先排队的任务会用上后来的克隆。克隆载荷原先写死 `'includeEmbeddedAudioInProgramAudio': false` 和 `'limiterChoice': {'enabled': false}`，而设计 3.9 第 2 条、4.8 第 5 条要求快照固定用户当时的限幅选择，内嵌声音也要随这份任务固定内容走 | **修改前**：排队中的较早任务在执行时可能读到后来入队替换的导出克隆；克隆不记录入队时的内嵌声音标志和限幅选择。**修改后**：入队时把这一次任务固定的导出克隆时间线写入该任务的 `pinnedParameters['exportCloneTaskFixedTimeline']`。克隆载荷改为写入入队时控制器上的 `includeEmbeddedAudioInProgramAudio` 与 `limiterChoice.enabled`。S1 合成快照、S1 节目声音计划和纯音频节目声音计划优先读该任务钉住的克隆；没有钉住时才回退控制器上的最新克隆。不发明导出克隆打开入口或按钮名。S1 导出帧率仍用执行时的控制器 `sequenceFrameRate`，未改。作业结果 `durationUs` 仍是会话时间线时长（含 10s 尺垫），队列界面不显示它，未改。不改 UI 10s 尺垫、不发明片尾画面、不放宽字幕/fontRefs、不改代理 128。专测：先入队 A（内嵌 true、限幅 true），再换工程并入队 B（内嵌 false、限幅 false）；A 钉住的克隆仍是 A 的工程和标志，B 是 B 的；控制器最新克隆是 B；`debugExportComposeSnapshot(job)` 对 A、B 分别得到各自的固定工程和内嵌标志。相关克隆与导出专测通过。未推送；不得宣称一致 | 用户 t558u |

| 238 | `professional_workbench_controller.dart`；`queued_job_keeps_its_sequence_frame_rate_test.dart` | S1 导出的序列帧率取执行时控制器 `sequenceFrameRate`，不取该任务入队时固定的导出克隆 | 行 237 把任务固定克隆钉在 `pinnedParameters['exportCloneTaskFixedTimeline']`，但 S1 的 `fpsNum`/`fpsDen` 和用它算的 frameCount 仍读控制器当前 `sequenceFrameRate`。入队之后若改了序列帧率，较早任务会按后来的帧率编码。设计 3.9：一次导出任务开始使用导出克隆时，固定这一次任务所用的克隆内容 | **修改前**：排队任务的序列交付网格可以随后来的控制器帧率改变。**修改后**：克隆载荷在绑定导出克隆时写入当时的 `sequenceFrameRate`（`n`/`d`）。S1 执行优先读该任务钉住的克隆上的序列帧率；没有时再读克隆内工程文档的序列 `frameRate`；都没有才回退控制器当前值。输出档里的导出帧率仍由该任务钉住的 `outputSelection` 决定，不把序列帧率当成输出档。不改代理 128、不发明音频码率 kbps、不改 UI 10s 尺垫。专测：入队时 24fps，执行前改成 30fps，ffprobe `r_frame_rate` 仍为 24。未推送；不得宣称一致 | 用户 t558u |

| 239 | `professional_workbench_controller.dart`；`queued_job_keeps_its_media_bin_uri_test.dart` | 产品 S1 / 纯音频导出在执行时用当时的媒体库原始 URI 覆盖工程 `externalLocator` | 设计 3.9 第 2 条：导出期间替换源文件或素材版本，不得改变这一次导出解出的画面和声音。入队后若媒体库把同一素材换成另一个路径，执行时 `patchProductShellAssetExternalLocators` 仍读 `session.originalMediaBinUriByAssetId` 的当前值 | **修改前**：排队任务的节目声音可以读到入队之后才改的媒体库路径。**修改后**：入队时把当时的媒体库原始 URI 映射写入该任务的 `pinnedParameters['exportMediaBinUriByAssetId']`。S1 节目声音和纯音频节目声音执行时优先用该任务钉住的映射。监视器仍用当前媒体库，不改。若素材已有 `originalBlobHash` 且求值器能解析 blob，求值器先读 blob，这条路径不经过该映射。画面采样的 `admitWorkbenchMediaForPictureSampling` 只在素材未就绪时用当前 resolver，未在本切片改。同一路径上的文件内容被原地替换，钉住路径不能固定字节。不改代理 128、不发明导出克隆按钮名、不放宽字幕/fontRefs。专测：入队时原始 URI，执行前换成另一路径，导出 prepare 收到的 `externalLocator` 仍是入队时的原始文件。未推送；不得宣称一致 | 用户 t558u |
| 240 | `program_compositor_contract.dart`；`studio_sdk.dart`；`s1_native_cpu_frame_source.dart`；`professional_workbench_controller.dart`；`s1_workbench_external_media_picture_test.dart`；`queued_job_picture_snapshot_keeps_media_bin_uri_test.dart` | 导出画面采样在素材未就绪或无 blob 时仍用当前 `previewAssetUriResolver` | 设计 3.9 第 2 条：导出期间替换源文件或素材版本，不得改变这一次导出解出的画面和声音。行 239 只钉住节目声音的媒体库 URI。工程资产 `externalLocator` 的 schema 是 Id（`^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$`），不能写入文件路径；把路径写进固定工程会在 `ProjectDocument.fromJson` 报 `SCHEMA_UNION` | **修改前**：入队后媒体库换路径，排队导出的画面采样可以读到后来的 resolver。**修改后**：`NormalizedTimelineSnapshot` 增加可选 `mediaBinUriByAssetId`。产品导出合成快照带上该任务入队时钉住的媒体库 URI 映射（`pinnedParameters['exportMediaBinUriByAssetId']`）。`S1NativeCpuFrameSource` 把该映射交给 `admitWorkbenchMediaForPictureSampling`。映射非 null（含空映射）时只按该映射找文件，不回退到后来的 live resolver。监视器快照不带该映射，仍用 live resolver。不把文件路径写入工程 `externalLocator`。若素材已有 `originalBlobHash` 且状态 ready，采样不走该映射。同一路径文件字节被原地替换，钉住路径不能固定字节。不改代理 128、不发明导出克隆按钮名、不放宽字幕/fontRefs。专测：固定工程无 blob，钉住红色文件，live resolver 指向蓝色文件，导出画面红通道大于蓝通道；控制器专测：入队后换媒体库 URI，`debugExportComposeSnapshot(job)` 的映射仍是入队时的原始 URI。未推送；不得宣称一致 | 用户 t558u |
| 241 | `professional_workbench_controller.dart`；`apps/studio_demo/lib/main.dart`；`queued_job_snapshots_media_bytes_at_enqueue_test.dart` | 入队只钉住媒体库 URI；同一路径文件字节被原地替换后，这一次导出会读到后来的字节 | 设计 3.9 第 2 条：导出期间替换源文件或素材版本，不得改变这一次导出解出的画面和声音。行 239–240 钉住入队时媒体库 URI（路径）。同一路径上的原地字节替换仍未固定 | **修改前**：入队只钉住媒体库 URI；同一路径文件字节被原地替换后，这一次导出画面与节目声音会读到后来的字节。**修改后**：控制器增加可选同步 `ExportMediaSnapshotCopier? exportMediaSnapshotCopier`（`Map<String, String> Function(Map<String, String> uriByAssetId)`）。入队在 `queue.enqueue` 前调用它，把返回的 asset→snapshot URI 写入该任务的 `pinnedParameters['exportMediaBinUriByAssetId']`。Linux demo 在既有 `onWorkbenchSessionBound` 接线：把本地文件（`file://` 或绝对路径）复制到 `$dataRoot/export-media-snapshots/job-*/`（每次入队独立目录，保留扩展名），返回 `file://` URI。文件缺失、非本地 scheme、或 copier 抛错时，该素材回退钉住入队时原始 URI，不整次导出失败。控制器保持 web-safe，`studio_editor_ui` 无新增 `dart:io`。Web 未接线 copier，仍只钉路径。画面 admit 在 `status: ready` 且有 `originalBlobHash` 时跳过 URI 映射；节目声音求值优先读 blob。Blob 库按 sha256 内容寻址：若 blob 文件未被库外覆盖，ready-blob 情况已固定；本切片覆盖无 blob、靠 URI 解析的情况。监视器仍用 live 媒体库，不改。限制：快照目录未清理；demo copier 无专测（控制器专测用测试 copier）；同步复制大文件可能拖住入队。不改代理 128、不发明导出克隆按钮名、不放宽字幕/fontRefs。专测：注入测试 copier，入队后原地改写原文件字节，钉住 URI 为 snapshot 路径且 snapshot 字节等于入队时字节；`debugExportComposeSnapshot(job).mediaBinUriByAssetId` 用 snapshot；两次入队不共享同一 snapshot 文件；copier 抛错或缺文件保留原始 URI；无 copier 时行为与行 240 一致。未推送；不得宣称一致 | 用户 t558u |
| 242 | `apps/studio_demo/lib/main.dart`；`program_compositor_product_wiring_test.dart` | Linux demo 的 `NativeProductShellProgramAudioEvaluator` 未传 `resolveBlobFile` | 设计 3.9 第 2 条与行 239–241：画面 admit 在 `status: ready` 且有 `originalBlobHash` 时走 blob；节目声音求值器在 `resolveBlobFile != null` 时也优先 blob。demo 未接线时求值器落到 `externalLocator`，入队快照 URI 与已导入 blob 可能指向不同字节 | **修改前**：demo 只传 `media`；有 blob 的素材画面读 CAS，节目声音仍可能读 locator/快照文件。**修改后**：demo 传入 `resolveBlobFile: workspace.resolveBlob`，与画面 admit 同一 CAS 偏好。Blob 库按 sha256 内容寻址；库外覆盖 blob 文件仍不在本切片范围。无 blob 素材仍走钉住的媒体库/快照 URI（行 241）。Web 无 native 求值器接线，不改。不改代理 128、不发明导出克隆按钮名、不放宽字幕/fontRefs。专测：产品接线扫描断言 `resolveBlobFile: workspace.resolveBlob`；并锁定行 241 的 `exportMediaSnapshotCopier` / `snapshotExportMediaFiles` 接线。未推送；不得宣称一致 | 用户 t558u |

| 243 | `product_shell_program_audio.dart`；`program_compositor_monitor.dart`；`professional_workbench_controller.dart`；`s3_product_shell_clip_static_gain_patch_test.dart`；`s3_program_audio_applies_clip_static_gain_test.dart` | 产品会话 `WorkbenchClip.gainDb` / 导出克隆 `clipGainsByClipId.staticDb` 未进入节目声音 prepare 的 `officialClipGain` | 设计 3.9：导出快照与导出克隆固定 `officialClipGain` 静态增益；监视器与导出须共用同一音频求值施加该增益。产品 NLE 适配器写入的工程片段 `effectIds` 为空，不把 `gainDb` 写成 gain 效果；`prepareProgramAudio` 只读工程上的 `officialClipGain`，因此监视器与 S1/纯音频导出都忽略用户 `setClipGain`；快照虽带 `clipGainsByClipId` 也不被混音使用 | **修改前**：会话片段增益只记在会话/`clipGainsByClipId`；节目声音 prepare 副本上的 `officialClipGain` 恒为 0 dB。**修改后**：新增 `patchProductShellClipStaticGains` / `staticDbByClipIdFromExportCloneTimeline`（求值用工程副本，不写回已存编辑工程，不写路径进 `externalLocator`）。无包络或空关键帧时写入产品静态增益；已有音量关键帧包络则原样保留，不发明合并规则，不把会话关键帧通道 `gain` 映射进包络。监视器 prepare 前施加当前会话 `clips[].gainDb`，监视器快照 `clipGainsByClipId` 同步带上会话静态增益。S1 与纯音频导出 prepare 前优先读该任务钉住的导出克隆 `clipGainsByClipId`；无钉住克隆时回退当前会话增益（与媒体库 URI 钉住回退同形）。不改代理 128、不发明导出克隆按钮名、不处理 `muted`、不改 rate=1 单轨 native capture、不放宽字幕/fontRefs。专测先红后绿：单元测 patch→`officialClipGainForAudioSegment`；产品路径监视器 live -6 dB；入队钉住 -6 后改 live 为 +6，导出 prepare 仍为 -6。未推送；不得宣称一致 | 用户 t558u |

| 244 | `program_audio_contributions.dart`；`product_shell_program_audio.dart`；`program_compositor_monitor.dart`；`professional_workbench_controller.dart`；`s3_product_shell_program_audio_mute_solo_test.dart`；`s3_program_audio_applies_clip_mute_and_track_solo_test.dart` | 产品会话片段 `WorkbenchClip.muted` 与轨道 `trackAudible`（mute/solo）未进入共用节目声音贡献收集 | 设计 3.9 / 时间线节目声音语义：监视器用当前会话，导出用该任务钉住的克隆。行 243 明确本切片不处理 `muted`。适配器把轨道 `muted`/`solo` 写入工程轨道并随导出克隆内嵌工程固定；片段 `muted` 只在会话 json，适配器片段恒 `enabled: true`，导出克隆 `clips` 原先不带 `muted`。`collectProgramAudioContributions` 只跳过轨道 `muted==true` 与片段 `enabled==false`，不读会话片段静音，不实现 solo。工程片段 schema 无 `muted`（additionalProperties false）；不得把静音写成 `enabled:false`（会连画面一起跳过） | **修改前**：片段标「静音」与非 audible 轨道仍可进入节目声音贡献；导出也不固定会话片段静音。**修改后**：`collectProgramAudioContributions` 在任一首轨 `solo==true` 时跳过未 solo 的轨（仍先跳过 muted）；并跳过求值副本上 `item['muted']==true` 的片段。新增 `patchProductShellClipProgramAudioMutes` / `mutedClipIdsFromExportCloneTimeline`：只在节目声音求值用的工程副本上标记片段 `muted`，不改 `enabled`，不写回已存编辑工程，不把 `muted` 加入工程 Clip schema，不写路径进 `externalLocator`。监视器 prepare 前按当前会话 `clips[].muted` 打标；轨道 mute/solo 已由 `nleDocument` 反映当前会话。导出克隆载荷 `clips[].muted` 在入队时钉住；S1/纯音频 prepare 前按该任务钉住克隆的 `clips[].muted` 打标；轨道 mute/solo 读该任务钉住的内嵌工程（已含入队时会话轨状态）。画面合成路径不改。贡献被滤光后仍走既有 `PERSISTENT_AUDIO_REQUIRED` / `EMBEDDED_AUDIO_REQUIRED`（产品视频导出静音成片；监视器可显示画面并提示求值失败）。不放宽 video 轨 mute/solo 的 `FEATURE_NOT_IMPLEMENTED` 准入；不改代理 128、码率、字幕冻结、rate=1 native capture；不映射会话关键帧 `gain`。专测先红后绿：单元测 mute/solo 贡献过滤与 patch 不改 enabled；产品路径监视器 live 静音/solo；入队钉住后改 live，导出 prepare 仍按钉住。未推送；不得宣称一致 | 用户 t558u |

| 245 | `professional_nle_adapter.dart` `_publish`；`s3_nle_publish_keeps_session_clip_mute_and_gain_test.dart` | 专业 NLE 适配器把 NLE 文档重新发布回会话时，按 NLE 重建 `WorkbenchClip` / `WorkbenchTrack`，只保留 previous 的 `assetId`/`selected` | 行 243/244：会话片段 `muted`/`gainDb`、轨道 `visible`/`gainDb` 只存在于会话。`_publish` 由 `applyNle`（专业工具栏 −1帧/+1帧、音画分离、重连、J/L-cut、复合）与 `bindNleDocument` 调用；重建时不带 `muted`/`gainDb`，轨道也不带 `visible`/`gainDb`，全部回到默认 false/0/true/0。之后监视器 prepare 与导出入队钉住的克隆读到的会话静音/静态增益已被清掉 | **修改前**：静音片段或设了静态增益后，做一次专业 NLE 编辑，该片段静音与增益丢失；轨道 Eye/visible 与轨道 `gainDb` 也丢失。**修改后**：重建片段与 previous 会话片段同 id 时，保留 previous 的 `muted` 与 `gainDb`；新 clip id（无 previous）保持默认，不从分割父片段继承。重建轨道与 previous 会话轨道同 id 时，保留 previous 的 `visible` 与 `gainDb`；轨道 `muted`/`solo`/`locked` 仍来自 NLE 轨道（`nleDocument` 由当前会话写入）。不把这些会话字段写进工程 Clip JSON，不给工程 Clip schema 加 `muted`，不把片段静音映射成 `enabled`，不把轨道 `gainDb` 接入混音，画面路径不改。专测先红后绿：波纹模式 +1帧（`applyNle`）与重新 `bindNleDocument` 后断言会话片段静音/+3 dB、轨道 visible=false/gainDb=-4 仍在；另断言 `nleDocument` 片段不含 `muted`/`gainDb` 且 `enabled: true`。未推送；不得宣称一致 | 用户 t558u |


| 246 | `professional_nle_adapter.dart` `nleDocument`；`s4_monitor_caption_sequence_fps_test.dart` | `nleDocument` 重建序列轨道时，`kind` 只按是否音频轨写成 `audio` 或 `video`，已存工程里的字幕轨 `caption` 被改成 `video` | 工程语义：字幕条目的 `trackId` 必须指向 `kind == 'caption'` 的轨道，否则 `ProjectDocument.fromJson` 报 `CAPTION_TRACK_MISMATCH`。设计 4.9：合成器把字幕画进节目帧，监视器显示该帧，导出编码同一批节目帧。监视器快照与导出克隆都读 `nleDocument` getter | **修改前**：带字幕轨的工程在 getter 返回前失败，监视器状态为「节目合成拒绝：CAPTION_TRACK_MISMATCH」，原生画面源不被调用。**修改后**：重建轨道时，若已存轨道 `kind` 为 `caption`，保留 `caption`；其余仍按音频/视频规则。不放宽字幕冻结，不放宽 `fontRefs` 可写拒绝。专测：绑定带字幕轨与字幕条目的工程后，`nleDocument` 中该轨 `kind` 仍为 `caption`。未推送；不得宣称一致 | 用户 t558u |

| 247 | `program_compositor_contract.dart`；`caption_s1_compose.dart`；`program_compositor_monitor.dart`；`s4_monitor_caption_sequence_fps_test.dart` | 监视器快照不设 `fixedProjectJson`（保持 live 采样）；`sequenceFpsFromSnapshot` 只从 `fixedProjectJson` 读序列帧率。导出快照钉住 `fixedProjectJson` | 设计 4.9：字幕画进节目帧需要序列帧率做交付帧命中。`S1ProgramCompositor._fpsFor` 在合成器未设 `sequenceFps` 且快照读不到帧率时抛 `S4_CAPTION_SEQUENCE_FPS_REQUIRED`。不能为了给监视器补帧率而设置 `fixedProjectJson`，否则 native 画面源会改采冻结导出工程 | **修改前**：字幕轨保留后，监视器状态为「节目合成拒绝：S4_CAPTION_SEQUENCE_FPS_REQUIRED」。**修改后**：快照增加可选 `captionSequenceFps`，只用于字幕命中。`sequenceFpsFromSnapshot` 先读该字段，再读 `fixedProjectJson`。监视器从 live 工程根序列 `frameRate` 写入该字段，仍不设 `fixedProjectJson`。导出仍可读钉住的 `fixedProjectJson`。不改代理 128、导出预设、字幕冻结。专测：监视器快照 `fixedProjectJson` 为 null，`captionSequenceFps` 为 30/1，状态不含该错误，节目帧显示。未推送；不得宣称一致 | 用户 t558u |
| 248 | `design.md` | 3.11（新增） | 片尾播放头、作业结果 `durationUs`、导出克隆单独编辑入口、代理长边 128、字幕 SDK 与 `fontRefs`、Web 媒体快照、播放中节目声音、混音台/闪避/轨道增益、文件 LUT、分段变速、六端、音频码率，有的没写清，有的被记成冻结拒绝 | 按用户 t560u「那你就写清审核，没有需要冻结的功能」，新增 3.11，把这些缺口写成可审规则。不再把字幕拒绝、`fontRefs` 拒绝、文件 LUT 拒绝、分段变速拒绝当成冻结项。本补充待其他 bot 审。同意前不按本条改产品代码。不推送，不合入。不得宣称预览与导出已经一致 | 用户 t560u |
| 249 | `design.md` | 3.11 第 3、7、8 条 | 第 3 条只写标明这是导出克隆，没写页内标明、不新开功能弹窗。第 7 条写了片段静态增益、片段静音和轨道 solo，没写轨道静音。第 8 条把轨道 `gainDb` 是否属于节目声音留给审核 | 按美术设计对 `41098bd7` 的审查：第 3 条补页内标明，不新开功能弹窗，仍不规定按钮名称。第 7 条补播放中改轨道静音，同样从当前播放头重新准备并继续播放。采纳轨道 `gainDb` 属于节目声音：监视器用当前会话轨道增益，导出用该任务钉住的导出克隆上的轨道增益；导出克隆现在没有钉住轨道增益，补上任务开始时固定。混音台推子改过的试听值仍不进入节目声音。播放中改轨道 `gainDb` 按第 7 条重新准备。本补充仍待其他 bot 再审。同意前不按本条改产品代码。不推送，不合入。不得宣称预览与导出已经一致 | 美术设计对 3.11 `41098bd7` 的审查 |
| 250 | `design.md` | 3.11 第 2、7、8 条 | 第 2 条没写缓存命中和纯音频导出的作业结果也写尺子垫。第 7 条已补轨道静音，但没写重新准备路径，也没写视频轨会话静音或 solo。第 8 条已写导出克隆固定轨道增益，但跨端、音频审的是 `41098bd7`，要求写清钉在哪一份快照 | 按跨端、音频对 `41098bd7` 的审查：缓存命中、S1 视频导出结果、纯音频节目声音导出的作业结果 `durationUs` 都改为该任务钉住的序列节目时长。轨道增益钉在该任务开始时固定的导出克隆上，不读 NLE 轨道，也不读后来的会话。播放中重新准备仍走 prepare/poll/dispatch。不完全采纳「solo 和静音只指音频轨」：产品时间线 M、S 在各轨上都有，节目声音会受任意轨道的会话静音和 solo 影响。NLE 视频轨静音或 solo 的拒绝不写成产品会话规则，也不当成冻结项。代理 128 不因「继续不动」而冻结。本补充仍待其他 bot 再审。同意前不按本条改产品代码。不推送，不合入。不得宣称预览与导出已经一致 | 跨端、音频对 3.11 `41098bd7` 的审查 |
| 251 | `design.md` | 3.9 第 7 条、第 9 条；5 第 9 条；3.11 第 3 条 | 要求用户能打开导出克隆来单独编辑，并标明这是导出克隆、不占用编辑工程监视器。3.11 第 3 条把缺少这个打开入口写成缺口 | 按用户 t561u「导出克隆不用给用户单独编辑，只是代码逻辑层的编辑」：不再要求用户打开或单独编辑导出克隆。单独编辑只在代码逻辑层，只改这份克隆，不写回编辑工程。任务内固定和数据独立性不变。代码逻辑层的差异仍由单独编辑清单在导出结果或任务条上让用户看到。本改写待其他 bot 再审。不推送，不合入。不得宣称预览与导出已经一致 | 用户 t561u |
| 252 | `design.md` | 3.11 第 4 条 | 把产品代理分辨率写成 3.11 里还要再审的一条 | 按用户 t562u「产品代理这个前面不是讨论过的吗，分辨率那个」：产品代理分辨率已经在 3.10 写清，不再重新送审。3.11 第 4 条改为引用 3.10 的 720P、540P、Half、Quarter，以及长边 128 不再是产品目标。剩下的是实现：native `rgba128-pts-v1` 仍按长边 128。不推送，不合入。不得宣称预览与导出已经一致 | 用户 t562u |
| 253 | `design.md` | 3.11 第 1、3、4、5、6、7、9、10 条 | 字幕导出审 `41098bd7`，音频、跨端审 `2035f309`。片尾字幕采样、克隆上的字幕编辑、字幕排字尺寸、SDK 字幕绘制约束、字体哈希、Web 字体字节、LUT 与字幕先后、piecewise 宿主上的源锚定字幕，没有写进 3.11。跨端说第 2 条还没改，实际已在 `cb978fe1` 写明三处作业结果 | 采纳字幕导出的补充：片尾最后一个交付帧按 `frameTime(frameCount - 1)` 采样字幕；克隆上的字幕编辑只在代码逻辑层且只改克隆；字幕按工程画布全尺寸排字；SDK 字幕沿用 3.5，不另叠层；字体字节须与内容哈希一致；Web 固定字体字节；LUT 在字幕之前。piecewise 宿主上的源锚定字幕不用 linear rate 投影，改用同一条映射的逆映射，不能用时诚实失败。不采纳把第 7 条收窄成只处理音频轨；采纳重新准备不放开视频轨和字幕轨的准入拒绝。用户 t561u 之后仍不给用户单独编辑导出克隆。第 2 条不重复改。不推送，不合入。不得宣称预览与导出已经一致 | 字幕导出对 `41098bd7`；音频、跨端对 `2035f309` |
| 254 | `design.md` | 3.11 第 3、7、10 条；9.5 的 H、E | 跨端建议标明 9.5 的 H、E 是当时的审核记录。字幕导出要求：克隆上单独编辑碰到字幕时仍按 3.9 第 5 条；第 7 条把字幕轨的会话静音和 solo 按视频轨同一规则写上；第 10 条补逆映射落到时间线的实现注意 | 采纳。9.5 的 H、E 标明是当时的审核记录，现行规则以 t561u 之后的 3.9 第 7 条和 3.11 第 3 条为准。第 3 条补：代码逻辑层在克隆上单独编辑碰到字幕时，锚定在被删片段上的字幕留在原时刻，不前移，不直接走会拒绝删除的字幕区间编辑路径，差异写入单独编辑清单。第 7 条补字幕轨的会话静音和 solo，并写明 `track.visible` 不算进节目声音。第 10 条补：`invert` 得到片段本地时间，加上宿主 `timelineRange.start`；起点和终点分别逆映射；源窗口不覆盖时仍抛 `ANCHOR_OUT_OF_RANGE`。跨端、字幕导出、音频已同意 `6761c6cc` 作为规划记录，不是同意进入编码。美术设计同意的是 `9447a029`。本补充仍待再审。同意前不按本条改产品代码。不推送，不合入。不得宣称预览与导出已经一致 | 跨端、字幕导出、音频对 3.11 `6761c6cc`；美术设计对 `9447a029` |
| 255 | `design.md` | 3.11 第 4 条 | native `rgba128-pts-v1` 仍按长边 128，没评估它是否还需要 | 按用户 t568u「评估是否需要，不要就删，要就改成合适的」：评估为产品不需要，删除，不改成更高分辨率的代理。写明依据、删除范围、保留 `proxyRefs` 旧工程可读、相关测试随删除改断言。待其他 bot 审，同意前不删代码。不推送，不合入。不得宣称预览与导出已经一致 | 用户 t568u |
| 256 | `design.md` | 3.11 第 4 条 | 删除 `rgba128-pts-v1` 的范围没写 Foundation 预览状态行的 `source skipped` | 按音频对 `b917cc67` 的审查：采纳。这一行用相邻帧的 `proxyIndex` 计算，删除后会一直是 0，随删除去掉，不再当成跳帧统计，也不另造计数。它不是节目声音，也不能当作 I-023 的 underrun 证据。音频同意删除评估，作为规划记录，不是同意现在删代码。本段仍待其他 bot 审。同意前不删代码。不推送，不合入。不得宣称预览与导出已经一致 | 音频对 `b917cc67` 第 4 条的审查 |
| 257 | `design.md` | 3.11 第 4 条 | 删除范围没写「Cancel proxy build」和「Clear memory cache only」 | 按美术设计对 `b917cc67` 的审查：「Cancel proxy build」随删除去掉。不完全采纳整颗删除「Clear memory cache only」：`clearPreviewProxies` 同时清 `sourcePreviewCache`，那是原始媒体源帧缓存，保留这部分，按钮文字不再提代理。`source skipped` 已在行 256 写明随删除去掉。美术设计同意删除评估，作为规划记录。本段仍待其他 bot 审。同意前不删代码。不推送，不合入。不得宣称预览与导出已经一致 | 美术设计对 `b917cc67` 第 4 条的审查 |
| 258 | `design.md` | 3.11 第 4 条 | 删除范围没写归档恢复和采纳保留资源里重新生成代理的校验，也没写播放时加载存储代理失败的情况 | 采纳跨端：`adoptPreservedResources`、`restoreArchive` 不再重新生成代理，也不再调用 `_qualifyPreview`；已存代理字节和时间戳映射仍按 `validateProxyResourceBytes` 核对，核对不过仍拒绝。采纳字幕导出：删掉播放时只为 `proxyIndex` 加载存储代理的一段后，带 `proxyRefs` 的旧工程播放仍从原始媒体取画面，不因保留的代理读不出来而失败；打开、保存和归档恢复时的 `proxyRefs` 元数据校验保留。跨端在补上之前不同意删代码。本段仍待其他 bot 审。同意前不删代码。不推送，不合入。不得宣称预览与导出已经一致 | 跨端、字幕导出对第 4 条删除评估的审查 |
| 259 | `design.md` | 3.11 第 4 条 | `source skipped` 写成「这一行随删除去掉」，可能被读成删掉整个 `timeline-video-status` | 按美术设计对 `f01e382c` 的审查：改为只去掉 `source skipped` 这一段，同一行的 delivered、committed、stale dropped、late commits、sample、epoch、clip 保留。产品工作台的 `global-proxy-mode`、`prefer-proxy-preview-toggle`、`high-res-proxy-generate` 不在删除范围，保留。四家对 `f01e382c` 的删除范围均同意，作为规划记录，不是同意现在删代码。本处澄清仍待其他 bot 审。同意前不删代码。不推送，不合入。不得宣称预览与导出已经一致 | 美术设计对 `f01e382c` 第 4 条的审查 |
| 260 | `professional_workbench_controller.dart`；`web_export_media_snapshot_required_test.dart`；`apps/studio_web/lib/export_media_snapshot_web.dart`；`apps/studio_web/lib/main.dart` | Web 入队只钉媒体库路径；字体字节未固定；复制失败可回退 live URI | 设计 3.11 第 6 条 / 1.2 第 8 条：Web 入队复制媒体与字体字节到该任务快照；失败诚实失败；studio_editor_ui 无 dart:io。**修改后**：控制器增加 `requireExportMediaSnapshot` / `requireExportFontSnapshot`、`ExportFontSnapshotCopier`、`exportCaptionFontRefs`、`exportFontSnapshotUriPinKey`。require 为真时缺 copier / 抛错 / 缺 URI 抛 `EXPORT_MEDIA_SNAPSHOT_REQUIRED`/`FAILED` 或 `EXPORT_FONT_SNAPSHOT_FAILED`，不回退 live。Web 壳入队前 require=true，用进程内已注册字节生成 job-owned `blob:` URI。未注册字节则入队诚实失败。Linux demo 仍可选 soft-fallback。未推送；不得宣称一致 | 用户 |
| 261 | `s2_file_lut.dart`；`s1_program_compositor.dart`；`s2_program_effects.dart`；`program_compositor_monitor.dart` | 文件 LUT 抛 S2_LUT_FILE_NOT_IMPLEMENTED；native 无 LUT 节点 | 设计 3.11 第 9 条 / 3.5 第 4 条：时间线 LUT 进同一合成器、字幕之前；不用 ffmpeg lut3d。**修改后**：admit 准入；compose 用 Dart 解析 `.cube` 改节目帧像素；缺字节 `S2_LUT_CUBE_UNAVAILABLE`；监视器经 programEffects。未推送；不得宣称一致 | 用户 |
| 262 | `retime.dart`；`caption.dart`；`timeline_graph.dart`；`audio_mix_recipe.dart`；`audio_pipeline.dart`；`s1_native_cpu_frame_source.dart`；`product_shell_program_audio_evaluator.dart` | piecewise 抛 RETIME_RENDER_NOT_IMPLEMENTED；源锚定只用 linear rate | 设计 3.11 第 10 条：画面与声音共用 RetimeMap.sourceAt；源锚定用 invert。**修改后**：fromClipTimeMap 准入 linear/piecewise；曲线仍拒；字幕起终点分别逆映射；缺覆盖仍 ANCHOR_OUT_OF_RANGE。未推送；不得宣称一致 | 用户 |
| 263 | `web_media_probe.dart`；`apps/studio_web/lib/main.dart`；`professional_workbench_controller.dart` | Web require 快照但导入未注册字节 | 设计 3.11 第 6 条：导入路径 registerMediaBytes；字体引用入队收集。**修改后**：webMediaProbe fetch+注册；壳 mediaProbe；入队自动收集 fontRefs。未推送；不得宣称一致 | 用户 |
| 264 | `studio_sdk.dart`；`s1_export_video_image_asset_e2e_test.dart`；本表；计划 Task 7 Step 1 | 完整 `exportVideo` 图片路径未端到端证明 | 设计 §158 / 计划：`admitImageAssetExportSource` 与 `encodeS1` 图片辅助测已绿，但单轨 image Asset 走 `exportVideo` 仍对 PNG `probeAsync`，抛 `STREAM_TIMESTAMP_METADATA_UNAVAILABLE`，达不到 encodeS1 | **修改前**：单轨 still 在构图前 probe 建 encoder segment 失败。**修改后**：预扫描 `prescanHasStillImage`；image Asset 一律不建 encoder segment、不走 native renderAsync；`simpleS1UncompressedEncode` 含 still → encodeS1（预览同源一次编码，`videoReencodedAfterCompose=false`）。e2e：CAS `putVerifiedBlob` PNG + 改写 Asset `kind=image`/`streamId=null` → `exportVideo` 写出 mp4。未修 native `sm_probe` 静帧 PTS（仍拒）；未改 `importVideo(PNG)`；未改吞错/字幕断言。未推送；不得宣称一致 | 用户 t556u / t581u |
| 265 | 计划 Task 7/11；`inventory.md`；本表 | 缺口记录过时 | 计划仍写 captureFrames+needsRemap「可能二次编码」、多轨「合成规则未实现」、inventory 写 rate≠1→RETIME | **核实（测试，非只信注释）：** `capture_frames_remap_from_encode_s1_test` 绿（size remap+captureFrames，`videoReencodedAfterCompose=false`）；`s5_export_multi_track_test` / stack 测绿（导出+预览叠轨）；`admitS5ProgramScope` 仍拒多轨供 TimelineVideoGraph/adopt；piecewise 解析+sourceAt 已有；未知 kind/倒放/定格仍 `RETIME_RENDER_NOT_IMPLEMENTED`；schema TimeMap 仍仅 linear/piecewise。只更新文档；无生产改动。未推送；不得宣称一致 | 用户 t556u / t581u |
| 266 | `task13_export_video_delivery_frame_compare_test.dart`；计划 Task 13；本表 | Task 13 缺 exportVideo 交付帧 A/B 与 captureFrames native 缺口记录 | 仅有 encodeS1 助手对照；计划仍写「不是产品预览↔成片」但未写 exportVideo 路径 | **核实：** A composePixels↔exportVideo（needsRemap→encodeS1）preEncoder 字节等；B MP4 抽帧相对预览 maxChannelDelta=1；产品监视器 `ProgramCompositorMonitor`→composePixels；**缺口** captureFrames 单独→`actual-yuv420-before-encoder`。Step2 clone 24 / Step3 内嵌 1 绿。未宣称一致；未推送 | 用户 t556u / t581u |
| 267 | `studio_sdk.dart`；`task13_export_video_delivery_frame_compare_test.dart`；opacity 测 | captureFrames 单独→actual-yuv420 | 设计 §2：抓帧须同一合成器节目帧 | **修改后**：所有 exportVideo 走 encodeS1；captureFrames=`program-rgba-before-first-encode`；与 composePixels 字节等；无二次编码。opacity 断言改阶段名、保留像素。未改字幕断言。未推送；不得宣称一致 | 用户 t556u |
| 268 | `studio_sdk.dart`；opacity 竞态测；`preview_live_edit_refuses_inflight_test.dart` | 3.4 / 3.6 进行中预览拒绝 | liveAtStart 在 admit 之后捕获；改工程仍返回帧 | **产品缺口：** 首次 await 前捕获 liveAtStart；gap 路径亦检查；确定性专测；恢复 opacity 竞态断言。父提交上原断言同样失败。未推送；不得宣称一致 | 用户 t556u |
| 269 | `design.md` 3.11 第 4、9 条；计划 Task 7/8 | 过时：rgba128 仍有/不删；文件 LUT 仍拒；未接 720P/44.1 | 代码与测试核实 | 第 4 条改为已删 `rgba128-pts-v1`（t576u/`6bc5e8ee`）；第 9 条改为文件 LUT 已进合成器；计划 Task 8 同步。未推送；不得宣称一致 | 用户 t556u |
| 270 | schema Effect；`s2_file_lut`；`local_admission`；`studio_sdk` preview LUT；专测 | 3.11 第 9 条 | 单轨 still 预览无 file LUT；schema 无 fileLut | 补 schema 与序列归属准入；preview 与 encodeS1 同 Dart LUT。edit/cache 不改（liveAtStart 已覆盖）。未推送；不得宣称一致 | 用户 t556u |
| 271 | `studio_sdk.dart`；LUT 专测 | 3.11 第 9 条双次 LUT 回归 | `_previewTimelineDocument` 与 S1 各套一次 | 采样路径去 LUT；静帧出口/S1 只套一次；反相 cube 专测；无产品编辑入口写入 fileLut（改库仅测）。未推送；不得宣称一致 | 用户 t556u |
| 272 | `workbench_session`/`default_workbench_live_preview`/`program_compositor_monitor`/`edit_algebra`；计划 | 文件 LUT 产品写入入口；appliedPrefabs 是否造成预览/导出分叉 | **核实：** `applyPrefab(lutCube)` 与 `setLutPreset` 都不写 NLE `fileLut`；中心监视器与导出只读 `nleDocument.effects`；侧栏示意按 3.11 第 9 条不算节目画面；两边节目帧都不画 appliedPrefabs → 非分叉。无 EditOperation 写 fileLut；专测改 SQLite 不算产品入口；不发明界面。无生产代码改动。未推送；不得宣称一致 | 用户 t556u |
| 273 | `task13_effect_matrix_compose_vs_export_test`；`local_admission`；计划 | Task13 效果矩阵画面对照 | composePixels↔export captureFrames：17 项构造均可 EQUAL（含 piecewise 修复后）。发现 local_admission 拒 piecewise → 两边同拒；改为准入 piecewise（RetimeMap 校验）。input.mp4 无音轨，节目声项用自造 A/V。未改字幕/Web/schema。未推送；不得宣称一致 | 用户 t556u |
| 274 | `studio_sdk.dart`（`programAudioPcmPath`）；`task13_program_audio_pcm_matrix_test.dart`；4.8 缺口；计划 | Task13 节目声音 PCM 矩阵 + 非 Web 剩余缺口核对 | 设计 4.8 / 3.10：监视器 prepareProgramAudio ↔ 导出编码前节目 PCM。**修改：** exportVideo 在删临时音频目录前复制 48 kHz mix.f32 到 `${destination}.program48k.f32`，receipt 写 `programAudioPcmPath`（对照用，非宣称一致）。矩阵：static/keyframes/overlap/limiter off·on/embedded/linear·piecewise/multi-audio/44.1 节目声 EQUAL；fade CANNOT_CONSTRUCT（无 schema/edit 字段，需补设计写入规则）；bus effect BOTH_REFUSE `AUDIO_EFFECT_NOT_IMPLEMENTED`；非默认 canvas EXPORT_REFUSES `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`（按设计不发明支持）。未改字幕断言/Web/schema user_version/公开计数。未推送；不得宣称一致 | 用户 t556u |
| 275 | `studio_sdk.dart`；`task13_program_audio_pcm_matrix_test.dart`；计划 | 534f632a 产品 exportVideo 旁路写 `${destination}.program48k.f32` + receipt `programAudioPcmPath` | 测试副作用不得留在产品 | **去掉产品副作用**（新提交，不 amend）：不再复制旁路 PCM、不再写 receipt 字段。矩阵改为在测试进程观察导出新建的 `studio-offline-audio-*/mix.f32`（按 audioSamples*8 校验），不改产品输出。淡化：`planBookendAfade` 只写 `professionalData.bookendAfade`（「未运行 FFmpeg」）；prepareProgramAudio/exportVideo/NLE 不读；同 file LUT appliedPrefabs 记 SESSION_PLAN_NOT_PROGRAM_AUDIO；无把淡化写入音量关键帧的产品入口。矩阵 15 通过。未推送；不得宣称一致 | 用户 t556u |
| 276 | `s3_product_shell_program_audio_mute_solo_test`；`task13_product_path_clone_session_test`；计划 | 产品路径/导出克隆/会话静音 solo（含字幕轨）核对 | 设计 3.9 克隆隔离；3.11#7 字幕轨会话静音/solo；产品 OfflineRenderOutlet | **核实（无产品旁路）：** (1) 产品队列在绑定 S1 native 时走 OfflineRenderOutlet（桩合成器接线测）；**真实素材像素对照见行 277**（runQueuedJob 无 captureFrames/preEncoderSamples，测试用同形 encodeS1+captureFrames）。(2) 导出开始后任务固定克隆不随 live NLE 改写；working-clone `applyExportCloneEdit` 不改编辑时间线 NLE / task-fixed compose。(3) `collectProgramAudioContributions`：字幕轨 solo 使未 solo 音频不进节目声；仅 mute 字幕轨不影响音频；muted+solo 仍挡非 solo 音频。产品导出 prepare 钉住入队时 caption solo。未改字幕绘制/Web/schema。未推送；不得宣称一致 | 用户 t556u |
| 277 | `task13_product_outlet_real_media_test`；`task13_product_path_clone_session_test`；计划 | 309ac644 桩测不能证明真实素材产品路径 | 父级复核：纯色桩 / projectId stand-in | **真实素材（encodeS1 同形，非产品队列成片）：** input.mp4 + libstudio_media + S1NativeCpuFrameSource；composePixels ↔ encodeS1+captureFrames preEncoder（测试加 captureFrames；产品 runQueuedJob 无 captureFrames，不加副作用）。EQUAL：baseline、transform2d、opacity keyframes、multi-track。**不是** enqueue/runQueuedJob 成片证据——见行 278。**克隆（42768429）：** live 侧曾用 JSON/`bindNleDocument`（非产品操作）；working-clone `applyExportCloneEdit` 可。桩接线 wiring-only。未推送；不得宣称一致 | 用户 t556u |
| 278 | `task13_product_queue_real_media_decode_test`；`task13_product_path_clone_session_test`；计划 | 42768429 encodeS1+captureFrames ≠ 产品队列成片；克隆 live JSON 非产品操作 | 父级复核：须 enqueue/runQueuedJob 解码成片；产品编辑操作或标明 JSON | **产品队列成片（真实素材）：** `enqueue`/`runQueuedJob` 写出 MP4；ffmpeg 解码交付帧 0 与监视器 `composePixels` 同画布 320×180（`ExportOutputSelection.raw`，无尺寸/帧率重映射）逐像素比较。记录 NOT_BYTE_EQUAL：baseline maxChannelDelta=70 differingPixelCount=50351；transform2d Δ=72 / 45700；opacity Δ=63 / 56748；multi-track Δ=70 / 50351。不自定阈值算通过；编码器量化损耗按设计允许记录。**成片声音：** input.mp4 无音轨，测试侧 remux sine；监视器 prepareProgramAudio ↔ 成片 AAC→f32：prepFrames=48000 decFrames=48128 frameDelta=128 bestLag=0 bestMeanAbs≈4.95e-4 maxAbs≈2.81e-3 rms≈7.58e-4；记 AAC 损耗，不写成已证明相等。**克隆隔离：** 产品操作 `setClipGain` + `rateStretchSelected`（单 clip fixture 跳过 `deleteSelected`）；无产品「加 opacity 效果」API → 效果仍 JSON 改写并标明非产品操作；working-clone 仍 `applyExportCloneEdit`；task-fixed 完整 JSON 不变。未改字幕绘制/Web/schema/公开计数。未推送；不得宣称一致 | 用户 t556u |
| 279 | `task13_product_queue_vs_export_video_decode_diag_test`；`task13_product_path_clone_session_test`；计划 | 0f9e210d 产品队列解码 maxChannelDelta=70；克隆 delete 未跑；gain/rate 是否改 nleDocument 未核 | 父级复核：须分清素材编码 vs 产品路径；须真正 deleteSelected | **差异原因（数据）：** monitor↔source BYTE_EQUAL；monitor↔preEncoder BYTE_EQUAL；exportVideo 解码↔productQueue 解码 BYTE_EQUAL（同 encodeS1）；两者相对 monitor 同为 max=70 diff=50351 meanAbs≈1.63。ffprobe：源 High ~240kbps；成片 Main level4.0 ~221kbps（S1 libx264 veryfast/main，故意不用 ExportPreset 12Mbps）。测试内对照：同 S1 参数重编码 monitor→解码 max=95；crf12/high max=52；qp0/yuv444 max=2 diff=37990（RGBA↔YUV 残差）。**结论：不是产品队列独有路径错误，是共享 encodeS1 成片相对节目帧的编解码差；未改产品编码设置。** **克隆：** insertClip 凑 ≥2 片段后 `deleteSelected` 真正删 nleDocument 片段；`rateStretchSelected` 改 nleDocument timeMap.rate 1→2；`setClipGain` **不**改 nleDocument JSON（会话层 → exportCloneTimeline.clipGainsByClipId）。task-fixed 完整 timeline 不变。未推送；不得宣称一致 | 用户 t556u |
| 280 | `audit-3-4-20261211.md`；`task13_s1_h264_bitrate_status_test`；`job_result_duration_uses_sequence_not_ruler_test` | 逐条核对 §3/§4/3.9–3.11 | 用户要求列状态并补缺测 | **核对表**见 `docs/studio/preview-export-consistency/audit-3-4-20261211.md`。**补测：** S1 H.264 不加 ExportPreset 12000 kbps `-b:v`；`videoBitrateTier` 标签不影响 preset kbps（不改编码、不发明档位数值）。audio-only `jobResults.durationUs` 用钉住序列时长。淡化仍 RULE_GAP。未推送；不得宣称一致 | 用户 t556u |
| 281 | `design.md` 4.8.1；`audit-3-4-20261211.md`；`task13_fade_and_bus_effect_status_test` | 淡化 RULE_GAP；核对表 3.9.8 写 UI 未补 | 父级：核实淡化入口；补草案；改正清单 UI | **核实：** `planBookendAfade` 只写 `professionalData.bookendAfade`（未运行 FFmpeg）；sdk/document/media 无读者；inspector 声明 wipe/dissolve 不自动 afade；无片段淡化产品入口。**草案 4.8.1**（待审）：优先复用 `officialClipGain`/`GainEnvelope`；不沿用 professionalData→filterGraph 作节目声；引用 BookendAfadePreset 秒数/曲线为待审问题。**3.9.8 改正**为 IMP+TEST（`pro-queue-export-clone-edit-list`）。总线 effectIds 无写入、非空 BOTH_REFUSE。审前不改产品。未推送；不得宣称一致 | 用户 t556u |
| 282 | `task13_h264_decode_delta_decompose_test`；`audit-3-4-20261211.md`；本表 | 成片相对节目帧 H.264 差 max=70；能否结为允许量化未拆开 | 用户 t582u / 父级：拆开格式转换、压缩、色彩解释；对照 ProRes 与 12000k | **分解（input.mp4 320×180 帧0，不改产品编码）：** 总量 max=70 meanAbs≈1.63；A RGBA→yuv420p→RGBA 无有损 max=39（bt709/tv=42；ffv1=39）；B qp0/yuv420p vs 监视器 max=42，qp0 vs 产品 max=66（与 A 不可加）；C 默认解码=强制 tv（0）；强制 pc max=4；错误 smpte170m 矩阵 max=64（默认不做）；产品 ProRes profile3 pix_fmt=yuv444p10le vs 监视器 max=51 diff=9468 meanAbs≈0.21；测试内 S1+`-b:v 12000k` max=40（≈格式底）。**判断：** 节目帧对照为 RGBA；H.264 `-pix_fmt yuv420p` 是合成后另一次像素格式转换；按 1.2 第 3 条「编码只能沿用、不能另做一次颜色转换」**不能**结为仅允许的编码器量化。3.2 写合成终点 SDR YUV420 与现状 RGBA 再转冲突 → **待其他 bot 审**。不自定通过阈值；未改产品编码；未推送；不得宣称一致 | 用户 t582u |
| 283 | `program-frame-pixel-format-fix-20261211.md`；本表；`audit-3-4-20261211.md` | 四家同意解码差不能结为允许量化；节目帧缓冲未写清 | 用户 t583u：解决缺口（本轮只做规划） | **只读缓冲链：** native 终点 SDR YUV420（`studio_media.cpp` 451–452）→ `preview_pixels` 转 RGBA（1037–1085 / 1182）→ `S1NativeCpuFrameSource` 返回 RGBA（140–149）→ LUT/字幕在 RGBA（`s1_program_compositor.dart` 133–135；`s2_file_lut.dart` 174–196）→ 监视器显示 RGBA（`program_compositor_monitor.dart` 620、670–676）→ encodeS1 写 raw RGBA 再 `-pix_fmt yuv420p`（`s1_offline_program_frame_export_io.dart` 211–216、298–301、256–257）；ProRes 不设 pix_fmt，成片 `yuv444p10le`。**判断：** 最终节目帧是 LUT/字幕后的 RGBA；native 内部 YUV420 不是最终节目帧。修法草案见新文件；建议选项 A（合成器内定可沿用终点）；待其他 bot 决定终点格式与 ProRes。未改产品编码；未推送；不得宣称一致 | 用户 t583u |




## 9. 自审与送审状态

### 9.1 是否把设计写成产品已经一致？

**没有。** 第 2 节明确主路径仍不一致；第 4 节每项列出缺口；第 6 节所有阶段尚未编码。

### 9.2 是否把啾啾自审写成其他 bot 同意？

**v6 的设计已有四份其他 bot 同意。** 字幕导出、美术设计、跨端、音频都同意 v6 的设计。按用户 t484u 进入编码。这不等于产品预览与导出已经一致。v1 的「审核通过」只是啾啾自审。v2 的四份审核中，美术设计同意，跨端、音频、字幕导出不同意按现状进入编码。v3 的四份审核中，美术设计、跨端、字幕导出同意 v3 的设计，音频不同意 v3 按现状进入编码。v4 只记录四份 v3 审核都确认了留空、不前移，没有把任何一份写成已同意 v4。v5 记录四份 v4 审核：字幕导出、美术设计同意 v4，跨端、音频不同意 v4 按现状结束或进入编码。v6 记录四份 v5 审核：字幕导出、美术设计同意 v5 的设计，跨端不同意 v5 按现状结束审核，音频不同意 v5 按现在的文字进入编码；没有把任何一份写成已同意 v6。

### 9.3 仍不一致 / 仍为缺口的项（设计承认）

1. 产品壳节目监视器与默认导出都没有取节目合成器的输出。阶段 1 只对齐裁切 source 映射；未提交阶段 2 是已否定的分叉。
2. 节目合成器本身尚未实现。起点 native CPU 合成节点只覆盖单视频轨、rate=1、不透明黑底、opacity/transform/raster/dissolve/luma wipe。
3. 字幕在合成器内的绘制待实现；工程条目未进产品壳草稿；`CaptionMotionSampler` 未合入共享分支。
4. 变速、多轨叠加在合成器里待实现。
5. 节目声音的同一音频求值待实现；limiter 按已审规则默认关闭。
6. 预览 128 上限和 YUV→RGBA 缩小是否引入差异未对照。
7. 六端：只有 Linux 有 native 合成节点；其余五端未核对到同一合成代码的构建。
8. native 与 FFmpeg 对同一 dissolve/LUT 是否像素级一致仍**无法判断**。
9. Foundation B↔Y 限定对齐不能代替产品壳主路径完成。
10. 导出克隆时间线（作为独立数据副本、可单独编辑）、快照固定（含媒体版本、字幕条目与动效、字体与字体替代策略、限幅选择、`officialClipGain` 的静态增益与音量关键帧包络）、导出克隆上的单独编辑（包括付费资源删除）、单独编辑清单记录与在导出结果或任务条上展示、删除后留空的呈现、锚定字幕留在原时刻、预览与后台导出的执行与解码状态隔离，都待实现（3.9）。
11. 声音起点在 v3 选定为 Dart 混音 `prepareAudioAsync` / `AudioBusGraph` / `mix48k`，但这个起点不完整：片段增益和淡化没有进入混音，`officialClipGain` 的静态增益和音量关键帧包络没有进入混音，重叠片段被 `AUDIO_SEGMENT_RANGE` 拒绝，单次上限 120 秒，片段数上限 128（`AUDIO_SEGMENT_LIMIT`），没有 limiter，不在产品壳主路径上（2.7、2.9、3.2）。
12. 字幕在合成器内的排字、字形绘制和缺字体替代尚未实现；字幕绘制候选底层保持候选（3.5 第 11 条）。

### 9.4 与字幕 v6 的关系

- 沿用：成片 = 工程字幕条目（静态+动效）；同一 `CaptionMotionSampler`；禁止占位字；烧录开关不能否掉预览字幕；侧车不替代；诚实失败≠完成。
- 收紧：v6 写预览动画是节目监视器上的界面叠加；本方案按审核意见要求字幕由同一个合成器画进节目帧，监视器显示这张节目帧。字幕导出在 v2 再审意见 3 中**已确认**这一收紧：继续有效的是 v6 的条目、同一 `CaptionMotionSampler`、静态字幕、占位字、侧车和开关裁定，被取代的只有绘制位置那几句。
- 字幕 v6 正文尚未改写，仍写着界面叠加和烧录用 ASS；改写之前以本方案的合成器内绘制为准。本稿没有改字幕 v6 正文。

### 9.5 待其他 bot 再审的点（v6）

v6 改写或补写的点（来自四份 v5 审核；v6 已按用户 t484u 送审）：

F. **两处旧说法改字（四份 v5 审核都要求）**：1.1 用户 t476u 一段的最后一个要点、3.9 第 5 条第一小点，原来仍写「导出克隆在被这次导出使用时的内容」/「克隆在被这次导出使用时的内容」，v6 改成与 3.9 第 6 条相同的「这一次导出任务开始使用导出克隆时固定下来的那一版内容」。只改字，不改任务内固定规则，不否定克隆可以单独编辑。
G. **锚定字幕保留的 `timelineRange` 时间基准（字幕导出 v5 审核第 8 条）**：3.9 第 5 条原来写「保留导出开始时的 `timelineRange`」，v6 改为保留这次删除之前、导出克隆上这条字幕当时的 `timelineRange`；如果这次删除发生在某次导出任务开始使用克隆之后，这一次成片仍用任务开始时固定的那一版。不改「留在原来的时间线时刻」，不改不要直接走 `applyCaptionIntervalEdit`。
H. **当时的审核记录，现行规则以用户 t561u 之后的 3.9 第 7 条和 3.11 第 3 条为准（跨端对 `9447a029`、`6761c6cc` 的建议）。有进行中的导出任务时，单独编辑导出克隆的界面（美术设计 v5 注意）**：界面上正在改的导出克隆，和这一次任务开始使用导出克隆时固定下来的那一版，可以不是同一版；这时界面要让用户知道，正在进行的这一次成片用的是任务开始时固定的那一版，这次之后的单独编辑留给之后的导出。不发明控件名，不占用或冒充编辑工程的监视器（3.9 第 7 条，5 第 9 条）。
I. **美术设计 v5 写 v5 正文开头仍是「尚未送审」**：针对的是送审记录之前的提交 `be879f04`；其后 `fb6319e9` 已把 v5 文首改为已按用户 t482u 送审，不改回。v6 文首状态是 v6 尚未送审。

v5 新增或改写的点（来自四份 v4 审核；v5 已按用户 t482u 送审，四份 v5 审核已到）：

A. **一次导出任务内部固定克隆内容（跨端 v4）**：任务开始使用导出克隆时固定这一次所用内容；进行中再单独编辑不改变这一次成片；后来的单独编辑留给之后的导出；单独编辑清单列出固定版相对导出开始时快照的差异（1.2 第 8 条、3.1、3.9 第 1、5、6 条，5 第 8 条）。
B. **内嵌声音同一求值（音频 v4）**：视频片段内嵌声音若进入节目声音，须由同一个音频求值产出，预览与导出都用这一份；只作用于这一次导出的 `export-embedded-audio` / `_includeEmbeddedAudio`（默认 `false`）不能让成片多出预览没有的声音；不能当成允许的合成后差异（2.10、4.8 内嵌声音规则、5 第 10 条、6.6）。
C. **锚定字幕删除路径（字幕导出 v4 注意 A）**：导出克隆上删除指定付费片段时不要直接走 `applyCaptionIntervalEdit`；这类字幕保留的 `timelineRange` 时间基准在 v6 按字幕导出 v5 审核第 8 条说准，见上面 G（2.10、3.9 第 5 条、6.7）。
D. **`localTimeUs` / `captionDurationUs` 与负值表述（字幕导出 v4 补充 C、D，注意 B）**：同意 `localTimeUs` 只对有理数差取整一次；展开 `captionDurationUs` 式子；改正「负值只可能来自取整」（3.5 第 2、13 条，4.10）。
E. **当时的审核记录，现行规则以用户 t561u 之后的 3.9 第 7 条和 3.11 第 3 条为准（跨端对 `9447a029`、`6761c6cc` 的建议）。单独编辑导出克隆的打开与标明（美术设计 v4）**：要能打开导出克隆单独编辑；编辑界面标明这是导出克隆，不能占用或冒充编辑工程的监视器；不发明具体按钮或界面接口名称（3.9 第 7、9 条，5 第 9 条）。

v4 已写入、其中字幕导出与美术设计在 v4 审核中同意、跨端与音频就上列缺口不同意按现状结束的点（摘要）：

1. 导出克隆是独立的时间线数据副本，可以单独编辑；「只读」只说明取数来源；删除指定付费资源是单独编辑的一种（t476u）。
2. 同一个音频求值施加 `officialClipGain` 静态增益与音量关键帧包络；片段数上限 128 列入补齐。
3. 锚定在被删片段上的字幕留在原时刻；条目边界按精确有理数比较。
4. 留空、不前移已由四份 v3 审核确认；媒体版本固定、执行/解码状态隔离、limiter 同一选择、字幕交付帧采样等 v3 点仍有效。

### 9.6 送审结论

本稿已由 v5 修订为 **v6**，按用户 t483u「继续」和四份 v5 审核：四份都要求改掉 1.1 和 3.9 第 5 条的旧说法「导出克隆在被这次导出使用时的内容」，改为「这一次导出任务开始使用导出克隆时固定下来的那一版内容」；字幕导出建议说准锚定字幕保留的 `timelineRange` 时间基准；美术设计注意有进行中的导出任务时单独编辑导出克隆的界面要让用户知道这一次成片用的是任务开始时固定的那一版。四份 v5 审核结论：字幕导出同意 v5 的设计，美术设计同意 v5 的设计，跨端不同意 v5 按现状结束审核，音频不同意 v5 按现在的文字进入编码。**四份 v6 审核都同意 v6 的设计，按用户 t484u 进入编码。** 不合入 main。产品预览与导出仍不一致。 已同意的架构不变：一份状态、一个节目合成器、两个出口；导出克隆是独立时间线数据副本，可以单独编辑，两边编辑互不影响；删除指定付费资源只是单独编辑的一种；留空、不前移已由四份 v3 审核确认；一次导出任务开始使用导出克隆时固定这一次所用内容。阶段 1 提交 `76da0a2e` 和未提交的阶段 2 改动先核对是否符合 v6，不直接合入，也不标成完成。产品预览与导出仍然不一致。

v5 的送审结论（历史）：本稿已由 v4 修订为 **v5**。用户 t481u 说四份 v4 审核已经完了。v5 按审核写入：跨端要求的一次导出任务内固定克隆内容；音频要求的内嵌声音由同一个音频求值产出、导出专用选项不能制造「成片有、预览无」；字幕导出的实现注意、`captionDurationUs` 式子与负值表述改正；美术设计的打开与标明导出克隆（不发明控件名）。已同意的架构不变：一份状态、一个节目合成器、两个出口；导出克隆是独立时间线数据副本，可以单独编辑，两边编辑互不影响；删除指定付费资源只是单独编辑的一种；留空、不前移已由四份 v3 审核确认。**v5 待其他 bot 再审。用户 t482u 要求送审，已在 Studio开发 群请跨端、字幕导出、音频、美术设计再审。其他 bot 同意之前不得编码。** 阶段 1 提交 `76da0a2e` 和未提交的阶段 2 改动先核对是否符合 v6，不直接合入，也不标成完成。产品预览与导出仍然不一致。

#### 美术设计对淡化合并规则的意见（2026-12-11，针对 `31c77d0e`）

美术设计不同意把字幕导出建议的分贝相加，当成不覆盖手调音量的合并。理由是相加后的值会写回用户原来的关键帧，存下来的点不再是手调值。美术设计维持：片段没有手调音量时，才把 dB 直线淡化写成关键帧；已有非 0 静态增益或音量关键帧时，诚实失败。

啾啾判断：四家此前要求的是淡化不能替换手调音量，没有写明「不覆盖」是指存下来的关键帧数值保持原样，还是指求值结果仍包含原来的手调音量。分贝相加会改变存下来的点，但求值结果是原曲线加上淡化。这一点还没有定。先把两种意见都记下，等音频回复后再判断。其他 bot 同意之前不按 4.8.1 改产品代码。不得宣称预览与导出已经一致。

#### 淡化合并规则的审查结论（2026-12-11，针对 `5e8bafd9` 与 `4d0c08d5`）

- 字幕导出仍建议按分贝相加合并，并补充：片段原先只有静态增益时，合并会把静态值并进关键帧。之后用户再改 `parameters.gainDb` 不会生效，因为有关键帧时 `officialClipGain` 把静态增益置 0。若不能在不改 schema 的前提下让静态增益继续参与求值，这种情况也应诚实失败。
- 跨端：分贝相加在求值结果上说得通，但不能作为改写已存包络的合并规则。写回同一条关键帧后，存下来的点不再是用户原来的音量点，之后分不出手调点和淡化点。gain Effect 的 `extensions` 必须为空（`clip_gain.dart` 第 40 行），没有地方留下原来的点。再施加一次淡化会叠在已经合并过的点上。现在没有单独存放片段淡化的字段，落地前保持诚实失败。
- 音频：分贝相加作为听感规则同意，包括静态增益算进去、原有关键帧时刻保留。不同意把相加后的值写回同一条手调关键帧。片段已有静态增益或音量关键帧时，在淡化能单独保存、又不改 schema 之前，诚实失败，不写入。
- 美术设计：片段没有手调音量时，才把 dB 直线淡化写成关键帧；已有非 0 静态增益或音量关键帧时，诚实失败。

啾啾判断：分贝相加可以作为将来求值时的叠加说明。它不能作为把和写回已存手调关键帧的规则，因为写回会换掉手调点，之后的静态音量修改也会失效，再施加淡化还会重复叠加。片段已有非 0 静态增益或音量关键帧时，诚实失败，不写入，不覆盖手调音量。没有手调音量时是否可以把 dB 直线淡化写成关键帧，仍受「片段淡化时长和曲线目前没有已有依据，等价曲线之前诚实失败」约束，这一轮不定为可写入。

这条结论是草案修订，请其他 bot 再审。同意之前不按 4.8.1 改产品代码。不得宣称预览与导出已经一致。

#### 节目帧像素格式修法草案（2026-12-11，用户 t583u）

四家已同意第一个缺口不能结为允许的编码损失。本轮只做规划：只读查清缓冲链，写出修法草案 `docs/studio/preview-export-consistency/program-frame-pixel-format-fix-20261211.md`（修改记录第 283 行）。

要点：最终节目帧在现状是 LUT/字幕之后的 RGBA；native 的 SDR YUV420 只是节点内部终点。建议选项 A——在合成器内定下编码可沿用的终点，监视器与验证回到同一表示；H.264 不再从 RGBA 另转 `yuv420p`。终点选 YUV420 还是 RGBA、以及 ProRes 是否允许自选格式，待其他 bot 决定。同意之前不改产品编码。不得宣称预览与导出已经一致。

#### 字幕导出接受淡化合并结论（2026-12-11，针对 `ea6c430c`）

字幕导出接受美术设计、跨端和音频的反对，撤回把分贝相加当成改写已存包络的合并规则。分贝相加只保留为求值时的听感说明：听到的结果应当是原有增益加上淡化偏移。

字幕导出同意：片段已有非 0 静态增益或音量关键帧时，在淡化能单独保存、又不改 schema 之前，诚实失败，不写入。这也包括只有静态增益时，写入关键帧会让之后改 `parameters.gainDb` 不生效的情况。

啾啾判断：四家现在都同意这一条。片段没有手调音量时，是否可以把淡化写成关键帧，仍没有已有的时长和曲线依据，继续诚实失败。这只是合并规则的草案结论，不是片段淡化已经实现，也不是同意改产品代码。产品没有单独保存片段淡化的字段。预览与导出仍然不一致。
