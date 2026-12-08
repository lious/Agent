# 切片完成状态（2026-12-08 Asia/Shanghai）

| 切片 | 状态 | 说明 |
|---|---|---|
| 1 入口接线 | 完成（逻辑） | Linux/macOS/Web 开启跨端接力；设置「设备配对」；协作提交/接收控件；剧组/剧本杀首页入口进呈现宿主；落盘前标明尚未持久 |
| 2 独立落盘 | 完成（逻辑） | CollabLedger + SyncEventLog sidecar；PlaySessionLedger；文件 sidecar 在 studio_peer_io；不升 user_version |
| 3 便捷发起 | 完成（逻辑） | 公开邀请/QR 容量、口令索引（需地址+证书确认）、引导连接策略、Bonjour 接口+loopback/不可用实现；PeerInviteLogicFields |
| 4 前台推送与补齐 | 完成（逻辑） | POST subscribe 流式按行；写出后刷新；跳过立即关闭；保活 3s；补齐分页 ≤64KiB；不内联提案正文；TLS 订阅实测通过 |
| 5 玩法经 peer 递送 | 完成（同机逻辑） | PeerPlayLanTransport / PeerPlayDeliveryHost 替换 loopback 递送路径；非物理双机 |
| 6 多设备验收包 | 部分 | 证据目录与矩阵已建；物理双机 **未测**；Web 跨设备标 **受阻** |

## 未做 / 受阻

- 真实 Bonjour/mDNS 系统集成（仅 loopback/Unavailable）
- 物理双机 LAN 验收
- Web 跨设备（RTC 直连不可用，无静默 TURN）
- 美术视觉稿
- 推送/合并到 main
