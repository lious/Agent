import 'dart:convert';

import 'package:json_canonicalizer/json_canonicalizer.dart';

import 'src/project_schema.dart';
import 'luma_wipe.dart';
import 'time.dart';

import 'package:studio_contracts/studio_contracts.dart';

part 'project_semantics.dart';

final class ValidationIssue {
  const ValidationIssue(this.phase, this.code, this.path);
  final String phase, code, path;
  @override
  String toString() => '$phase:$code:$path';
}

enum _JsonType { any, object, array, string, integer, number, boolean, nullType, invalid }

final class _CompiledSchema {
  _CompiledSchema();

  bool? boolSchema;
  bool unsupportedRef = false;
  _CompiledSchema? refTarget;
  bool hasConst = false;
  dynamic constValue;
  List<dynamic>? enumValues;
  List<_CompiledSchema>? anyOf;
  List<_CompiledSchema>? oneOf;
  _JsonType type = _JsonType.any;
  List<String>? required;
  int? maxProperties;
  _CompiledSchema? propertyNames;
  Map<String, _CompiledSchema>? properties;
  bool disallowAdditional = false;
  int? minItems;
  int? maxItems;
  _CompiledSchema? items;
  int? minLength;
  int? maxLength;
  RegExp? pattern;
  bool isDateTime = false;
  num? minimum;
  num? maximum;
  num? exclusiveMinimum;
  num? multipleOf;
}

/// Closed, local-schema evaluator for the vocabulary used by Project 2.0.0.
/// Not a general-purpose Draft202012 implementation; no remote ref fetching.
final class DocumentValidator {
  factory DocumentValidator() => _sharedInstance;
  DocumentValidator._();

  static final Map<String, dynamic> _sharedSchema =
      jsonDecode(projectSchemaJson) as Map<String, dynamic>;
  static final Map<String, dynamic> _sharedDefs =
      _sharedSchema[r'$defs'] as Map<String, dynamic>;
  static final Map<String, RegExp> _regexCache = <String, RegExp>{};
  static final RegExp _u64Pattern = RegExp(r'^[0-9]+$');
  static final RegExp _dateTimeTzPattern = RegExp(
    r'(Z|[+-][0-9]{2}:[0-9]{2})$',
  );
  static final _CompiledSchema _compiledRoot = _compileRoot();
  static final DocumentValidator _sharedInstance = DocumentValidator._();

  static RegExp _regexp(String pattern) =>
      _regexCache.putIfAbsent(pattern, () => RegExp(pattern));

