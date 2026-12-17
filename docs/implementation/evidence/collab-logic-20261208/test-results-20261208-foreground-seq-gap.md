# Foreground resume and subscribe sequence-gap catch-up (2026-12-08)

Branch: `collab/logic-20261208`. Base: `7efe3635`. Local only; not pushed.

## Design
`design.md` §3.1 item 9: catch-up is requested on reconnect, on return to foreground, or when a sequence gap is found. It is not a foreground polling loop.

## Changes
- `StudioDesktopShellAppState` observes app lifecycle. On `AppLifecycleState.resumed`, if the peer bridge and `controllers.collab.catchUpFromPeer` are live, it calls `requestGapCatchUp` → `pullCatchUpGaps` once. No timer. Paused/hidden do not catch up. Queued proposals stay in `remoteInbox`; `pullCatchUpGaps` does not call `ingestRemote`.
- Subscribe pump (`PeerPanel._pumpSubscribe`) compares the top-level sync-log `seq` (not `refs.seq`, which can be the play envelope seq). A jump `seq > last + 1` calls the same `onCatchUpRequested` path before handling the frame. Play frames are not treated as proposals.
- Live handled frames report that sync seq through `onConfirmedSyncSeq`. `noteConfirmedSyncSeq` advances `lastCatchUpSeq` only when the seq is contiguous (`last + 1`), so a later live frame cannot skip a play body that catch-up has not fetched. Proposal inbox dedupes by `proposalId`.
- Demo `main.dart` forwards `PeerPanel.onConfirmedSyncSeq` to the editor bridge.

## Tests
- `packages/studio_editor_ui/test/collab_foreground_catchup_test.dart`: resume calls catch-up once; paused does not; queued proposal remains unapplied. Against HEAD `7efe3635` shell (observer removed), the resume expectation failed (`catchUps` 0). With the fix: 2 passed.
- `packages/studio_peer_ui/test/subscribe_sequence_gap_test.dart`: gap predicate, and source check that the pump calls `onCatchUpRequested` after the gap check. 2 passed. This is not a TLS subscribe integration test.
- Regression: editor catch-up + wiring + foreground, 22 passed. peer_ui, 8 passed. peer_io play fetch/visibility/TLS, 16 passed. play scope mapping, 2 passed.
- `dart analyze` on changed libs and `apps/studio_demo/lib/main.dart`: one pre-existing warning, unused `_peerFingerprintOf` in `studio_peer_ui.dart`.

## Remaining
- No trustworthy pairing-to-play-device binding; confidential play stays unpushed when unmapped.
- Sequence-gap detection is covered by predicate + source wiring, not an end-to-end subscribe stream that drops a frame.
- Visibility filtering can look like a seq gap and cause one extra catch-up; catch-up remains visibility-filtered and idempotent via the watermark when contiguous.
