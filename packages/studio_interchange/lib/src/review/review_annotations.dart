/// Frame-accurate review annotations with JSON and Markdown round-trips.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

import '../formats/canonical_json.dart';
import '../model/time.dart';
import '../model/warning.dart';
import 'value_codec.dart';

/// Document schema written by [ReviewAnnotationStore.exportJson].
const String reviewAnnotationSchema = 'studio.review_annotations.v1';

enum ReviewAnnotationStatus { open, resolved }

final _sha256Hex = RegExp(r'^[0-9a-fA-F]{64}$');
final _frameRatePattern =
    RegExp(r'^(\d+)\s*/\s*(\d+)(?:\s+(DF|NDF|df|ndf))?$');

/// One timecode-anchored review note.
final class ReviewAnnotation {
  ReviewAnnotation({
    required this.id,
    required this.time,
    required this.frameRate,
    required this.author,
    required this.body,
    this.status = ReviewAnnotationStatus.open,
    List<String> attachmentHashes = const [],
    this.createdAt,
    this.updatedAt,
  }) : attachmentHashes = List.unmodifiable(attachmentHashes);

  final String id;
  final InterchangeTime time;
  final FrameRate frameRate;
  final String author;
  final ReviewAnnotationStatus status;
  final String body;
  final List<String> attachmentHashes;
  final String? createdAt;
  final String? updatedAt;

  /// 0-based frame index of [time] in [frameRate].
  int get frameNumber => time.toFrames(frameRate);

  /// SMPTE timecode of [frameNumber] using [frameRate].
  String get timecode => frameRate.formatTimecode(frameNumber);

  ReviewAnnotation copyWith({
    String? id,
    InterchangeTime? time,
    FrameRate? frameRate,
    String? author,
    ReviewAnnotationStatus? status,
    String? body,
    List<String>? attachmentHashes,
    String? createdAt,
    String? updatedAt,
    bool clearCreatedAt = false,
    bool clearUpdatedAt = false,
  }) {
    return ReviewAnnotation(
      id: id ?? this.id,
      time: time ?? this.time,
      frameRate: frameRate ?? this.frameRate,
      author: author ?? this.author,
      status: status ?? this.status,
      body: body ?? this.body,
      attachmentHashes: attachmentHashes ?? this.attachmentHashes,
      createdAt: clearCreatedAt ? null : (createdAt ?? this.createdAt),
      updatedAt: clearUpdatedAt ? null : (updatedAt ?? this.updatedAt),
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'time': time.toFcpxml(),
        'frames': frameNumber,
        'timecode': timecode,
        'frameRate': frameRate.toJson(),
        'author': author,
        'status': status.name,
        'body': body,
        'attachmentHashes': List<String>.from(attachmentHashes),
        if (createdAt != null) 'createdAt': createdAt,
        if (updatedAt != null) 'updatedAt': updatedAt,
      };

  @override
  bool operator ==(Object other) =>
      other is ReviewAnnotation &&
      other.id == id &&
      other.time == time &&
      other.frameRate == frameRate &&
      other.author == author &&
      other.status == status &&
      other.body == body &&
      _listEquals(other.attachmentHashes, attachmentHashes) &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(
        id,
        time,
        frameRate,
        author,
        status,
        body,
        Object.hashAll(attachmentHashes),
        createdAt,
        updatedAt,
      );

  @override
  String toString() =>
      'ReviewAnnotation($id, $timecode, $status, $author)';
}

/// Structured import of a review-annotation document.
final class ReviewAnnotationImportResult {
  const ReviewAnnotationImportResult({
    required this.annotations,
    required this.defaultFrameRate,
    required this.warnings,
  });

  final List<ReviewAnnotation> annotations;
  final FrameRate defaultFrameRate;
  final List<InterchangeWarning> warnings;

  bool get ok => !hasErrors;
  bool get hasErrors =>
      warnings.any((warning) => warning.severity == WarningSeverity.error);
}

/// In-memory, immutable-view store of frame-accurate review notes.
final class ReviewAnnotationStore {
  ReviewAnnotationStore({
    this.defaultFrameRate = FrameRate.film24,
  });