  static _CompiledSchema _compileRoot() {
    final defs = <String, _CompiledSchema>{};
    for (final name in _sharedDefs.keys) {
      defs[name] = _CompiledSchema();
    }
    _CompiledSchema compileNode(dynamic raw, [_CompiledSchema? target]) {
      final node = target ?? _CompiledSchema();
      if (raw is bool) {
        node.boolSchema = raw;
        return node;
      }
      final s = raw as Map;
      final ref = s[r'$ref'];
      if (ref != null) {
        final refStr = ref as String;
        if (!refStr.startsWith(r'#/$defs/')) {
          node.unsupportedRef = true;
        } else {
          node.refTarget = defs[refStr.substring(8)];
        }
        return node;
      }
      if (s.containsKey('const')) {
        node.hasConst = true;
        node.constValue = s['const'];
      }
      if (s['enum'] is List) {
        node.enumValues = s['enum'] as List;
      }
      if (s['anyOf'] is List) {
        node.anyOf = [
          for (final x in s['anyOf'] as List) compileNode(x),
        ];
      }
      if (s['oneOf'] is List) {
        node.oneOf = [
          for (final x in s['oneOf'] as List) compileNode(x),
        ];
      }
      node.type = switch (s['type']) {
        null => _JsonType.any,
        'object' => _JsonType.object,
        'array' => _JsonType.array,
        'string' => _JsonType.string,
        'integer' => _JsonType.integer,
        'number' => _JsonType.number,
        'boolean' => _JsonType.boolean,
        'null' => _JsonType.nullType,
        _ => _JsonType.invalid,
      };
      if (s['required'] is List) {
        node.required = (s['required'] as List).cast<String>();
      }
      node.maxProperties = s['maxProperties'] as int?;
      if (s['propertyNames'] != null) {
        node.propertyNames = compileNode(s['propertyNames']);
      }
      if (s['properties'] is Map) {
        final rawProps = s['properties'] as Map;
        node.properties = {
          for (final e in rawProps.entries)
            e.key as String: compileNode(e.value),
        };
      }
      node.disallowAdditional = s['additionalProperties'] == false;
      node.minItems = s['minItems'] as int?;
      node.maxItems = s['maxItems'] as int?;
      if (s['items'] != null) {
        node.items = compileNode(s['items']);
      }
      node.minLength = s['minLength'] as int?;
      node.maxLength = s['maxLength'] as int?;
      if (s['pattern'] != null) {
        node.pattern = _regexp(s['pattern'] as String);
      }
      node.isDateTime = s['format'] == 'date-time';
      node.minimum = s['minimum'] as num?;
      node.maximum = s['maximum'] as num?;
      node.exclusiveMinimum = s['exclusiveMinimum'] as num?;
      node.multipleOf = s['multipleOf'] as num?;
      return node;
    }

    for (final e in _sharedDefs.entries) {
      compileNode(e.value, defs[e.key]);
    }
    return compileNode(_sharedSchema);
  }

  static bool _jsonEqual(dynamic a, dynamic b) {
    if (a is Map || a is List || b is Map || b is List) {
      return canonicalize(a) == canonicalize(b);
    }
    return a == b;
  }

  static String _formatPath(List<Object> stack, [String? extra]) {
    if (stack.isEmpty && extra == null) return '';
    final buf = StringBuffer();
    for (final seg in stack) {
      buf.write('/');
      if (seg is String) {
        if (seg.contains('~') || seg.contains('/')) {
          buf.write(seg.replaceAll('~', '~0').replaceAll('/', '~1'));
        } else {
          buf.write(seg);
        }
      } else {
        buf.write(seg);
      }
    }
    if (extra != null) {
      buf.write('/');
      buf.write(extra);
    }
    return buf.toString();
  }

