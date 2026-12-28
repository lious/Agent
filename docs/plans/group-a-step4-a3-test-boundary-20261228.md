# 组 A 补缺·第四步边界补充：A3 路由测试的旧计数与覆盖

- 日期：2026-12-28（Asia/Shanghai，UTC+8）
- 分支：`feat/studio-foundation-20261125`
- 上位规划：已获 4/4 的 `docs/plans/group-a-step4-agent-routing-20261228-r3.md`（远端 `80351f46`）
- 状态：**边界补充稿，供字幕导出、音频、跨端、美术设计四方审核。未获 4/4 同意前，不修改下述测试文件，也不推送第四步代码。**

## 一、为什么要补

R3 第 4.1 节允许更新三处旧豁免断言：

- `packages/studio_agent/test/timeline_capability_router_a1_test.dart`
- `packages/studio_agent/test/timeline_capability_router_a2_test.dart`
- `packages/studio_editor_ui/test/agent_track_master_wipe_routing_ag6_20261225_test.dart`

R3 同时要求 4A 把 `timeline.track.setVisualMuteSolo` 从 `exempt` 改为 `routed`，并要求编码后重跑 `timeline_capability_router_a1_test.dart` 至 `a4_test.dart`。

本地第四步实现位于 `/tmp/agent-repo-step3`，提交为 `eac0f143`、`a57a5b1f`、`67762e40`，尚未推送。在该实现上运行：

```
/home/box/flutter/bin/flutter test test/timeline_capability_router_a3_test.dart
```

`packages/studio_agent/test/timeline_capability_router_a3_test.dart` 有 2 项失败，其余 11 项通过：

1. 第 295–296 行：`expect(routedKinds.length, 76)`，实际为 77；`expect(exemptKinds.length, 4)`，实际为 3。注释写明豁免的 4 项是视觉轨静音独奏加 3 项受控导入。4A 去掉视觉轨静音独奏的豁免后，路由数加 1，豁免数减 1。
2. 第 990 行：`expect(allA3RoutedIds.length, 52)`，实际为 53。该集合取目录中已路由、非只读、且不在 A2 名单里的能力，因此新接入的 `timeline.track.setVisualMuteSolo` 被算进去。第 992–994 行还要求 `coveredA3` 等于 `allA3RoutedIds`。当前 `coveredA3` 没有这项能力的往返记录，所以只改计数仍会失败。

该测试文件不在 R3 第 4.1 节的允许改动清单中，因此实现时没有改它。这是规划文件边界漏列，不是实现偏离 R3 的行为规则。

## 二、拟补充的文件边界

只允许修改 `packages/studio_agent/test/timeline_capability_router_a3_test.dart`，且只做下面这些改动：

1. 第 295 行把路由操作计数从 76 改为 77。
2. 第 296 行把豁免操作计数从 4 改为 3，并把注释改为只剩 3 项受控导入。
3. 在 A3 往返测试组中，为 `timeline.track.setVisualMuteSolo` 增加一次 `verifyA3RoundTrip`：对视频轨或字幕轨设置 `muted` 或 `solo`，执行 dry-run、apply、undo、redo，并把该能力记入 `coveredA3`。不借这次补充改变产品行为。
4. 第 955 行测试名和第 990 行把 A3 新路由能力计数从 52 改为 53。保留 `coveredA3` 必须等于 `allA3RoutedIds` 的断言，不放宽完整性检查。

不允许借此修改 `packages/studio_document/`、`schemas/project.schema.json`、`apps/studio_demo/analysis_options.yaml`，也不接线 `timeline.audio.appendAsset`。

## 三、通过后的处理

四方同意本补充后，只按第二节修改该测试，再重跑 R3 第五节列出的定向测试和回归。独立复核通过后，才把第四步代码推到 `feat/studio-foundation-20261125`。

## 四、请四方审核的决定

是否同意把 `packages/studio_agent/test/timeline_capability_router_a3_test.dart` 补进第四步文件边界，并仅按第二节更新旧计数、补上 `timeline.track.setVisualMuteSolo` 的往返覆盖。
