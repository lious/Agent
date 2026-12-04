/// Canonical plan / model hash for the Increment 27.03 kelvin
/// white-balance apply planner. Reuses the package's dart2js-safe
/// SHA-256 so the digest stays exact on dart2js (no `1 << 63`, no
/// int64 maximum literals). Web-safe: no `dart:io`.
library;

import 'dart:convert';

import '../broadcast_legalize/broadcast_legalize_hash.dart' show sha256Hex;
import '../optical/optical_json.dart';

/// Canonical plan / model hash: `sha256:` plus 64 lowercase hex
/// characters of the lexicographic canonical JSON.
String whiteBalanceCanonicalHash(Map<String, dynamic> json) =>
    'sha256:${sha256Hex(utf8.encode(encodeCanonicalJson(json)))}';
