# 规划补充 R4：组 A 补缺第二步，离线素材面板的单个重连与替换

- 日期：2026-12-28 17:12（Asia/Shanghai，UTC+8）
- 状态：待字幕导出、音频、跨端、美术设计审核。未获 4/4 前不改 `offline_media_relink_panel.dart`。
- 取代：初稿、R2、R3。
- R3 已写明跳过条件和有效工程根的定义，但没有写明收纳时把这个有效根传给端口。跨端在审核 R2 时要求写明这一点，并要求测试分开覆盖原生保存后的相对路径、Web 按草稿 id 存字节，以及有端口但没有有效根时不显示已收纳。字幕导出同意 R2 时也指出：原生收纳返回的是工程内文件的绝对路径，相对路径要在保存后断言。
- 依据：已获 4/4 的 `docs/plans/group-a-gaps-20261228-r7.md` 第 3.2 节第 1 条和第 3.3 节。
- 分支：`feat/studio-foundation-20261125`。不合入 `main`。

## 有效工程根

与媒体库 `_collectIfConfigured` 和 `batchRelinkOfflineMedia` 相同：

- `session.projectRoot` 非空时，有效工程根就是它。
- 否则，当 `session.webLogicalRelativePaths` 为真且当前草稿 id 非空时，有效工程根是当前草稿 id。
- 两者都没有时，没有有效工程根。

Web 宿主设置 `pairingIsWeb: true`，没有注入 `projectRootForDraft`，所以 Web 上 `session.projectRoot` 为空。Web 收纳端口把传入的 `projectRoot` 当作草稿 id 写入媒体字节存储。不能把空的 `session.projectRoot` 传给端口。

## 提议

只扩大第二步的文件边界，增加：

- `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`

1. 单个重连：探测成功且草稿未切换之后，先执行与媒体库相同的 `OfflineRelinkService().relink(old, candidate)`。校验失败则不收纳、不登记，并保留现有的 `RELINK_IDENTITY_MISMATCH` 页内提示。校验通过后才收纳。收纳成功后才调用 `session.relinkMedia`。
2. 单个替换：探测成功且草稿未切换之后，先做 `replaceMedia` 现有的离线、类型和时长检查（`REPLACE_SOURCE_OFFLINE`、`REPLACE_TYPE_MISMATCH`、`REPLACE_SOURCE_TOO_SHORT`）。校验失败则不收纳、不登记，并保留现有失败提示。校验通过后才收纳。收纳成功后才调用 `session.replaceMedia`。
3. 收纳时把上面定义的有效工程根传给 `session.mediaCollector`，不传空的 `session.projectRoot`。
4. 收纳失败、取消，或收纳期间草稿已切换时，不登记，清理临时文件，并在页内显示失败。忙碌状态在结束时恢复。
5. 没有收纳端口，或者没有有效工程根时，保持现有直接登记，不调用收纳端口，不把缺少工程根当成收纳失败，也不显示已收纳。
6. 批量目录重连继续走已经收纳的 `batchRelinkOfflineMedia`，本补充不改它的撤销合并规则。
7. 不改 `CrossDeviceProjectHandoffPanel`。若实现时发现收纳端口传不过去，先停下来补进边界，再审一次。

## 测试

- 原生端有工程根时，校验通过的单个重连和单个替换先收纳再登记。相对路径按保存后的持久化路径断言，不要求登记当下的 uri 已经是相对路径。
- Web 端在 `webLogicalRelativePaths` 为真时，把字节存到当前草稿 id。不把原生相对路径的结果写成 Web 也通过。
- 身份不匹配的单个重连，以及离线、类型不符或时长不足的单个替换：工程内不新增这次复制的文件，媒体登记不变。
- 收纳端口存在但没有有效工程根时，登记保持现状，不调用收纳端口，也不显示已收纳。
- 没有收纳端口时，登记保持现状。
- 收纳失败或草稿切换时，媒体登记不变。
- 重跑第二步定向测试、第一步撤销测试和 D1–D8 回归。

## 推送

第二步在这个缺口关闭并复核通过之前不推送。`apps/studio_demo/analysis_options.yaml` 的本地排除项不属于第二步，不纳入提交。
