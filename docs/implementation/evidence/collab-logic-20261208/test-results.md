# 逻辑测试结果

时间：2026-12-08 16:52:54 +0800（Asia/Shanghai）

## studio_collab_edit sync/ledger
00:00 +0: loading packages/studio_collab_edit/test/sync_event_log_and_ledger_test.dart
00:00 +0: push frames never inline proposal bodies and stay under 64KiB
00:00 +1: catch-up pages stay under 64KiB and paginate
00:00 +2: truncated snapshot returns ref when too large
00:00 +3: collab ledger restores proposals and sync log without store v10
00:00 +4: proposal body over 256KiB is rejected
00:00 +5: All tests passed!

## studio_peer_io invite/sync/subscribe
00:00 +0: loading packages/studio_peer_io/test/peer_invite_and_sync_test.dart
00:00 +0: packages/studio_peer_io/test/peer_invite_and_sync_test.dart: passcode cannot start without host address and cert confirm
00:00 +1: packages/studio_peer_io/test/peer_sync_stream_reader_test.dart: stream reader splits confirm and frames on newlines
00:00 +2: packages/studio_peer_io/test/peer_sync_stream_reader_test.dart: stream reader splits confirm and frames on newlines
00:00 +3: packages/studio_peer_io/test/peer_sync_stream_reader_test.dart: stream reader splits confirm and frames on newlines
00:00 +4: packages/studio_peer_io/test/peer_sync_stream_reader_test.dart: stream reader splits confirm and frames on newlines
00:00 +5: packages/studio_peer_io/test/peer_sync_stream_reader_test.dart: stream reader splits confirm and frames on newlines
00:00 +6: packages/studio_peer_io/test/peer_invite_and_sync_test.dart: sidecar collab ledger survives process-like restore
00:00 +7: packages/studio_peer_io/test/peer_sync_stream_reader_test.dart: oversized frame is rejected
00:00 +8: packages/studio_peer_io/test/peer_sync_stream_reader_test.dart: oversized frame is rejected
00:00 +9: packages/studio_peer_io/test/peer_subscribe_stream_test.dart: (setUpAll)
00:00 +9: packages/studio_peer_io/test/peer_subscribe_stream_test.dart: subscribe streams newline frames and does not close immediately
00:01 +10: packages/studio_peer_io/test/peer_subscribe_stream_test.dart: (tearDownAll)
00:01 +10: All tests passed!

## studio_play ledger/delivery
00:00 +0: loading packages/studio_play/test/play_ledger_and_peer_delivery_test.dart
00:00 +0: play session ledger restores events and snapshot
00:00 +1: peer play delivery host filters snapshot for requester path
00:00 +2: All tests passed!

## studio_editor_ui wiring
00:00 +0: loading /workspace/studio-collab-logic/packages/studio_editor_ui/test/collab_logic_entry_wiring_test.dart
00:00 +0: linux and macOS profiles enable cross-device handoff
00:00 +1: desktop shell exposes home play entries and routes to host
00:01 +2: handoff opens settings device pairing entry
00:02 +3: settings device pairing entry builds panel
00:02 +4: shell collab defaults mark memory port until rebound
00:02 +5: All tests passed!

## regression: collab conflict + peer TLS
00:00 +0: loading packages/studio_collab_edit/test/conflict_and_apply_test.dart
00:00 +0: non-overlapping caption and title proposals auto-merge in clock order
00:00 +1: non-overlapping caption upserts auto-merge by cue id and range
00:00 +2: overlapping caption ranges become an explicit conflict, not LWW
00:00 +3: same-target parameter writes conflict; different parameters auto-merge
00:00 +4: same-clip structural edits and overlapping tracks conflict
00:00 +5: AI writeback overlapping a manual caption is FIELD_LOCKED
00:00 +6: acceptLocal, acceptRemote, rebaseProposal, and manualMerge are explicit
00:00 +7: single-transaction apply undoes and redoes as one command-stack entry
00:00 +8: duplicate delivery and reconnect replay are no-ops
00:00 +9: workers cannot apply directly; a writer may apply a worker proposal
00:00 +10: apply without a writer lease parks the proposal
00:00 +11: a second device cannot steal an held writer lease
00:00 +12: non-overlapping stale writes auto-merge when the journal covers them
00:00 +13: All tests passed!
00:00 +0: loading packages/studio_peer_io/test/tls_session_test.dart
00:00 +0: (setUpAll)
00:00 +0: real mTLS two-worker same session CPU compute, heartbeat, candidate receipts, replay and reopen
00:00 +1: offline one-time confirmation, TTL, wrong fingerprint, deny unpaired/no cert/wrong scope
00:00 +2: revocation rechecks existing TLS connection and persisted replay; expired grant and clock rollback fail closed
00:00 +3: actual SQLite receipt insertion failure rolls back nested dispatch/outbox/binding and safe retry
00:00 +4: trusted CA is insufficient: exact server pin, TLS validation and no certificate bypass; unreachable explicit
00:00 +5: one heavy slot per authenticated device; expiry redispatch fences old results and source/hash checks reject forgery
00:01 +6: two actual native child processes compute via authenticated HTTPS in one persisted session; same host only
00:05 +7: closed result schema, payload bounds and lost-claim replay cannot extend a lease
00:05 +8: authenticated network endpoints are fenced by local-owner takeover; new boot retries without resetting authority
00:05 +9: real TLS hash-whitelisted chunk resume survives receiver reopen, final hash and duplicate commit
00:05 +10: real TLS blob rejects missing consent, bad chunk/hash/conflicts and revoked replays; final outbox failure rolls back object
00:05 +11: (tearDownAll)
00:05 +11: All tests passed!
