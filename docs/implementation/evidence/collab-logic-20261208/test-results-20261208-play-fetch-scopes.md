# Test results — play scope mapping honesty + fetch-by-ref / catch-up

- Date: 2026-12-08 (Asia/Shanghai)
- Worktree: `/workspace/studio-collab-logic`
- Branch: `collab/logic-20261208`
- Toolchain: `PATH=/workspace/toolchains/flutter/bin:$PATH`, `LD_LIBRARY_PATH=/workspace/toolchains/sqlite-3.54.1`

## Verified

1. **playScopesByFingerprint in app** — Peer offer `deviceId` and play-session devices are different namespaces. Presentation host never auto-registers the paired peer as a play device/person/grant. **No trustworthy mapping invented.** Resolver wired: `PlaySession.scopesForRegisteredDevice(deviceId)` → bridge `scopesForPlayDeviceId` → PeerPanel `resolvePlayScopes` → ops map. Only when that device already exists on the open play session do confidential scopes push; otherwise public-only (explicit honesty copy on play peerStatus).

2. **Oversized / catch-up** — `play.deliver` now upserts envelope on collab sidecar ledger + `notePlayEvent` (refs + visibility.scope), flush, then push. Oversized frames carry `playEventId`. New `play.get` rechecks grant/scope. `sync.catchUp` filters play events per requester visibility. Subscribe pump fetches `play.get` for `play.event` / `play.snapshot.hint` / enum names. Sidecar `schemaVersion` stays 1; studio_store user_version untouched.

## Commands

```bash
cd packages/studio_peer_io && dart test \
  test/play_push_visibility_and_size_test.dart \
  test/play_fetch_and_catchup_test.dart \
  test/play_deliver_tls_test.dart \
  test/joiner_subscribe_push_test.dart \
  test/collab_peer_sync_ops_test.dart --reporter expanded
# passed

cd packages/studio_play && dart test \
  test/play_peer_scope_mapping_test.dart \
  test/play_ledger_and_peer_delivery_test.dart --reporter expanded
# 4 passed

cd packages/studio_collab_edit && dart test test/sync_event_log_and_ledger_test.dart
# 5 passed

cd packages/studio_editor_ui && flutter test test/collab_logic_entry_wiring_test.dart
# 16 passed

cd packages/studio_peer_ui && flutter test \
  test/peer_invite_logic_fields_test.dart \
  test/peer_fingerprint_confirm_test.dart
# 6 passed
```

## Remaining

- Product UI still does not register paired peer into play session (confidential stays unpushed until that happens by explicit play-session means).
- No Bonjour / physical dual-device / Web cross-device RTC / full-platform claim.
- Draft clips/tracks vs SQLite project document still dual.
