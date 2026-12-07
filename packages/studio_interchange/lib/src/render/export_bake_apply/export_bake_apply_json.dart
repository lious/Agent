/// Canonical JSON and argument-validation helpers for the
/// Increment 37.01 export bake apply contract.
/// Web-safe: no dart:io.
library;

/// Largest integer that is safe for dart2js (`2^53 - 1`).
const int exportBakeApplyMaxSafeInt = (1 << 53) - 1;

/// Schema id written into export-bake-apply plans (Increment 37.01).
const String exportBakeApplySchemaVersion = 'studio.exportBakeApply.v1';

/// Required terminal pad for a non-empty video bake graph.
const String exportBakeApplyVideoTerminalPad = 'vout';

/// Required terminal pad for a non-empty audio bake graph.
const String exportBakeApplyAudioTerminalPad = 'aout';

/// Stable coverage-note id when [ExportPreset.isAudioOnly] causes a
/// supplied video bake graph to be ignored (not applied).
const String exportBakeApplyAudioOnlyIgnoredVideoNote =
    'audioOnlyIgnoredVideoFilterComplex';

/// Fold `-0.0` to `0.0` and reject non-finite numbers. Doubles are
/// quantized to 8 decimal places so in-memory values match the
/// canonical JSON encoder.
double exportBakeApplyCanonicalDouble(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  if (value == 0.0) return 0.0;
  final quantized = double.parse(value.toStringAsFixed(8));
  return quantized == 0.0 ? 0.0 : quantized;
}

void exportBakeApplyRequireSafeInt(int value, String name) {
  if (value > exportBakeApplyMaxSafeInt ||
      value < -exportBakeApplyMaxSafeInt) {
    throw ArgumentError.value(
      value,
      name,
      'must be in -$exportBakeApplyMaxSafeInt..'
      '$exportBakeApplyMaxSafeInt (2^53 - 1)',
    );
  }
}

String exportBakeApplyRequireNonEmptyString(String value, String name) {
  if (value.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return value;
}

bool exportBakeApplyListEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool exportBakeApplyMapEquals(
  Map<String, Object?> a,
  Map<String, Object?> b,
) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

List<T> exportBakeApplyUnmodifiableList<T>(Iterable<T> source) =>
    List<T>.unmodifiable(List<T>.from(source));

Map<String, Object?> exportBakeApplyUnmodifiableMap(
  Map<String, Object?> source,
) =>
    Map<String, Object?>.unmodifiable(<String, Object?>{
      for (final entry in source.entries) entry.key: entry.value,
    });

String exportBakeApplyRequireJsonString(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is String) return value;
  throw ArgumentError.value(value, key, 'must be a string');
}

bool exportBakeApplyRequireJsonBool(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is bool) return value;
  throw ArgumentError.value(value, key, 'must be a bool');
}

List<Object?> exportBakeApplyRequireJsonList(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw ArgumentError.value(value, key, 'must be a list');
}

Map<String, Object?> exportBakeApplyRequireJsonMap(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, key, 'must be an object');
}

String exportBakeApplyFormatCanonicalDouble(double value) {
  final normalized = exportBakeApplyCanonicalDouble(value, 'number');
  if (normalized == normalized.roundToDouble()) {
    return normalized.toStringAsFixed(1);
  }
  var text = normalized.toStringAsFixed(8);
  while (text.contains('.') && text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) {
    text = '${text}0';
  }
  return text;
}

String exportBakeApplyEncodeCanonicalString(String value) {
  final buffer = StringBuffer('"');
  for (final unit in value.codeUnits) {
    switch (unit) {
      case 0x22:
        buffer.write(r'\"');
      case 0x5c:
        buffer.write(r'\\');
      case 0x08:
        buffer.write(r'\b');
      case 0x0c:
        buffer.write(r'\f');
      case 0x0a:
        buffer.write(r'\n');
      case 0x0d:
        buffer.write(r'\r');
      case 0x09:
        buffer.write(r'\t');
      default:
        if (unit < 0x20) {
          buffer.write('\\u${unit.toRadixString(16).padLeft(4, '0')}');
        } else {
          buffer.writeCharCode(unit);
        }
    }
  }
  buffer.write('"');
  return buffer.toString();
}