  final FrameRate defaultFrameRate;
  final Map<String, ReviewAnnotation> _byId = {};
  int _nextSerial = 1;

  int get length => _byId.length;

  bool get isEmpty => _byId.isEmpty;

  ReviewAnnotation? get(String id) => _byId[id];

  /// Annotations sorted by timecode, then by stable id.
  List<ReviewAnnotation> list({
    ReviewAnnotationStatus? status,
    String? author,
    InterchangeTime? from,
    InterchangeTime? to,
    String? keyword,
    String? attachmentHash,
  }) {
    final needle = keyword?.trim().toLowerCase();
    final hash = attachmentHash == null
        ? null
        : normalizeAttachmentHash(attachmentHash, validate: false);
    final matches = <ReviewAnnotation>[];
    for (final annotation in _byId.values) {
      if (status != null && annotation.status != status) {
        continue;
      }
      if (author != null && annotation.author != author) {
        continue;
      }
      if (from != null && annotation.time < from) {
        continue;
      }
      if (to != null && annotation.time > to) {
        continue;
      }
      if (hash != null && !annotation.attachmentHashes.contains(hash)) {
        continue;
      }
      if (needle != null && needle.isNotEmpty) {
        final haystack = [
          annotation.id,
          annotation.author,
          annotation.body,
          annotation.timecode,
          ...annotation.attachmentHashes,
        ].join('\n').toLowerCase();
        if (!haystack.contains(needle)) {
          continue;
        }
      }
      matches.add(annotation);
    }
    matches.sort(_compareAnnotations);
    return List.unmodifiable(matches);
  }

