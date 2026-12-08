# 多端协作功能逻辑证据（2026-12-08）

独立工作区：`/workspace/studio-collab-logic`  
分支：`collab/logic-20261208`  
基线：`53bf47fd`  
设计：`/workspace/studio-collab-logic-plan/design.md`

## 切片状态

见同目录 `slice-status.md`。

## 平台矩阵（诚实）

| 平台 | 逻辑单测 | 物理双机 | 备注 |
|---|---|---|---|
| Linux 桌面 | 见 test-results.md | 未测 | 本机同进程 / loopback |
| macOS | 未测 | 未测 | |
| Windows | 未测 | 未测 | |
| iOS / Android | 未测 | 未测 | |
| Flutter Web 跨设备 | 受阻 | 受阻 | 直接 RTC 不可用；无静默 TURN |

禁止把 Linux 单测写成全平台或物理双机完成。
