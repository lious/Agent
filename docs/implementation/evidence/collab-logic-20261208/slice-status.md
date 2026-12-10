# 切片完成状态（2026-12-08 Asia/Shanghai）

| 切片 | 状态 | 说明 |
|---|---|---|
| 1 入口接线 | 完成（逻辑） | Linux/macOS/Web 开启跨端接力；设置「设备配对」；协作提交/接收控件；剧组/剧本杀首页入口进呈现宿主；落盘前标明尚未持久 |
| 2 独立落盘 | 完成（逻辑） | CollabLedger + SyncEventLog sidecar；PlaySessionLedger；文件 sidecar 在 studio_peer_io；不升 user_version |
| 3 便捷发起 | 完成（逻辑+配对入口） | 公开邀请可复制载荷；发现列表入口（Linux 显示系统发现不可用，不伪装设备）；hostAddressKnown 仅引导/粘贴/发现；口令仍需地址+指纹确认 |
| 4 前台推送与补齐 | 完成（逻辑） | POST subscribe 流式按行；写出后刷新；跳过立即关闭；保活 3s；补齐分页 ≤64KiB；不内联提案正文；TLS 订阅实测通过 |
| 5 玩法经 peer 递送 | 完成（同机产品路径接线） | 呈现宿主经配对后的 play.deliver POST；主持方校验后推给授权订阅者；未配对/Web 诚实本机；同机 TLS 测通；非物理双机 |
| 6 多设备验收包 | 部分 | 证据目录与矩阵已建；物理双机 **未测**；Web 跨设备标 **受阻** |

## 未做 / 受阻

- 真实 Bonjour/mDNS 系统集成（仅 loopback/Unavailable）
- 物理双机 LAN 验收
- Web 跨设备（RTC 直连不可用，无静默 TURN）
- 美术视觉稿
- 推送/合并到 main

## 复核修复（f287b1df 之后）

1. 协作绑定：`DraftBoundProjectPort` 复用同一草稿工程文档；优先 `collabDocument` / 裸 ProjectDocument；编辑写回同一草稿。
2. 默认壳配对：`studio_demo` 注入现有 `PeerPanel`；Web `pairingIsWeb: true` 标明 RTC 不可用与跨设备受阻。
3. 玩法宿主：`PlayPresentationController` 接到 `PlaySessionLedger`；有 sidecar 读写才标已落盘，否则诚实「尚未持久」。
4. 提交/接收：接到本机账本；若注入 peer catch-up/fetch 则走补齐路径。面板展示同步路径文案。默认壳未完成配对时仍是「账本 + 本地」，不是假装已接网络。


## Follow-up after 7b3fd716 review (2026-12-08 17:06 +0800 Asia/Shanghai)

1. **Project port (design 5.2)** — Default desktop shell (`apps/studio_demo`) injects `WorkspaceProjectCommandPort` + `bindCollabSession` that calls `StudioWorkspace.openOrCreateProject(projectId: draft.id)`. Mapping: `CreationDraft.id` == SQLite `projectId`. Bootstrap `demo-project` remains only until a draft is opened; opening a draft switches the active workspace project. Default Web shell opens `BrowserProjectStore` and binds `BrowserProjectCommandPort` the same way. Shell refuses to mint a memory port when binder is missing (honest label). `DraftBoundProjectPort` kept for tests/legacy only.

2. **Collab ledger sidecar** — Desktop: `CollabLedgerFileStore` under data dir `collab_sidecars/`; restore on reopen; does not bump `studio_store` user_version. Web: `WebCollabLedgerStore` via browser localStorage (injected); panel `persisted` true when binder succeeds.

3. **WebPeerPanel (design 5.1)** — Default Web shell mounts `WebPeerPanel` as `nativePeerPanel` and keeps RTC-blocked honesty copy in `DevicePairingPanel`.

4. **Web play sidecar** — `WebPlaySessionStore` wired to shell `loadPlaySession`/`savePlaySession`. Verified with injectable round-trip test (same adapter contract as localStorage).

Not claimed: physical dual-device, real Bonjour discovery, full-platform RTC, Chrome IndexedDB E2E of shell bootstrap this turn.


## Follow-up after cd484b54 (2026-12-08 ~17:20 +0800 Asia/Shanghai)

1. **Invite logic fields on PeerPanel** — `PeerInviteLogicFields` mounted in default desktop `PeerPanel` (fingerprint / QR capacity / passcode + guide-connect button). Passcode issued on host listen. Visual polish still art's job.