  ReviewAnnotation add({
    String? id,
    InterchangeTime? time,
    int? frames,
    String? timecode,
    FrameRate? frameRate,
    required String author,
    ReviewAnnotationStatus status = ReviewAnnotationStatus.open,
    String body = '',
    List<String> attachmentHashes = const [],
    String? attachmentHash,
    String? createdAt,
    String? updatedAt,
  }) {
    final annotation = _build(
      id: id ?? _allocateId(),
      time: time,
      frames: frames,
      timecode: timecode,
      frameRate: frameRate,
      author: author,
      status: status,
      body: body,
      attachmentHashes: attachmentHashes,
      attachmentHash: attachmentHash,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
    if (_byId.containsKey(annotation.id)) {
      throw ArgumentError('annotation id already exists: ${annotation.id}');
    }
    _byId[annotation.id] = annotation;
    return annotation;
  }

  ReviewAnnotation update(
    String id, {
    InterchangeTime? time,
    int? frames,
    String? timecode,
    FrameRate? frameRate,
    String? author,
    ReviewAnnotationStatus? status,
    String? body,
    List<String>? attachmentHashes,
    String? attachmentHash,
    String? createdAt,
    String? updatedAt,
    bool clearCreatedAt = false,
    bool clearUpdatedAt = false,
  }) {
    final existing = _require(id);
    final nextHashes = attachmentHashes != null || attachmentHash != null
        ? _mergeHashes(
            attachmentHashes ?? existing.attachmentHashes,
            attachmentHash,
          )
        : existing.attachmentHashes;
    final resolvedRate = frameRate ?? existing.frameRate;
    final resolvedTime = (time != null || frames != null || timecode != null)
        ? _resolveTime(
            time: time,
            frames: frames,
            timecode: timecode,
            frameRate: resolvedRate,
            fallback: existing.time,
          )
        : existing.time;
    final next = existing.copyWith(
      time: resolvedTime,
      frameRate: resolvedRate,
      author: author == null ? existing.author : requireNonEmpty(author, 'author'),
      status: status,
      body: body,
      attachmentHashes: List<String>.from(nextHashes),
      createdAt: clearCreatedAt
          ? null
          : canonicalizeTimestamp(createdAt, context: 'createdAt') ??
              existing.createdAt,
      updatedAt: clearUpdatedAt
          ? null
          : canonicalizeTimestamp(updatedAt, context: 'updatedAt') ??
              existing.updatedAt,
      clearCreatedAt: clearCreatedAt,
      clearUpdatedAt: clearUpdatedAt,
    );
    _byId[id] = next;
    return next;
  }

  ReviewAnnotation setStatus(String id, ReviewAnnotationStatus status) {
    return update(id, status: status);
  }

  ReviewAnnotation resolve(String id) =>
      setStatus(id, ReviewAnnotationStatus.resolved);

  ReviewAnnotation reopen(String id) =>
      setStatus(id, ReviewAnnotationStatus.open);

  bool remove(String id) => _byId.remove(id) != null;

  void clear() => _byId.clear();

  String exportJson() => '${canonicalJson(_documentJson())}\n';

  ReviewAnnotationImportResult importJson(
    String document, {
    bool replace = true,
  }) {
    final result = parseJson(document);
    if (result.ok) {
      _apply(result, replace: replace);
    }
    return result;
  }

  String exportMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# Studio Review Annotations')
      ..writeln()
      ..writeln('- schema: $reviewAnnotationSchema')
      ..writeln('- defaultFrameRate: ${_formatFrameRate(defaultFrameRate)}');
    for (final annotation in list()) {
      buffer
        ..writeln()
        ..writeln(
          '## [${annotation.status.name}] ${annotation.id} @ '
          '${annotation.timecode} (frame ${annotation.frameNumber})',
        )
        ..writeln()
        ..writeln('- id: ${annotation.id}')
        ..writeln('- timecode: ${annotation.timecode}')
        ..writeln('- frames: ${annotation.frameNumber}')
        ..writeln('- frameRate: ${_formatFrameRate(annotation.frameRate)}')
        ..writeln('- dropFrame: ${annotation.frameRate.dropFrame}')
        ..writeln('- status: ${annotation.status.name}')
        ..writeln('- author: ${_escapeInline(annotation.author)}');
      if (annotation.createdAt != null) {
        buffer.writeln('- createdAt: ${annotation.createdAt}');
      }
      if (annotation.updatedAt != null) {
        buffer.writeln('- updatedAt: ${annotation.updatedAt}');
      }
      if (annotation.attachmentHashes.isEmpty) {
        buffer.writeln('- attachments: (none)');
      } else {
        buffer.writeln('- attachments:');
        for (final hash in annotation.attachmentHashes) {
          buffer.writeln('  - $hash');
        }
      }
      buffer.writeln('- body: |');
      if (annotation.body.isEmpty) {
        buffer.writeln();
      } else {
        for (final line in annotation.body.split('\n')) {
          buffer.writeln('  $line');
        }
      }
    }
    return buffer.toString();
  }

  ReviewAnnotationImportResult importMarkdown(
    String document, {
    bool replace = true,
  }) {
    final result = parseMarkdown(document, fallbackFrameRate: defaultFrameRate);
    if (result.ok) {
      _apply(result, replace: replace);
    }
    return result;
  }

