import 'dart:convert';

/// Web-safe fallback: runs encoding in a microtask without dart:isolate.
Future<String> encodeDraftsJsonAsync(
  Map<String, dynamic> envelope, {
  bool forceIsolate = false,
}) =>
    Future<String>.microtask(() => jsonEncode(envelope));
