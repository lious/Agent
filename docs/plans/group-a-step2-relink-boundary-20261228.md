# 规划补充：组 A 补缺第二步，离线素材面板的单个重连与替换

- 日期：2026-12-28 17:06（Asia/Shanghai，UTC+8）
- 状态：待字幕导出、音频、跨端、美术设计审核。未获 4/4 前不改 `offline_media_relink_panel.dart`。
- 依据：已获 4/4 的 `docs/plans/group-a-gaps-20261228-r7.md` 第 3.2 节第 1 条和第 3.3 节文件边界。
- 分支：`feat/studio-foundation-20261125`。不合入 `main`。

## 缺口

R7 第 3.2 节第 1 条要求：媒体库导入、单个重连、批量重连都先经宿主注入的收纳端口复制并校验，完成后再登记媒体。复制失败、取消或期间切换工程时不登记，并清理临时文件。

第二步实现和独立复核确认：

- `MediaBinPanel` 的导入和单个重连已经先收纳再登记。
- `batchRelinkOfflineMedia` 已经先收纳，并合并为一步撤销。
- `OfflineMediaRelinkPanel` 的单个重连仍直接调用 `session.relinkMedia`，单个替换仍直接调用 `session.replaceMedia`，没有先收纳。位置在 `packages/studio_editor_ui/lib/offline_media_relink_panel.dart` 的 `_confirm`。
- 这个面板可以从 `MediaBinPanel` 和 `CrossDeviceProjectHandoffPanel` 进入，是产品可达路径。

第 3.3 节没有列出 `offline_media_relink_panel.dart`。复核没有越过这个边界去改它。

不能只在会话方法里改成异步收纳、却不让面板等待结果。那样会丢掉失败提示，以及忙碌和取消状态。从父面板包装探测函数也不合适：目录扫描时可能在身份校验前复制，并复制不匹配的文件。

## 提议

只扩大第二步的文件边界，增加：

- `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`

行为保持 R7 第 3.2 节第 1 条，不另定规则：

1. 单个重连在探测成功、且草稿未切换之后，先等待与媒体库相同的收纳。收纳成功后才调用 `session.relinkMedia`。
2. 单个替换同样先收纳，成功后才调用 `session.replaceMedia`。
3. 收纳失败、取消，或收纳期间草稿已切换时，不登记，清理临时文件，并在页内显示失败。忙碌状态在结束时恢复。
4. 没有注入收纳端口时，保持现有直接登记，不假装已经收纳。
5. 批量目录重连继续走已经收纳的 `batchRelinkOfflineMedia`，本补充不改它的撤销合并规则。
6. 不改 `CrossDeviceProjectHandoffPanel`，除非审核认为必须改它才能把收纳端口传到该面板。若必须改，先停下来补进边界，再审一次。

## 测试

补充定向测试：从离线素材面板做单个重连和单个替换时，外部文件先进入工程内相对路径再登记；收纳失败或草稿切换时媒体登记不变。并重跑第二步定向测试、第一步撤销测试和 D1–D8 回归。

## 推送

第二步在这个缺口关闭并复核通过之前不推送。`apps/studio_demo/analysis_options.yaml` 的本地排除项不属于第二步，不纳入提交。
