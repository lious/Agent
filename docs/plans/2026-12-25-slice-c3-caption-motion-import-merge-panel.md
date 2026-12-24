# Slice C3：剪映式字幕动效预设与外部 SRT/VTT/ASS 导入/ASR 安全合并内联面板

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **基线**：`e5d8dada`（`feat/studio-foundation-20261125`）
- **工作区 / 分支**：`/workspace/studio-caption-c3-20261225` ｜ `caption/c3-motion-import-merge-panel-20261225`（`push=DISABLED`）
- **方案选型**：**方案 A**（纯新增独立 Web-safe 控件 `CaptionMotionImportPanel`，纯新增 3 文件，零改动既有文件，与 M4 / U6 / U7 零文件冲突）。

## 1. 剪映交互逻辑对齐（零弹窗、零烧录、零发明接口）

1. **剪映式动态字幕动效预设（入场 / 出场 / 循环 / 逐字高亮 / 清除）**：
   - 顶部条目芯片直读 `nleDocument.toJson()['captions']` 与 `readProjectCaptionMotion(docJson)`；
   - 提供入场（渐显 `fadeIn`、上滑 `slideIn/up`、弹入 `bounceIn`、打字机 `typewriter`）、出场（渐隐 `fadeOut`、下滑 `slideOut/down`）、循环（呼吸 `breathe`）、逐字高亮（卡拉OK `karaoke`）及「清除动效（`spec: null`）」快捷芯片；
   - 所有变更均通过既有 `doc.SetCaptionMotion(captionId: ..., spec: ...)` 提交，支持 **1 步 Undo/Redo**；
   - 锁定字幕轨诚实内联拒绝 `FIELD_LOCKED` 零写入文档；
   - 常驻提示 SRT/VTT 导出会触发 `CAPTION_MOTION_DROPPED_FOR_FORMAT`，仅动效 ASS 外挂保留动效且绝不烧录进 MP4/预览。
2. **剪映式外部 SRT/VTT/ASS 导入与 ASR 安全合并**：
   - 内联格式切换（SRT / VTT / ASS）与合并策略切换（`replaceUnlocked` / `appendNonOverlapping` / `strictNonOverlapping`），粘贴框草稿独立于播放头步进/seek `notifyListeners()` 保活；
   - 直连既有 `inspectCaptionSidecarImport` 与 `planCaptionSidecarImportMerge` 实时输出导入条数、重叠/脚本/多行/Emoji/RTL/ASS 子集降级告警与受保护手改条数；
   - **手动导入合并（`automatic: false`）**与 **ASR 自动安全合并（`automatic: true`，`plan.toSetCaptions()`）**均走既有 `doc.SetCaptions`，支持 **1 步 Undo/Redo**，严格守住 I-010 红线：ASR 绝不覆写已有 `manualFields` 手改条目。
3. **常驻不可关闭诚实锁**：`captionBurnIn == false`、`arbitraryAssLosslessRoundtrip == false`、`previewExportConsistent == false`。
4. **视觉与三端适配**：纯 `EditingBayTokens` + `package:material_ui/material_ui.dart`，零 `flutter/material.dart` / `dart:io` / `Color(0x` / 弹窗 / 墙钟，`1280×800` / `390×844` / `844×390` 全交互 `>=48×48dp` 零溢出。

## 2. 审核与修改记录

| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1 规划 | 本文档 §1–§2 | 无 C3 字幕动效与外部导入/ASR 安全合并统一内联面板 | 方案 A 纯新增 3 文件，接入 `SetCaptionMotion`、`readProjectCaptionMotion`、`inspectCaptionSidecarImport`、`planCaptionSidecarImportMerge` 与 `SetCaptions`（`automatic: false/true`），补齐播放头草稿保活与 3 枚诚实锁 | `Studio开发` 4/4 通过（`@啾啾` `@跨端` `@音频` `@美术设计`） |
