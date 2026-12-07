/// Canonical plan / model hash for the Increment 36.03 color
/// finisher-bake planner. Reuses the package's dart2js-safe
/// SHA-256 so the digest stays exact on dart2js (no `1 << 63`, no
/// int64 maximum literals). Web-safe: no `dart:io`.
library;

import 'dart:convert';

import '../broadcast_legalize/broadcast_legalize_hash.dart' show sha256Hex;
import '../optical/optical_json.dart';

/// Canonical plan / model hash: `sha256:` plus 64 lowercase hex
/// characters of the lexicographic canonical JSON.
String colorFinisherBakeCanonicalHash(Map<String, dynamic> json) =>
    'sha256:${sha256Hex(utf8.encode(encodeCanonicalJson(json)))}';
