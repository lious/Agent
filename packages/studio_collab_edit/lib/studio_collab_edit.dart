/// XD-008 cross-device edit proposal and conflict integration.
///
/// Web-safe: this library does not import `dart:io`. It is not a CRDT, not
/// last-writer-wins, and not a real-device XD-010 qualification. Official
/// XD-008 remains planned until authorized ledger advancement. SQLite
/// `user_version` stays 9; proposals are not stored in an `edit_proposals`
/// table.
library;

export 'src/codes.dart';
export 'src/collab_intent.dart';
export 'src/collab_port.dart';
export 'src/collab_session.dart';
export 'src/collab_target.dart';
export 'src/conflict_classifier.dart';
export 'src/conflict_resolution.dart';
export 'src/edit_proposal.dart';
export 'src/logical_clock.dart';
export 'src/writer_lease.dart';
export 'src/collab_ledger.dart';
export 'src/sync_event_log.dart';
