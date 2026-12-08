# Subscribe-confirmation catch-up and truncated snapshot (2026-12-08)

Branch: `collab/logic-20261208`. Base: `ace02396`. Local only; not pushed.

## Design
- §3.1 item 8: push carries a monotonic seq; the receiver records the confirmed seq.
- §3.1 item 9: catch-up on reconnect, foreground return, or sequence gap, with `sinceSeq`. Not a foreground loop.
- Opening §3: after disconnect, foreground return, or a missed message, pull by watermark.
- Performance limits: if the catch-up `sinceSeq` is earlier than the retained log, return the snapshot the requester may see. Do not pretend incremental catch-up succeeded. If the snapshot plus envelope exceeds 64 KiB, return a snapshot ref and fetch the body separately, rechecking authorization and visibility.

Subscribe admission (`PeerSyncHub.admit`) writes only `sync.subscribe.ok`. It does not replay earlier log entries. A joiner that subscribes after events were logged therefore misses them unless it catch-ups.

## Changes
- After subscribe confirmation, `PeerPanel._startCollabSubscribe` calls `onCatchUpRequested` once (`pullCatchUpGaps`). Status no longer says catch-up is reserved for reconnect. Proposals stay pending.
- `collabLiveSubscribeSequenceGap`: a missing previous live seq is treated as watermark 0. First live frame with `seq > 1` is a gap.
- `_collectCatchUpPages` copies page-level `snapshotRef` into the returned frames.
- `pullCatchUpGaps` recognizes `sync.snapshot` and `sync.snapshot.ref`, stores them, does not enqueue them as proposals. If `retainedFromSeq` is present, watermark moves to `retainedFromSeq - 1` and catch-up is requested again once so retained events after the snapshot are not dropped. The snapshot page itself is `complete: true` and does not include that tail.

## Tests
- `packages/studio_peer_ui/test/subscribe_sequence_gap_test.dart`: first frame seq 4 with no prior seq is a gap; confirmation path contains `onCatchUpRequested`; collector mentions `snapshotRef`. 4 passed. Confirmation and collector checks are source checks, not a live TLS subscribe.
- `packages/studio_editor_ui/test/collab_truncated_snapshot_catchup_test.dart`: inline snapshot stored; second catch-up from retainedFromSeq-1; snapshot ref stored; project title unchanged. 2 passed.
- Editor catch-up set including these: 24 passed.
- Analyze: pre-existing unused `_peerFingerprintOf`.

## Remaining
- No `snapshot.get` (or chunked snapshot fetch). An oversized `sync.snapshot.ref` is retained as a ref but its body is not fetched.
- Stored snapshot is not applied to the edit session or play presentation. It is not treated as a proposal.
- No peer-to-play device binding invented.