2. **Subscribe push / catch-up / proposal.get** — `ComputeSessionCoordinator.listen` accepts `authorizeSubscribe` + `handleSyncOperation`. `CollabPeerSyncOps` serves catchUp/get/push/passcode.lookup from ledger. PeerPanel wires host publish + joiner `PeerTlsClient` into `CollabPeerSyncBridge` → shell `attachPeerSync`. Unpaired remains honest「需配对后的 peer 桥」.

3. **Guide-connect vs real PeerTlsServer** — Measured: observe works without client cert on this Dart/OpenSSL stack and reads server fingerprint; also works presenting client cert. No HTTP/app data before confirm. `clientContext` optional param added. Tests: `guide_connect_live_server_test.dart`.

4. **collabPersisted** — demo no longer passes `collabPersisted: true` at startup; only after binder attaches sidecar ledger.

5. **Draft vs SQLite content** — **Not the same document.** Workbench restores `draft.project` clips/tracks snapshot; collab binds SQLite `ProjectDocument` keyed by `draft.id` (title/metadata). Collab edits do not rewrite timeline clips/tracks. Aligning those would touch editor undo/document materialize paths — left dual by design this turn; UI must not claim timeline==collab project.

Not claimed: physical dual-device, real Bonjour, Web PeerInviteLogicFields on WebPeerPanel, full-platform RTC.


## Follow-up after 57f3b075 (subscribe-first + passcode lookup)

1. **Joiner subscribe** — `peer-collab-subscribe` starts `PeerTlsClient.subscribe` after fingerprint confirm + ledger bind; not after compute task. Push refs → `proposal.get` → collab `remoteInbox`. Catch-up kept for reconnect.

2. **proposal.push publish** — host `CollabPeerSyncOps` publishes refs via `syncHub` to authorized subscribers **excluding the pusher**.

3. **Passcode lookup** — UI button gates on address + local fingerprint confirm before send. Server still requires mTLS client cert; `hostAddressAlreadyKnown` / `peerCertificateConfirmed` are **client-asserted** (server does not verify the human check). Returns public invite only; no auto-grant.

4. **WebPeerPanel** — mounts `PeerInviteLogicFields` with RTC/跨设备受阻 honesty; lookup disabled.

5. **Deserialization** — collab panel only submits `RenameTitleIntent` via `submitTitleProposal`; `fromJson` covering renameTitle matches the panel surface.

Draft clips/tracks vs SQLite ProjectDocument remain dual / not auto-aligned.


## Follow-up after ec30b9e9 (2026-12-08 ~17:27 +0800 Asia/Shanghai)

1. **Play peer delivery on presentation host** — `PlayPresentationController` + `PlayPeerDeliveryHooks` wired from shell `openPlayPresentation` via `CollabPeerSyncBridge.playSend`. Host `CollabPeerSyncOps.playDeliver` + `play.envelope` publish to other authorized subscribers. Unpaired / Web show honest local-only copy (never claim cross-device). Same-machine TLS `play.deliver` test passes. Not physical dual-device.

2. **Discovery entry** — Pairing `PeerPanel` shows discovery list; defaults to `UnavailablePeerDiscovery` with explicit「系统发现不可用」and empty list (no fake devices). No public relay. Selecting a record (when a real discovery impl exists) still requires full fingerprint confirm; discovery never carries passcode.

3. **Public invite payload** — `PeerInviteLogicFields` shows selectable/copyable public invite JSON (no private key). Host listen fills `_qrPreview`. Web panel shows invitation JSON when present.

4. **hostAddressKnown** — No longer true from default `127.0.0.1` text field or from host listen alone. Set only by guide-connect, apply-pasted-invite, discovery select, or successful collab subscribe to a remote host.

Draft clips/tracks vs SQLite ProjectDocument remain dual. No captions/audio underrun/undo-path edits. No push/merge. No direct RTC retry.

Invite widget tests: run under `packages/studio_peer_ui` (or path to that test file). Running some editor_ui suites that pull `material_ui` shaders from the wrong cwd can fail looking for `packages/material_ui/shaders/ink_sparkle.frag` — that is a test cwd issue, not product logic.


## Follow-up after host-play / visibility / fingerprint (2026-12-08 ~17:40 +0800 Asia/Shanghai)

1. **Host local play.deliver** — `CollabPeerSyncOps.localHostFingerprint` lets the hosting coordinator apply its own play event and push to authorized subscribers; subscribe auth remains peer-only (mTLS stranger still PEER_NOT_AUTHORIZED).