  static ReviewAnnotationImportResult parseJson(String document) {
    final warnings = <InterchangeWarning>[];
    try {
      final decoded = jsonDecode(document);
      if (decoded is! Map) {
        return ReviewAnnotationImportResult(
          annotations: const [],
          defaultFrameRate: FrameRate.film24,
          warnings: [
            const InterchangeWarning(
              code: InterchangeWarningCode.reviewInvalidDocument,
              severity: WarningSeverity.error,
              message: 'Review annotation document must be a JSON object.',
            ),
          ],
        );
      }
      final json = asJsonMap(decoded);
      if (json['schema'] != reviewAnnotationSchema) {
        warnings.add(
          InterchangeWarning(
            code: InterchangeWarningCode.reviewInvalidDocument,
            severity: json['schema'] == null
                ? WarningSeverity.error
                : WarningSeverity.warning,
            message: 'Unexpected review annotation schema: ${json['schema']}.',
            feature: 'schema',
          ),
        );
        if (json['schema'] == null) {
          return ReviewAnnotationImportResult(
            annotations: const [],
            defaultFrameRate: FrameRate.film24,
            warnings: List.unmodifiable(warnings),
          );
        }
      }
      final defaultRate = json['defaultFrameRate'] == null
          ? FrameRate.film24
          : FrameRate.fromJson(asJsonMap(json['defaultFrameRate']));
      final raw = json['annotations'];
      if (raw is! List) {
        warnings.add(
          const InterchangeWarning(
            code: InterchangeWarningCode.reviewInvalidDocument,
            severity: WarningSeverity.error,
            message: 'annotations must be a JSON array.',
            feature: 'annotations',
          ),
        );
        return ReviewAnnotationImportResult(
          annotations: const [],
          defaultFrameRate: defaultRate,
          warnings: List.unmodifiable(warnings),
        );
      }
      final annotations = <ReviewAnnotation>[];
      final seen = <String>{};
      for (var i = 0; i < raw.length; i++) {
        try {
          final annotation = annotationFromJson(
            asJsonMap(raw[i], context: 'annotations[$i]'),
            fallbackFrameRate: defaultRate,
          );
          if (!seen.add(annotation.id)) {
            throw FormatException('duplicate annotation id: ${annotation.id}');
          }
          annotations.add(annotation);
        } on FormatException catch (error) {
          warnings.add(
            InterchangeWarning(
              code: InterchangeWarningCode.reviewInvalidDocument,
              severity: WarningSeverity.error,
              message: error.message,
              feature: 'annotations[$i]',
            ),
          );
        } on ArgumentError catch (error) {
          warnings.add(
            InterchangeWarning(
              code: InterchangeWarningCode.reviewInvalidDocument,
              severity: WarningSeverity.error,
              message: error.message,
              feature: 'annotations[$i]',
            ),
          );
        }
      }
      annotations.sort(_compareAnnotations);
      return ReviewAnnotationImportResult(
        annotations: List.unmodifiable(annotations),
        defaultFrameRate: defaultRate,
        warnings: List.unmodifiable(warnings),
      );
    } on FormatException catch (error) {
      return ReviewAnnotationImportResult(
        annotations: const [],
        defaultFrameRate: FrameRate.film24,
        warnings: [
          InterchangeWarning(
            code: InterchangeWarningCode.reviewInvalidDocument,
            severity: WarningSeverity.error,
            message: error.message,
          ),
        ],
      );
    }
  }

  static ReviewAnnotationImportResult parseMarkdown(
    String document, {
    FrameRate fallbackFrameRate = FrameRate.film24,
  }) {
    final warnings = <InterchangeWarning>[];
    final lines = document.replaceAll('\r\n', '\n').split('\n');
    var defaultRate = fallbackFrameRate;
    var index = 0;
    // Header metadata (schema / defaultFrameRate) before the first section.
    while (index < lines.length && !lines[index].startsWith('## ')) {
      final line = lines[index].trim();
      if (line.startsWith('- schema:')) {
        final schema = line.substring('- schema:'.length).trim();
        if (schema.isNotEmpty && schema != reviewAnnotationSchema) {
          warnings.add(
            InterchangeWarning(
              code: InterchangeWarningCode.reviewInvalidDocument,
              severity: WarningSeverity.warning,
              message: 'Unexpected review annotation schema: $schema.',
              feature: 'schema',
            ),
          );
        }
      } else if (line.startsWith('- defaultFrameRate:')) {
        try {
          defaultRate = parseFrameRate(
            line.substring('- defaultFrameRate:'.length).trim(),
          );
        } on FormatException catch (error) {
          warnings.add(
            InterchangeWarning(
              code: InterchangeWarningCode.reviewInvalidDocument,
              severity: WarningSeverity.error,
              message: error.message,
              feature: 'defaultFrameRate',
            ),
          );
        }
      }
      index++;
    }
    final annotations = <ReviewAnnotation>[];
    final seen = <String>{};
    while (index < lines.length) {
      if (!lines[index].startsWith('## ')) {
        index++;
        continue;
      }
      final block = <String>[];
      index++;
      while (index < lines.length && !lines[index].startsWith('## ')) {
        block.add(lines[index]);
        index++;
      }
      try {
        final annotation = _annotationFromMarkdown(
          block,
          fallbackFrameRate: defaultRate,
        );
        if (!seen.add(annotation.id)) {
          throw FormatException('duplicate annotation id: ${annotation.id}');
        }
        annotations.add(annotation);
      } on FormatException catch (error) {
        warnings.add(
          InterchangeWarning(
            code: InterchangeWarningCode.reviewInvalidDocument,
            severity: WarningSeverity.error,
            message: error.message,
          ),
        );
      } on ArgumentError catch (error) {
        warnings.add(
          InterchangeWarning(
            code: InterchangeWarningCode.reviewInvalidDocument,
            severity: WarningSeverity.error,
            message: error.message,
          ),
        );
      }
    }
    if (annotations.isEmpty &&
        document.trim().isNotEmpty &&
        !document.contains('- id:')) {
      warnings.add(
        const InterchangeWarning(
          code: InterchangeWarningCode.reviewInvalidDocument,
          severity: WarningSeverity.error,
          message: 'Markdown document did not contain any review annotations.',
        ),
      );
    }
    annotations.sort(_compareAnnotations);
    return ReviewAnnotationImportResult(
      annotations: List.unmodifiable(annotations),
      defaultFrameRate: defaultRate,
      warnings: List.unmodifiable(warnings),
    );
  }