  List<ValidationIssue> validate(Map<String, dynamic> document) {
    var count = 0;
    ValidationIssue? invalid;
    void preflight(dynamic x, int depth) {
      if (invalid != null) return;
      if (depth > 64 || ++count > 1000000) {
        invalid = const ValidationIssue('structural', 'DOCUMENT_LIMIT', '');
        return;
      }
      if (x is Map) {
        for (final e in x.entries) {
          if (e.key is! String) {
            invalid = const ValidationIssue('structural', 'INVALID_JSON', '');
            return;
          }
          preflight(e.value, depth + 1);
          if (invalid != null) return;
        }
      } else if (x is List) {
        for (final v in x) {
          preflight(v, depth + 1);
          if (invalid != null) return;
        }
      } else if (!(x == null ||
          x is String ||
          x is bool ||
          (x is num && x.isFinite))) {
        invalid = const ValidationIssue('structural', 'INVALID_JSON', '');
      }
    }

    preflight(document, 0);
    if (invalid != null) return [invalid!];
    final structural = <ValidationIssue>[];
    final pathStack = <Object>[];
    _checkInto(_compiledRoot, document, pathStack, structural);
    if (structural.isNotEmpty) return structural;
    final issues = <ValidationIssue>[];
    void issue(String code, String path) =>
        issues.add(ValidationIssue('semantic', code, path));
    // Enumerate declared entities, NEVER recursively interpret opaque extension,
    // provider parameter or source-reference objects as entity definitions.
    final ids = <String>{document['projectId'] as String};
    void entity(Map value, String path) {
      if (!ids.add(value['id'] as String)) issue('DUPLICATE_ID', path);
    }

    for (final name in _entityTables) {
      for (final value in document[name] as List) {
        entity(value as Map, '/$name');
      }
    }
    for (final sequence in document['sequences']) {
      for (final track in sequence['tracks']) {
        entity(track as Map, '/sequences/tracks');
        for (final item in track['items']) {
          entity(item as Map, '/sequences/tracks/items');
        }
      }
    }
    for (final asset in document['assets']) {
      for (final stream in asset['streams']) {
        entity(stream as Map, '/assets/streams');
      }
    }
    for (final effect in document['effects']) {
      for (final key in effect['keyframes']) {
        entity(key as Map, '/effects/keyframes');
      }
    }
    for (final image in document['imageDocuments']) {
      for (final layer in image['layers']) {
        entity(layer as Map, '/imageDocuments/layers');
      }
    }

    final timePath = <Object>[];
    void checkTimesAndU64(dynamic x) {
      if (x is Map) {
        if (x.length == 2 &&
            x.containsKey('n') &&
            x.containsKey('d') &&
            x['n'] is String) {
          try {
            Q.fromJson(
              x is Map<String, dynamic> ? x : Map<String, dynamic>.from(x),
            );
          } on StudioException catch (e) {
            issue(e.code, _formatPath(timePath));
          }
        }
        for (final e in x.entries) {
          final k = e.key;
          final v = e.value;
          if ((k == 'revision' || k == 'version') &&
              v is String &&
              _u64Pattern.hasMatch(v) &&
              BigInt.parse(v) > maxI64) {
            issue('TIME_OVERFLOW', _formatPath(timePath, k as String));
          }
          if (k != 'extensions' && k != 'parameters') {
            timePath.add(k as Object);
            checkTimesAndU64(v);
            timePath.removeLast();
          }
        }
      } else if (x is List) {
        for (var i = 0; i < x.length; i++) {
          timePath.add(i);
          checkTimesAndU64(x[i]);
          timePath.removeLast();
        }
      }
    }

    // Extensions are opaque data: never interpret an extension's n/d or ID.
    for (final e in document.entries) {
      final k = e.key;
      final v = e.value;
      if ((k == 'revision' || k == 'version') &&
          v is String &&
          _u64Pattern.hasMatch(v) &&
          BigInt.parse(v) > maxI64) {
        issue('TIME_OVERFLOW', '/$k');
      }
      if (k != 'extensions') {
        timePath.add(k);
        checkTimesAndU64(v);
        timePath.removeLast();
      }
    }

    final sequences = document['sequences'] as List;
    final buses = {for (final b in document['audioBuses'] as List) b['id']: b};
    if (!sequences.any((s) => s['id'] == document['rootSequenceId'])) {
      issue('REF_NOT_FOUND', '/rootSequenceId');
    }
    // Project graphs are not JSON nesting: a valid bounded document can have
    // thousands of routes. Avoid host-stack recursion on untrusted project data.
    final visited = <String>{};
    for (final root in buses.keys.cast<String>()) {
      if (visited.contains(root)) continue;
      final path = <String>{};
      String? current = root;
      while (current != null) {
        if (path.contains(current)) {
          issue('REFERENCE_CYCLE', '/audioBuses/$current');
          break;
        }
        if (visited.contains(current)) break;
        path.add(current);
        final bus = buses[current];
        if (bus == null) {
          issue('REF_NOT_FOUND', '/audioBuses/$current');
          break;
        }
        current = bus['outputBusId'] as String?;
      }
      visited.addAll(path);
    }
    for (var si = 0; si < sequences.length; si++) {
      final s = sequences[si];
      final sp = '/sequences/$si';
      if (!buses.containsKey(s['masterBusId'])) {
        issue('REF_NOT_FOUND', '$sp/masterBusId');
      }
      final order = <int>{};
      var maxEnd = Q.of(0);
      try {
        if (Q.fromJson(s['canvas']['pixelAspect']) <= Q.of(0)) {
          issue('INVALID_RANGE', '$sp/canvas/pixelAspect');
        }
        final fps = FrameRate(
          s['frameRate']['n'] as int,
          s['frameRate']['d'] as int,
        );
        for (final t in s['tracks']) {
          if (t['sequenceId'] != s['id']) {
            issue('PARENT_MISMATCH', '$sp/tracks');
          }
          if (!order.add(t['order'] as int)) {
            issue('DUPLICATE_ORDER', '$sp/tracks');
          }
          if (t['busId'] != null && !buses.containsKey(t['busId'])) {
            issue('REF_NOT_FOUND', '$sp/tracks/busId');
          }
          if (t['kind'] == 'caption' && (t['items'] as List).isNotEmpty) {
            issue('CAPTION_TRACK_ITEMS', '$sp/tracks');
          }
          var previous = Q.of(0);
          for (final item in t['items']) {
            if (item['trackId'] != t['id']) {
              issue('PARENT_MISMATCH', '$sp/tracks/items');
            }
            final r = item['timelineRange'];
            final range = TimeRange(
              Q.fromJson(r['start']),
              Q.fromJson(r['duration']),
            );
            if (range.start < Q.of(0)) {
              issue('INVALID_RANGE', '$sp/tracks/items');
            }
            if (range.start < previous) issue('COLLISION', '$sp/tracks/items');
            if (range.start > previous) {
              issue('IMPLICIT_GAP', '$sp/tracks/items');
            }
            if (t['kind'] == 'video' &&
                (fps.quantize(range.start, Rounding.tiesToEven) !=
                        range.start ||
                    fps.quantize(range.end, Rounding.tiesToEven) !=
                        range.end)) {
              issue('OFF_FRAME_GRID', '$sp/tracks/items');
            }
            if (t['kind'] == 'audio' &&
                (Q(
                          sampleIndex(range.start, 48000, Rounding.tiesToEven),
                          BigInt.from(48000),
                        ) !=
                        range.start ||
                    Q(
                          sampleIndex(range.end, 48000, Rounding.tiesToEven),
                          BigInt.from(48000),
                        ) !=
                        range.end)) {
              issue('OFF_SAMPLE_GRID', '$sp/tracks/items');
            }
            previous = range.end;
            if (range.end > maxEnd) maxEnd = range.end;
          }
        }
        for (final c in document['captions'] as List) {
          if ((s['tracks'] as List).any((t) => t['id'] == c['trackId'])) {
            final r = c['timelineRange'];
            final end = Q.fromJson(r['start']) + Q.fromJson(r['duration']);
            if (end > maxEnd) maxEnd = end;
          }
        }
        if (Q.fromJson(s['duration']) != maxEnd) {
          issue('DURATION_MISMATCH', '$sp/duration');
        }
      } on StudioException catch (e) {
        issue(e.code, sp);
      }
    }
    if (issues.isEmpty) {
      try {
        _projectSemantics(document, issue);
      } on StudioException catch (e) {
        issue(e.code, '/');
      }
    }
    return issues;
  }

