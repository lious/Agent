/// App-layer binding of collab to a real ProjectCommandPort + optional ledger.
/// Web-safe: no dart:io. Desktop/Web hosts inject workspace or browser ports.
library;

import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_editor_ui/creation_drafts.dart';

/// Result of binding collab for the draft the user just opened.
final class CollabSessionBinding {
  const CollabSessionBinding({
    required this.port,
    this.ledger,
    this.ledgerPersisted = false,
  });

  /// Must be WorkspaceProjectCommandPort / BrowserProjectCommandPort (or
  /// ProjectCommandCollabPort wrapping one). Not a hub MemoryProjectCommandPort.
  final CollabProjectPort port;
  final CollabLedger? ledger;
  final bool ledgerPersisted;
}

/// Opens/selects the durable project for [draft] and returns the collab binding.
typedef CollabSessionBinder = Future<CollabSessionBinding> Function(
  CreationDraft draft,
);
