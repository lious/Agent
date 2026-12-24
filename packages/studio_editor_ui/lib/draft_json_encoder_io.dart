import 'dart:convert';
import 'dart:isolate';

/// Estimates whether a draft envelope is large enough to justify Isolate.run.
bool _isLargeDraftEnvelope(Map<String, dynamic> envelope) {
  final drafts = envelope['drafts'];
  if (drafts is! List) return false;
  if (drafts.length >= 8) return true;
  var totalClips = 0;
  for (final d in drafts) {
    if (d is Map) {
      final proj = d['project'];
      if (proj is Map) {
        final clips = proj['clips'];
        if (clips is List) totalClips += clips.length;
      }
    }
  }
  return totalClips >= 50;
}

/// Off-UI-isolate JSON encoder for large draft envelopes (R1 §3.2 #4).
/// Small envelopes encode in-microtask to avoid isolate spawn overhead and
/// stay compatible with FakeAsync widget test zones.
Future<String> encodeDraftsJsonAsync(
  Map<String, dynamic> envelope, {
  bool forceIsolate = false,
}) {
  if (forceIsolate || _isLargeDraftEnvelope(envelope)) {
    return Isolate.run(() => jsonEncode(envelope));
  }
  return Future<String>.microtask(() => jsonEncode(envelope));
}