String exportBakeApplyEncodeCanonicalValue(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) {
    if (!value.isFinite) {
      return 'null';
    }
    return exportBakeApplyFormatCanonicalDouble(value);
  }
  if (value is num) {
    return exportBakeApplyFormatCanonicalDouble(value.toDouble());
  }
  if (value is String) {
    return exportBakeApplyEncodeCanonicalString(value);
  }
  if (value is List) {
    return '[${[
      for (final item in value) exportBakeApplyEncodeCanonicalValue(item),
    ].join(',')}]';
  }
  if (value is Map) {
    final entries = <String, Object?>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    final keys = entries.keys.toList()..sort();
    final parts = <String>[
      for (final key in keys)
        '${exportBakeApplyEncodeCanonicalString(key)}:'
            '${exportBakeApplyEncodeCanonicalValue(entries[key])}',
    ];
    return '{${parts.join(',')}}';
  }
  throw ArgumentError('unsupported canonical JSON type: ${value.runtimeType}');
}

String exportBakeApplyEncodeCanonicalJson(Map<String, Object?> json) =>
    exportBakeApplyEncodeCanonicalValue(json);

/// Normalize caller filter-complex text: trim edges. Whitespace-only
/// becomes empty so report_only / all-skip / unplanned stay a no-op.
String exportBakeApplyNormalizeFilterComplex(String value) => value.trim();

/// True when [graph] contains a bare `apad` stage (missing an
/// exclusive explicit `pad_dur=` or `whole_dur=`). Mirrors the
/// Phase 35/36 audio contract without re-implementing pad semantics.
bool exportBakeApplyEmitsBareApad(String graph) {
  if (graph.isEmpty) return false;
  var start = 0;
  while (true) {
    final index = graph.indexOf('apad', start);
    if (index < 0) return false;
    if (!graph.startsWith('apad=pad_dur=', index) &&
        !graph.startsWith('apad=whole_dur=', index)) {
      return true;
    }
    start = index + 4;
  }
}

/// True when [graph] contains a forbidden export-bake token that
/// Phase 36 planners already refuse to emit.
bool exportBakeApplyContainsForbiddenToken(String graph) {
  if (graph.isEmpty) return false;
  return graph.contains('stop_mode=clone') ||
      graph.contains('loudnorm') ||
      graph.contains('enable=') ||
      exportBakeApplyEmitsBareApad(graph);
}

/// True when bracket pads cannot be parsed (unbalanced brackets,
/// nested pads, or empty `[]` labels). Does not invent pad rewrites.
bool exportBakeApplyHasUnparseablePads(String graph) {
  if (graph.isEmpty) return false;
  var open = false;
  var labelLength = 0;
  for (var i = 0; i < graph.length; i++) {
    final code = graph.codeUnitAt(i);
    if (code == 0x5B) {
      // '['
      if (open) return true;
      open = true;
      labelLength = 0;
    } else if (code == 0x5D) {
      // ']'
      if (!open) return true;
      if (labelLength == 0) return true;
      open = false;
    } else if (open) {
      labelLength += 1;
    }
  }
  return open;
}

/// True when a non-empty graph ends at the required terminal pad.
bool exportBakeApplyEndsAtTerminal(String graph, String terminalPad) {
  if (graph.isEmpty) return false;
  return graph.endsWith('[$terminalPad]');
}

/// Join already-validated video/audio graphs into one filter_complex
/// body. Empty sides are omitted; never invents filter text.
String exportBakeApplyCombineFilterComplex({
  required String videoFilterComplex,
  required String audioFilterComplex,
}) {
  if (videoFilterComplex.isEmpty) return audioFilterComplex;
  if (audioFilterComplex.isEmpty) return videoFilterComplex;
  return '$videoFilterComplex;$audioFilterComplex';
}

/// Argv fragment list for a validated combined filter_complex body.
/// Empty input yields an empty list (caller must not hang
/// `-filter_complex`). Never launches FFmpeg.
List<String> exportBakeApplyFilterComplexArgv(String combinedFilterComplex) {
  if (combinedFilterComplex.isEmpty) {
    return const <String>[];
  }
  return <String>['-filter_complex', combinedFilterComplex];
}
