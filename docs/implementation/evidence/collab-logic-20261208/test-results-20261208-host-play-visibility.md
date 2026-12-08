# Test results — host play send, late attach, visibility/size, fingerprint confirm

- Date: 2026-12-08 (Asia/Shanghai)
- Worktree: `/workspace/studio-collab-logic`
- Branch: `collab/logic-20261208`
- Toolchain: `PATH=/workspace/toolchains/flutter/bin:$PATH`, `LD_LIBRARY_PATH=/workspace/toolchains/sqlite-3.54.1`

## Commands and results

```bash
cd packages/studio_peer_io && dart test \
  test/play_push_visibility_and_size_test.dart \
  test/play_deliver_tls_test.dart \
  test/joiner_subscribe_push_test.dart \
  test/collab_peer_sync_ops_test.dart --reporter expanded
# → All tests passed (play_push 8 + play_deliver_tls 3 + joiner 2 + sync_ops 1)

cd packages/studio_editor_ui && flutter test \
  test/collab_logic_entry_wiring_test.dart --reporter expanded
# → All tests passed (16)

cd packages/studio_peer_ui && flutter test \
  test/peer_invite_logic_fields_test.dart \
  test/peer_fingerprint_confirm_test.dart --reporter expanded
# → All tests passed (6)

cd packages/studio_play && dart test \
  test/play_ledger_and_peer_delivery_test.dart --reporter expanded
# → All tests passed (2)
```

## Gaps verified and fixed

1. **Host local play send** — Confirmed: `onPlaySendReady` called `ops.handle(hostFp, …)` while `authorizedFingerprints` was only the peer; `PEER_NOT_AUTHORIZED` before `play.deliver`. Fixed via `CollabPeerSyncOps.localHostFingerprint` (in-process host may handle; `authorizeSubscribe` still peer-only) and PeerPanel wires host identity into it at listen / sync-op refresh.

2. **Play opened before pairing** — Confirmed: `openPlayPresentation` copied `playSend` once; `_onPeerSyncBridge` did not call `attachPeerDelivery`. Fixed: shell `_syncOpenPlayDeliveryFromBridge` on bridge notify and on open; clears transport/handler when unpaired/Web; `attachPeerDelivery` now clears `deliveryHost` when blocked.

3. **Play push visibility/size** — Confirmed: full envelope broadcast to every other authorized sub; snapshot replies would also publish; oversized → `SYNC_FRAME_TOO_LARGE`. Fixed: snapshot replies stay on POST only; confidential scopes require fingerprint→scope map (unmapped ⇒ no confidential); `buildPlayPushFrame` emits refs-only `play.event` / `play.snapshot.hint` when >64 KiB (never emit oversized). **Still unfinished:** play envelopes are not on the sync log; no play fetch-by-ref; reconnect cannot replay play events from refs-only hints.

4. **Fingerprint confirm** — Confirmed: empty guide treated any 64-char typed string as confirmed; lookup UI tautology compared confirm to itself. Fixed: `peerFingerprintConfirmed(typed, expected)` requires non-empty expected match; PeerPanel onChanged + lookup gate + invite fields use it.

## Not claimed

- Real Bonjour/mDNS, physical two-device delivery, Web cross-device RTC, full-platform completion
- Play catch-up / fetch-by-ref for oversized refs-only frames
- Aligning workbench draft clips/tracks with SQLite/IndexedDB project document
