import 'package:studio_contracts/studio_contracts.dart';

/// Codec for an independent play session sidecar document.
/// Does not touch studio_store user_version.
final class PlaySessionLedgerDocument {
  PlaySessionLedgerDocument({
    required this.sessionId,
    required this.mode,
    required this.events,
    required this.snapshot,
    this.schemaVersion = 1,
  }) {
    requireId(sessionId);
  }

  final int schemaVersion;
  final String sessionId;
  final String mode;
  final List<Map<String, Object?>> events;
  final Map<String, Object?> snapshot;

  Map<String, Object?> toJson() => {
        'schemaVersion': schemaVersion,
        'sessionId': sessionId,
        'mode': mode,
        'events': events,
        'snapshot': snapshot,
      };

  static PlaySessionLedgerDocument fromJson(Map<String, Object?> json) =>
      PlaySessionLedgerDocument(
        schemaVersion: json['schemaVersion'] as int? ?? 1,
        sessionId: json['sessionId'] as String,
        mode: json['mode'] as String? ?? 'crew',
        events: [
          for (final e in (json['events'] as List? ?? const []))
            Map<String, Object?>.from(e as Map),
        ],
        snapshot: Map<String, Object?>.from(json['snapshot'] as Map? ?? const {}),
      );
}

/// Throttled in-memory writer that prepares sidecar payloads.
final class PlaySessionLedger {
  PlaySessionLedger({
    required this.sessionId,
    required this.mode,
    this.flushEveryEvents = 20,
    this.flushInterval = const Duration(seconds: 5),
    Future<void> Function(PlaySessionLedgerDocument doc)? onFlush,
  }) : _onFlush = onFlush;

  final String sessionId;
  final String mode;
  final int flushEveryEvents;
  final Duration flushInterval;
  final Future<void> Function(PlaySessionLedgerDocument doc)? _onFlush;

  final List<Map<String, Object?>> _events = [];
  Map<String, Object?> _snapshot = {};
  DateTime? _lastFlush;
  bool _dirty = false;

  void appendEvent(Map<String, Object?> event) {
    _events.add(Map<String, Object?>.from(event));
    _dirty = true;
  }

  void setSnapshot(Map<String, Object?> snapshot) {
    _snapshot = Map<String, Object?>.from(snapshot);
    _dirty = true;
  }

  PlaySessionLedgerDocument document() => PlaySessionLedgerDocument(
        sessionId: sessionId,
        mode: mode,
        events: [for (final e in _events) Map<String, Object?>.from(e)],
        snapshot: Map<String, Object?>.from(_snapshot),
      );

  Future<void> flushIfNeeded({bool force = false, DateTime? now}) async {
    if (!_dirty || _onFlush == null) return;
    final clock = now ?? DateTime.now().toUtc();
    final due = force ||
        _events.length % flushEveryEvents == 0 ||
        _lastFlush == null ||
        clock.difference(_lastFlush!) >= flushInterval;
    if (!due && !force) return;
    // Always allow force; for non-force also flush when batch boundary hit.
    if (!force &&
        _events.isNotEmpty &&
        _events.length % flushEveryEvents != 0 &&
        _lastFlush != null &&
        clock.difference(_lastFlush!) < flushInterval) {
      return;
    }
    await _onFlush!(document());
    _dirty = false;
    _lastFlush = clock;
  }

  void restore(PlaySessionLedgerDocument doc) {
    _events
      ..clear()
      ..addAll(doc.events);
    _snapshot = Map<String, Object?>.from(doc.snapshot);
    _dirty = false;
  }
}