  static ReviewAnnotation annotationFromJson(
    Map<String, Object?> json, {
    required FrameRate fallbackFrameRate,
  }) {
    final rawRate = json['frameRate'];
    final frameRate = rawRate == null
        ? fallbackFrameRate
        : FrameRate.fromJson(asJsonMap(rawRate, context: 'frameRate'));
    final rawHashes = json['attachmentHashes'] ?? json['attachmentHash'];
    final hashes = <String>[];
    if (rawHashes is List) {
      for (final item in rawHashes) {
        hashes.add(normalizeAttachmentHash('$item'));
      }
    } else if (rawHashes is String && rawHashes.trim().isNotEmpty) {
      hashes.add(normalizeAttachmentHash(rawHashes));
    }
    return ReviewAnnotation(
      id: requireNonEmpty('${json['id'] ?? ''}', 'id'),
      time: _resolveTime(
        time: json['time'] is String
            ? InterchangeTime.parseFcpxml(json['time']! as String)
            : null,
        frames: json['frames'] is int ? json['frames']! as int : null,
        timecode: json['timecode'] as String?,
        frameRate: frameRate,
      ),
      frameRate: frameRate,
      author: requireNonEmpty('${json['author'] ?? ''}', 'author'),
      status: _parseStatus(json['status'] as String? ?? 'open'),
      body: json['body'] as String? ?? '',
      attachmentHashes: uniqueHashes(hashes),
      createdAt: canonicalizeTimestamp(
        json['createdAt'] as String?,
        context: 'createdAt',
      ),
      updatedAt: canonicalizeTimestamp(
        json['updatedAt'] as String?,
        context: 'updatedAt',
      ),
    );
  }

  Map<String, Object?> _documentJson() => {
        'schema': reviewAnnotationSchema,
        'defaultFrameRate': defaultFrameRate.toJson(),
        'annotations': [for (final annotation in list()) annotation.toJson()],
      };

  void _apply(ReviewAnnotationImportResult result, {required bool replace}) {
    if (replace) {
      _byId.clear();
    }
    for (final annotation in result.annotations) {
      if (!replace && _byId.containsKey(annotation.id)) {
        throw ArgumentError('annotation id already exists: ${annotation.id}');
      }
      _byId[annotation.id] = annotation;
    }
  }

  ReviewAnnotation _build({
    required String id,
    InterchangeTime? time,
    int? frames,
    String? timecode,
    FrameRate? frameRate,
    required String author,
    required ReviewAnnotationStatus status,
    required String body,
    required List<String> attachmentHashes,
    String? attachmentHash,
    String? createdAt,
    String? updatedAt,
  }) {
    final resolvedRate = frameRate ?? defaultFrameRate;
    return ReviewAnnotation(
      id: requireNonEmpty(id, 'id'),
      time: _resolveTime(
        time: time,
        frames: frames,
        timecode: timecode,
        frameRate: resolvedRate,
      ),
      frameRate: resolvedRate,
      author: requireNonEmpty(author, 'author'),
      status: status,
      body: body,
      attachmentHashes: _mergeHashes(attachmentHashes, attachmentHash),
      createdAt: canonicalizeTimestamp(createdAt, context: 'createdAt'),
      updatedAt: canonicalizeTimestamp(updatedAt, context: 'updatedAt'),
    );
  }

