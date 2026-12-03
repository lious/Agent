/// Ordered background media job priorities.
/// Web-safe: this library does not import the dart IO library.
library;

import 'scheduler_exceptions.dart';

/// Four-level job priority, highest to lowest.
///
/// Comparison is highest-first: a smaller [index] sorts before a larger
/// one, so [playheadDirtyPrerender] always precedes [remotePrerender].
enum MediaJobPriority implements Comparable<MediaJobPriority> {
  /// Dirty pre-render segments near the playback head.
  playheadDirtyPrerender,

  /// Proxy generation for the currently selected high-resolution clip.
  selectedHighResProxy,

  /// Background proxy generation for the rest of the project.
  projectBackgroundProxy,

  /// Pre-render work offloaded to a remote peer.
  remotePrerender;

  /// Canonical JSON / wire token (camelCase enum name).
  String get wireName => name;

  /// Whether this priority is strictly higher than [other].
  bool isHigherThan(MediaJobPriority other) => index < other.index;

  @override
  int compareTo(MediaJobPriority other) => index.compareTo(other.index);

  static MediaJobPriority fromWire(String raw) {
    for (final value in MediaJobPriority.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw BackgroundSchedulerException(
      BackgroundSchedulerErrorCode.invalidField,
      'Unknown MediaJobPriority: $raw',
    );
  }
}
