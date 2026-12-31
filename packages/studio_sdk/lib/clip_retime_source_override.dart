/// Pure-Dart, Zone-scoped decode source-time override for PEC video clip
/// reverse and freeze (`pecReverse` / `pecFreeze`).
///
/// Zero `dart:io` imports so both desktop (`studio_sdk.dart`) and Web
/// (`wasm_program_compositor.dart`) can import it directly.
library;

import 'dart:async';

import 'package:studio_document/time.dart' show Q;

final Object _clipRetimeSourceOverrideZoneKey = Object();

/// Run [body] in a child [Zone] carrying per-clip decode source-time overrides.
///
/// Survives secondary admission creating a fresh `ProjectDocument.fromJson`
/// instance inside `previewTimelineDocumentAt`, isolates concurrent renders,
/// and automatically pops when [body] returns or throws.
T runWithClipRetimeSourceOverride<T>(
  Map<String, Q> overrides,
  T Function() body,
) {
  if (overrides.isEmpty) return body();
  final outer = Zone.current[_clipRetimeSourceOverrideZoneKey];
  final merged = <String, Q>{
    if (outer is Map<String, Q>) ...outer,
    ...overrides,
  };
  return runZoned(
    body,
    zoneValues: <Object?, Object?>{
      _clipRetimeSourceOverrideZoneKey: Map<String, Q>.unmodifiable(merged),
    },
  );
}

/// Resolve the decode source time for [clipId] inside the active [Zone],
/// falling back to [fallback] when no override is registered.
Q resolveClipRetimeSourceTime(String? clipId, Q fallback) {
  if (clipId == null) return fallback;
  final raw = Zone.current[_clipRetimeSourceOverrideZoneKey];
  if (raw is Map<String, Q>) {
    return raw[clipId] ?? fallback;
  }
  return fallback;
}