  String _allocateId() {
    while (true) {
      final id = 'ann-$_nextSerial';
      _nextSerial++;
      if (!_byId.containsKey(id)) {
        return id;
      }
    }
  }

  ReviewAnnotation _require(String id) {
    final existing = _byId[id];
    if (existing == null) {
      throw ArgumentError('unknown annotation id: $id');
    }
    return existing;
  }
}

List<String> _mergeHashes(List<String> hashes, String? extra) {
  final merged = [for (final hash in hashes) normalizeAttachmentHash(hash)];
  if (extra != null && extra.trim().isNotEmpty) {
    merged.add(normalizeAttachmentHash(extra));
  }
  return uniqueHashes(merged);
}

List<String> uniqueHashes(List<String> hashes) {
  final seen = <String>{};
  final unique = <String>[];
  for (final hash in hashes) {
    if (seen.add(hash)) {
      unique.add(hash);
    }
  }
  return List.unmodifiable(unique);
}

String normalizeAttachmentHash(String raw, {bool validate = true}) {
  final hash = raw.trim().toLowerCase();
  if (hash.startsWith('sha256:')) {
    return normalizeAttachmentHash(hash.substring('sha256:'.length));
  }
  if (validate && !_sha256Hex.hasMatch(hash)) {
    throw ArgumentError(
      'attachment hash must be a SHA-256 hex digest (64 hex chars): $raw',
    );
  }
  return hash;
}

String _formatFrameRate(FrameRate rate) {
  final suffix = rate.dropFrame ? ' DF' : '';
  return '${rate.numerator}/${rate.denominator}$suffix';
}

FrameRate parseFrameRate(String raw) {
  final match = _frameRatePattern.firstMatch(raw.trim());
  if (match == null) {
    throw FormatException('invalid frame rate: $raw');
  }
  final dropToken = match.group(3);
  return FrameRate(
    numerator: int.parse(match.group(1)!),
    denominator: int.parse(match.group(2)!),
    dropFrame: dropToken != null && dropToken.toUpperCase() == 'DF',
  );
}

ReviewAnnotationStatus _parseStatus(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'open':
      return ReviewAnnotationStatus.open;
    case 'resolved':
      return ReviewAnnotationStatus.resolved;
    default:
      throw FormatException('invalid review annotation status: $raw');
  }
}

InterchangeTime _resolveTime({
  InterchangeTime? time,
  int? frames,
  String? timecode,
  required FrameRate frameRate,
  InterchangeTime? fallback,
}) {
  InterchangeTime? resolved = time;
  if (resolved == null && frames != null) {
    if (frames < 0) {
      throw ArgumentError('frames must be >= 0');
    }
    resolved = InterchangeTime.fromFrames(frames, frameRate);
  }
  if (resolved == null && timecode != null && timecode.trim().isNotEmpty) {
    try {
      resolved = InterchangeTime.fromFrames(
        frameRate.parseTimecode(timecode.trim()),
        frameRate,
      );
    } on FormatException catch (error) {
      throw FormatException(error.message);
    }
  }
  resolved ??= fallback;
  if (resolved == null) {
    throw ArgumentError('annotation requires time, frames, or timecode');
  }
  if (frames != null && resolved.toFrames(frameRate) != frames) {
    throw ArgumentError(
      'frames $frames does not match time ${resolved.toFcpxml()} at $frameRate',
    );
  }
  if (timecode != null && timecode.trim().isNotEmpty) {
    final parsed = frameRate.parseTimecode(timecode.trim());
    if (resolved.toFrames(frameRate) != parsed) {
      throw ArgumentError(
        'timecode $timecode does not match time ${resolved.toFcpxml()}',
      );
    }
  }
  return resolved;
}

