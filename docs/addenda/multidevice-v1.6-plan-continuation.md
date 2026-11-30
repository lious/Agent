# 多端同会话动态 PlanGraph 恢复继续增量 v1.6.0

有效需求衔接 t84u 同会话调度，以及 XD-006「持久分布式任务租约 / 回执 / outbox」
中仍缺的「动态 PlanGraph / 通用 worker 恢复」。本增量不改原 104 份导出，不把
XD-006 或 XD-010 改成已完成，也不引入第二套调度器。

## 本轮落地的受限路径

在既有 `takeoverHarnessPlan` boot CAS（保留 attempt/fence/预算、撤销后不自动
续权）之上，增加只读的 `harnessPlanContinuation`：在**已授权的当前
coordinator boot** 下，按原 pinned PlanGraph 报告 committed / running / ready
（依赖已提交）/ blocked / cancelled。这不是新计划，不是 maxReplans 动态改写，
也不恢复 grant、listener 或权限。检查不观察 wall 时钟、不写 step 或 outbox，
因此未知停机耗尽剩余 wall 预算后仍可 inspect；新的 claim/compute 仍返回
`PLAN_WALL_BUDGET_EXHAUSTED`。

主人显式 takeover 之后，已提交节点与 candidate outbox 保留，未完成节点继续留
在**同一 plan hash** 上，由新 boot 重新领取；旧 boot 的 inspect / finish /
claim 失败为 `COORDINATOR_FENCED` 或 `LEASE_FENCED`，不能静默继续。失败的
takeover（错误 expectedBoot）同样 fail-closed：原 boot 仍可继续，已提交工作不
被丢弃。本批用 Linux 同机通用 `compute_worker`（digest / pcm-rms，不是专项
peer digest RPC）验证恢复后剩余节点仍可按原 DAG 交付，reduce 依赖节点在前置
成功后才就绪。工程 revision 不变。

## 明确不在范围

* 完整动态 replan / RepairPlan / maxReplans>0、任意 handler、模型或付费节点
* 重复实现已落地的浏览器 coordinator 恢复或 worker pending-result outbox
* 通用 worker 在 finish ACK 前的文件 outbox 接线（已有 codec / 专项
  peer_worker 路径保持不动）
* 可写工程的 peer RPC、完整 OpenProposal UI、扩 I-005 操作集
* 真实 OS 重启、其他浏览器/平台、物理多设备、正向 RTC（XD-003）或 XD-010
  双机端到端

Linux 本地 SQLite 与同机子进程资格不等于上述关闭项。XD-006 本轮至多为
partial。
