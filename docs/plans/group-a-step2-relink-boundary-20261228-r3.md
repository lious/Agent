# 规划补充 R3：组 A 补缺第二步，离线素材面板的单个重连与替换

- 日期：2026-12-28 17:10（Asia/Shanghai，UTC+8）
- 状态：待字幕导出、音频、跨端、美术设计审核。未获 4/4 前不改 `offline_media_relink_panel.dart`。
- 取代：初稿 `docs/plans/group-a-step2-relink-boundary-20261228.md`，以及 R2 `docs/plans/group-a-step2-relink-boundary-20261228-r2.md`。
- 初稿把收纳放在身份校验和替换校验之前，四方均不同意。
- R2 已改为先校验再收纳，但第 4 条只写了没有收纳端口时直接登记。跨端和字幕导出要求跳过条件与媒体库一致：没有可用工程根时也跳过收纳。
- 依据：已获 4/4 的 `docs/plans/group-a-gaps-20261228-r7.md` 第 3.2 节第 1 条和第 3.3 节。R6 与 R7 的这两节相同。
- 分支：`feat/studio-foundation-20261125`。不合入 `main`。

## 缺口

`OfflineMediaRelinkPanel` 的单个重连仍直接调用 `session.relinkMedia`，单个替换仍直接调用 `session.replaceMedia`，没有收纳。该面板可以从 `MediaBinPanel` 和 `CrossDeviceProjectHandoffPanel` 进入。第 3.3 节没有列出 `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`。

收纳端口已经挂在 `session.mediaCollector` 上，由壳层写入。只改这个面板、不改 `CrossDeviceProjectHandoffPanel`，可以拿到收纳端口。

## 顺序

媒体库的单个重连先执行 `OfflineRelinkService().relink(old, candidate)`，通过后才收纳，再调用 `session.relinkMedia`。身份校验比较哈希、类型和时长。失败提示沿用现有的 `RELINK_IDENTITY_MISMATCH`。

替换的检查在 `replaceMedia` 里，发生在写入之前：

- 候选素材离线：`REPLACE_SOURCE_OFFLINE`
- 类型不一致：`REPLACE_TYPE_MISMATCH`
- 任一引用片段会读过替换文件末尾：`REPLACE_SOURCE_TOO_SHORT`

这些检查失败时不得复制文件进工程。校验失败留下的复制文件不属于收纳失败，不能指望收纳失败时的临时文件清理。

媒体库跳过收纳的条件见 `media_bin_panel.dart` 的 `_collectIfConfigured`：没有收纳端口，或者没有可用工程根时，直接返回原条目，不调用收纳端口。可用工程根是非空的 `session.projectRoot`；Web 在 `session.webLogicalRelativePaths` 为真时，用当前草稿 id 作为逻辑根。

## 提议

只扩大第二步的文件边界，增加：

- `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`

1. 单个重连：探测成功且草稿未切换之后，先执行与媒体库相同的 `OfflineRelinkService().relink(old, candidate)`。校验失败则不收纳、不登记，并保留现有的 `RELINK_IDENTITY_MISMATCH` 页内提示。校验通过后才收纳。收纳成功后才调用 `session.relinkMedia`。
2. 单个替换：探测成功且草稿未切换之后，先做 `replaceMedia` 现有的离线、类型和时长检查。校验失败则不收纳、不登记，并保留现有失败提示。校验通过后才收纳。收纳成功后才调用 `session.replaceMedia`。
3. 收纳失败、取消，或收纳期间草稿已切换时，不登记，清理临时文件，并在页内显示失败。忙碌状态在结束时恢复。
4. 跳过收纳的条件与媒体库 `_collectIfConfigured` 相同：没有收纳端口，或者没有可用工程根时，保持现有直接登记，不调用收纳端口，也不假装已经收纳。可用工程根是非空的 `session.projectRoot`；Web 在 `webLogicalRelativePaths` 为真时，用当前草稿 id 作为逻辑根。
5. 批量目录重连继续走已经收纳的 `batchRelinkOfflineMedia`，本补充不改它的撤销合并规则。
6. 不改 `CrossDeviceProjectHandoffPanel`。若实现时发现收纳端口传不过去，先停下来补进边界，再审一次。

## 测试

- 从离线素材面板做单个重连和单个替换时，校验通过的外部文件进入工程内相对路径后再登记。
- 身份不匹配的单个重连，以及离线、类型不符或时长不足的单个替换：工程内不新增这次复制的文件，媒体登记不变。
- 没有收纳端口，或没有可用工程根且不是 Web 逻辑相对路径时，不调用收纳端口，登记行为与现在相同。
- Web 在 `webLogicalRelativePaths` 为真且有草稿 id 时，按逻辑根收纳。
- 收纳失败或草稿切换时，媒体登记不变。
- 重跑第二步定向测试、第一步撤销测试和 D1–D8 回归。

## 推送

第二步在这个缺口关闭并复核通过之前不推送。`apps/studio_demo/analysis_options.yaml` 的本地排除项不属于第二步，不纳入提交。