2. **Late play attach** — Shell `_syncOpenPlayDeliveryFromBridge` attaches/clears `PlayPresentationController.attachPeerDelivery` when pairing becomes live or is cleared while 剧组/剧本杀 is open.

3. **Play push filter + size** — No snapshot-reply broadcast; confidential scopes need fingerprint→scope mapping; oversized frames become refs-only (no `SYNC_FRAME_TOO_LARGE` from host emit). Play fetch-by-ref / sync-log catch-up for play **still unfinished**.

4. **Fingerprint confirm** — Joining UI requires known guide/invite fingerprint match; any 64-char string alone is not confirmation; passcode lookup stays gated.

No captions/audio underrun/undo-path edits. No push/merge. No direct RTC retry. Draft clips/tracks vs SQLite ProjectDocument remain dual.


## Follow-up play fetch + scope honesty (2026-12-08 Asia/Shanghai)

1. **Scope mapping** — No invented peer→play binding. `scopesForRegisteredDevice` only when play session already has the peer offer deviceId. Otherwise confidential unpushed; UI says so.

2. **Play sync durability** — CollabLedger sidecar stores play envelopes + sync log `playEvent` refs; `play.get` + visibility-filtered catch-up; subscribe pump fetches oversized refs. No studio_store v10.

## Remaining-gap encoding (2026-12-10 Asia/Shanghai)

Branch `collab/logic-20261208` in worktree `/workspace/studio-collab-logic`. Local commits only; **not pushed**; **not merged to main**.

### Same-machine logic tests that passed this turn

Commands (Linux box, Flutter/Dart toolchain under `/workspace/toolchains/flutter`):

```bash
cd packages/studio_peer_io && dart test \
  test/snapshot_get_test.dart \
  test/dns_sd_codec_test.dart \
  test/native_peer_discovery_test.dart
cd packages/studio_collab_edit && dart test test/sync_log_product_truncate_test.dart
cd packages/studio_editor_ui && flutter test \
  test/collab_snapshot_ref_fetch_test.dart \
  test/play_explicit_device_register_test.dart
```

Results: all of the above passed (20 tests across those files).

Covered behaviors:

- `snapshot.get` authorized chunk (32 KiB raw / ≤64 KiB encoded response), stranger `PEER_NOT_AUTHORIZED`, `SYNC_SNAPSHOT_CHANGED`, `SYNC_SNAPSHOT_TRANSFER_MISMATCH`
- Unauthorized mid-transfer drops saved snapshot transfer for that requester fingerprint (啾啾 coding note 1)
- Receiver fetches truncated snapshot ref body; does **not** put it in `remoteInbox`; panel keys `collab-truncated-snapshot-status`
- Receiver discards when later `chunkCount` differs from the first chunk (啾啾 coding note 2); also on `snapshotId` / `chunkIndex` / `transferId` mismatch
- Product path truncates play sync log at soft limit (default 10000; test uses 3) and catch-up returns snapshot/ref
- Explicit play-device register; pairing alone does not register; register button disabled without paired deviceId
- DNS-SD codec fixed-byte announce/probe/browse match design 3.4.6; decode rebuilds sample; goodbye TTL 0 yields no records; passcode TXT dropped
- `NativeMdnsPeerDiscovery` with `multicastAvailable: false` → `PEER_DISCOVERY_UNAVAILABLE` (advertise + browse); browse merge emits once and drops goodbye

Default shell discovery remains `UnavailablePeerDiscovery` (PeerPanel default). Web does not start native Bonjour.

### Not tested / still blocked (do not claim done)

| Area | Status |
|---|---|
| Physical dual-device on a real LAN | **未测** |
| Web cross-device collaboration | **受阻**（无直接 RTC / 无静默 TURN） |
| Real LAN Bonjour multicast between two machines | **未测**（编解码与 unavailable 路径 ≠ 组播互通） |
| macOS / Windows / iOS / Android product runs | **未测** |
| Draft timeline clips vs SQLite ProjectDocument | **仍是两套**，本轮未对齐 |

Codec byte tests prove packet format only. Native discovery class existing does not mean multicast was measured on a LAN.

### Commits this turn (local)

- Task 1 `snapshot.get`
- Task 2 truncated snapshot fetch + panel label
- Task 3 product soft-limit truncate
- Task 4 explicit play device register
- Task 5 DNS-SD codec + NativeMdnsPeerDiscovery
- Task 6 this evidence paragraph