ReviewAnnotation _annotationFromMarkdown(
  List<String> lines, {
  required FrameRate fallbackFrameRate,
}) {
  final fields = <String, String>{};
  final attachments = <String>[];
  var i = 0;
  while (i < lines.length) {
    final raw = lines[i];
    final line = raw.trimRight();
    if (line.trim().isEmpty) {
      i++;
      continue;
    }
    if (!line.startsWith('- ')) {
      i++;
      continue;
    }
    final content = line.substring(2);
    final colon = content.indexOf(':');
    if (colon <= 0) {
      i++;
      continue;
    }
    final key = content.substring(0, colon).trim();
    final value = content.substring(colon + 1).trim();
    if (key == 'attachments') {
      if (value.isNotEmpty && value != '(none)') {
        for (final part in value.split(',')) {
          final item = part.trim().replaceAll('`', '');
          if (item.isNotEmpty && item != '(none)') {
            attachments.add(item);
          }
        }
      }
      i++;
      while (i < lines.length) {
        final next = lines[i];
        if (next.startsWith('  - ')) {
          attachments.add(next.trim().substring(2).trim());
          i++;
        } else if (next.trim().isEmpty) {
          i++;
        } else {
          break;
        }
      }
      continue;
    }
    if (key == 'body') {
      final bodyLines = <String>[];
      var inline = value;
      if (inline == '|') {
        inline = '';
      }
      if (inline.isNotEmpty) {
        bodyLines.add(_unescapeInline(inline));
      }
      i++;
      while (i < lines.length) {
        final next = lines[i];
        if (next.startsWith('  ')) {
          bodyLines.add(next.substring(2));
          i++;
        } else if (next.trim().isEmpty &&
            i + 1 < lines.length &&
            lines[i + 1].startsWith('  ')) {
          bodyLines.add('');
          i++;
        } else {
          break;
        }
      }
      fields['body'] = bodyLines.join('\n').replaceFirst(RegExp(r'\n+$'), '');
      continue;
    }
    fields[key] = _unescapeInline(value);
    i++;
  }
  final id = fields['id'];
  if (id == null || id.isEmpty) {
    throw const FormatException('Markdown annotation is missing id.');
  }
  final author = fields['author'];
  if (author == null || author.isEmpty) {
    throw const FormatException('Markdown annotation is missing author.');
  }
  final frameRate = fields['frameRate'] == null
      ? fallbackFrameRate
      : parseFrameRate(fields['frameRate']!);
  final dropOverride = fields['dropFrame'];
  final resolvedRate = dropOverride == null
      ? frameRate
      : FrameRate(
          numerator: frameRate.numerator,
          denominator: frameRate.denominator,
          dropFrame: dropOverride.toLowerCase() == 'true',
        );
  return ReviewAnnotation(
    id: id,
    time: _resolveTime(
      time: fields['time'] == null
          ? null
          : InterchangeTime.parseFcpxml(fields['time']!),
      frames: fields['frames'] == null ? null : int.parse(fields['frames']!),
      timecode: fields['timecode'],
      frameRate: resolvedRate,
    ),
    frameRate: resolvedRate,
    author: author,
    status: _parseStatus(fields['status'] ?? 'open'),
    body: fields['body'] ?? '',
    attachmentHashes: uniqueHashes([
      for (final hash in attachments) normalizeAttachmentHash(hash),
    ]),
    createdAt: canonicalizeTimestamp(fields['createdAt'], context: 'createdAt'),
    updatedAt: canonicalizeTimestamp(fields['updatedAt'], context: 'updatedAt'),
  );
}

String _escapeInline(String value) =>
    value.replaceAll('\n', r'\n').replaceAll('\r', r'\r');

String _unescapeInline(String value) =>
    value.replaceAll(r'\n', '\n').replaceAll(r'\r', '\r');

int _compareAnnotations(ReviewAnnotation a, ReviewAnnotation b) {
  final byTime = a.time.compareTo(b.time);
  if (byTime != 0) {
    return byTime;
  }
  return a.id.compareTo(b.id);
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