  static bool _typeMatches(_JsonType type, dynamic v) => switch (type) {
    _JsonType.any => true,
    _JsonType.object => v is Map<String, dynamic>,
    _JsonType.array => v is List,
    _JsonType.string => v is String,
    _JsonType.integer => v is num && v.isFinite && v == v.roundToDouble(),
    _JsonType.number => v is num && v.isFinite,
    _JsonType.boolean => v is bool,
    _JsonType.nullType => v == null,
    _JsonType.invalid => false,
  };

  /// Fail-fast boolean matcher for `anyOf` / `oneOf` union branches.
  /// Semantically identical to checking `_checkInto(...).isEmpty`, without
  /// allocating issue lists or path strings.
  bool _matches(_CompiledSchema s, dynamic v, int depth) {
    if (depth > 64) return false;
    final bs = s.boolSchema;
    if (bs != null) return bs;
    if (s.unsupportedRef) return false;
    final ref = s.refTarget;
    if (ref != null) return _matches(ref, v, depth + 1);
    if (s.hasConst && !_jsonEqual(v, s.constValue)) return false;
    final enumList = s.enumValues;
    if (enumList != null && !enumList.any((x) => _jsonEqual(x, v))) {
      return false;
    }
    final anyOf = s.anyOf;
    if (anyOf != null) {
      var ok = false;
      for (final x in anyOf) {
        if (_matches(x, v, depth + 1)) {
          ok = true;
          break;
        }
      }
      if (!ok) return false;
    }
    final oneOf = s.oneOf;
    if (oneOf != null) {
      var matches = 0;
      for (final x in oneOf) {
        if (_matches(x, v, depth + 1)) {
          matches++;
          if (matches > 1) return false;
        }
      }
      if (matches != 1) return false;
    }
    if (!_typeMatches(s.type, v)) return false;
    if (v is Map<String, dynamic>) {
      final req = s.required;
      if (req != null) {
        for (final name in req) {
          if (!v.containsKey(name)) return false;
        }
      }
      final maxProps = s.maxProperties;
      if (maxProps != null && v.length > maxProps) return false;
      final propNames = s.propertyNames;
      final props = s.properties;
      final disallow = s.disallowAdditional;
      for (final e in v.entries) {
        final key = e.key;
        if (propNames != null && !_matches(propNames, key, depth + 1)) {
          return false;
        }
        final propSchema = props?[key];
        if (propSchema != null) {
          if (!_matches(propSchema, e.value, depth + 1)) return false;
        } else if (disallow) {
          return false;
        }
      }
    } else if (v is List) {
      final minItems = s.minItems;
      final maxItems = s.maxItems;
      if ((minItems != null && v.length < minItems) ||
          (maxItems != null && v.length > maxItems)) {
        return false;
      }
      final items = s.items;
      if (items != null) {
        for (var i = 0; i < v.length; i++) {
          if (!_matches(items, v[i], depth + 1)) return false;
        }
      }
    } else if (v is String) {
      final minLen = s.minLength;
      final maxLen = s.maxLength;
      if (minLen != null || maxLen != null) {
        final length = v.runes.length;
        if ((minLen != null && length < minLen) ||
            (maxLen != null && length > maxLen)) {
          return false;
        }
      }
      final pat = s.pattern;
      if (pat != null && !pat.hasMatch(v)) return false;
      if (s.isDateTime &&
          (DateTime.tryParse(v) == null || !_dateTimeTzPattern.hasMatch(v))) {
        return false;
      }
    } else if (v is num) {
      final minVal = s.minimum;
      final maxVal = s.maximum;
      final exMin = s.exclusiveMinimum;
      final multOf = s.multipleOf;
      if ((minVal != null && v < minVal) ||
          (maxVal != null && v > maxVal) ||
          (exMin != null && v <= exMin) ||
          (multOf != null && v % multOf != 0)) {
        return false;
      }
    }
    return true;
  }

