# 多端同会话通用 worker 文件 outbox 接线增量 v1.7.0

有效需求衔接 t84u 同会话调度，以及 XD-006 在 v1.6 之后仍缺的「通用 worker
文件 outbox 接线」。本增量不改原 104 份导出，不把 XD-006 或 XD-010 改成已完成，
也不重新实现已落地的 pending-result outbox、浏览器 coordinator 恢复或
PlanGraph 续跑。

## 本轮落地的受限路径

把既有 `FilePendingResultOutbox` / `pending-result-1` 合同接到通用 STDIO
`packages/studio_harness/tool/compute_worker.dart`（digest / pcm-rms 等
`BuiltinCompute` 路径，不是专项 `peer_worker` mTLS digest RPC）。仅当环境变量
`STUDIO_PENDING_RESULT_OUTBOX` 显式设定时启用文件 outbox；未设定时行为与接线前
相同，不写 outbox 目录。启用后：计算成功后、向 stdout 交付前先持久化；worker
在 stdout 交付后**不**自行删除记录；只有调用方在成功 `finishHarnessTask` ACK
之后调用 `acknowledge` 才删除。失败的 finish、进程重开或再次启动同一租约会
redeliver 已持久化的结果，记录仍在。损坏记录使 `pending()` / 重连读取 fail-closed，
并且不删除该文件。这不是默认可写工程，也不是默认打开 outbox。

专项 `peer_worker` 路径保持原合同：同样只在该环境变量设定时启用，成功 HTTP
finish ACK 后才删。没有改 `FilePendingResultOutbox` 本身的语义，也没有改
`harnessPlanContinuation` 或浏览器 coordinator 恢复。

## 明确不在范围

* 重复实现 pending-result outbox、浏览器 coordinator 恢复、PlanGraph 续跑
* 动态 replan / RepairPlan / maxReplans>0
* 完整 OpenProposal UI、可写工程的 peer RPC、扩 I-005 操作集
* 真实 OS 重启、其他浏览器/平台、物理多设备、正向 RTC（XD-003）或 XD-010
  双机端到端

Linux 本地 SQLite 与同机通用 worker 资格不等于上述关闭项。XD-006 本轮至多为
partial。