  void _checkInto(
    _CompiledSchema s,
    dynamic v,
    List<Object> pathStack,
    List<ValidationIssue> issues, [
    int depth = 0,
  ]) {
    void fail(String code) =>
        issues.add(ValidationIssue('structural', code, _formatPath(pathStack)));
    if (depth > 64) {
      fail('SCHEMA_DEPTH');
      return;
    }
    final bs = s.boolSchema;
    if (bs != null) {
      if (!bs) fail('SCHEMA_FALSE');
      return;
    }
    if (s.unsupportedRef) {
      fail('UNSUPPORTED_SCHEMA_REF');
      return;
    }
    final ref = s.refTarget;
    if (ref != null) {
      _checkInto(ref, v, pathStack, issues, depth + 1);
      return;
    }
    if (s.hasConst && !_jsonEqual(v, s.constValue)) {
      fail('SCHEMA_CONST');
    }
    final enumList = s.enumValues;
    if (enumList != null && !enumList.any((x) => _jsonEqual(x, v))) {
      fail('SCHEMA_ENUM');
    }
    final anyOf = s.anyOf;
    if (anyOf != null) {
      var matched = false;
      for (final x in anyOf) {
        if (_matches(x, v, depth + 1)) {
          matched = true;
          break;
        }
      }
      if (!matched) fail('SCHEMA_UNION');
    }
    final oneOf = s.oneOf;
    if (oneOf != null) {
      var matches = 0;
      for (final x in oneOf) {
        if (_matches(x, v, depth + 1)) {
          matches++;
          if (matches > 1) break;
        }
      }
      if (matches != 1) fail('SCHEMA_UNION');
    }
    if (!_typeMatches(s.type, v)) {
      fail('SCHEMA_TYPE');
      return;
    }
    if (v is Map<String, dynamic>) {
      final req = s.required;
      if (req != null) {
        for (final name in req) {
          if (!v.containsKey(name)) {
            issues.add(
              ValidationIssue(
                'structural',
                'SCHEMA_REQUIRED',
                _formatPath(pathStack, name),
              ),
            );
          }
        }
      }
      final maxProps = s.maxProperties;
      if (maxProps != null && v.length > maxProps) {
        fail('SCHEMA_SIZE');
      }
      final propNames = s.propertyNames;
      final props = s.properties;
      final disallow = s.disallowAdditional;
      for (final e in v.entries) {
        final key = e.key;
        pathStack.add(key);
        if (propNames != null) {
          _checkInto(propNames, key, pathStack, issues, depth + 1);
        }
        final propSchema = props?[key];
        if (propSchema != null) {
          _checkInto(propSchema, e.value, pathStack, issues, depth + 1);
        } else if (disallow) {
          issues.add(
            ValidationIssue(
              'structural',
              'SCHEMA_UNKNOWN_FIELD',
              _formatPath(pathStack),
            ),
          );
        }
        pathStack.removeLast();
      }
    } else if (v is List) {
      final minItems = s.minItems;
      final maxItems = s.maxItems;
      if ((minItems != null && v.length < minItems) ||
          (maxItems != null && v.length > maxItems)) {
        fail('SCHEMA_SIZE');
      }
      final items = s.items;
      if (items != null) {
        for (var i = 0; i < v.length; i++) {
          pathStack.add(i);
          _checkInto(items, v[i], pathStack, issues, depth + 1);
          pathStack.removeLast();
        }
      }
    } else if (v is String) {
      final minLen = s.minLength;
      final maxLen = s.maxLength;
      if (minLen != null || maxLen != null) {
        final length = v.runes.length;
        if ((minLen != null && length < minLen) ||
            (maxLen != null && length > maxLen)) {
          fail('SCHEMA_SIZE');
        }
      }
      final pat = s.pattern;
      if (pat != null && !pat.hasMatch(v)) {
        fail('SCHEMA_PATTERN');
      }
      if (s.isDateTime &&
          (DateTime.tryParse(v) == null || !_dateTimeTzPattern.hasMatch(v))) {
        fail('SCHEMA_FORMAT');
      }
    } else if (v is num) {
      final minVal = s.minimum;
      final maxVal = s.maximum;
      final exMin = s.exclusiveMinimum;
      final multOf = s.multipleOf;
      if ((minVal != null && v < minVal) ||
          (maxVal != null && v > maxVal) ||
          (exMin != null && v <= exMin) ||
          (multOf != null && v % multOf != 0)) {
        fail('SCHEMA_RANGE');
      }
    }
  }
}
