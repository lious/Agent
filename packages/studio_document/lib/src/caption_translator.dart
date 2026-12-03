import 'package:studio_contracts/studio_contracts.dart';

import '../bilingual_subtitles.dart';
import 'caption_post_processor.dart';

/// Stable codes for the Increment 9.02 local caption translation contract.
/// Dart never invents a successful inference report.
abstract final class CaptionTranslateCodes {
  static const unavailable = 'CAPTION_TRANSLATE_UNAVAILABLE';
  static const invalidRequest = 'CAPTION_TRANSLATE_INVALID_REQUEST';
  static const unsupportedLanguagePair =
      'CAPTION_TRANSLATE_UNSUPPORTED_LANGUAGE_PAIR';
  static const modelMissing = 'CAPTION_TRANSLATE_MODEL_MISSING';
  static const runtimeUnavailable = 'CAPTION_TRANSLATE_RUNTIME_UNAVAILABLE';
  static const processFailed = 'CAPTION_TRANSLATE_FAILED';
  static const invalidReport = 'CAPTION_TRANSLATE_INVALID_REPORT';
  static const protectedSkip = 'CAPTION_PROTECTED_SKIP';
}

const String localCaptionTranslateSchemaVersion =
    'studio.localCaptionTranslate.v1';

const String captionTranslateUnavailableMessage =
    '当前运行环境未绑定本地字幕翻译引擎，不会伪造译文。'
    '请在桌面端通过 tools/local_translate/translate_captions.py 离线运行。';

const String captionTranslateUnavailableEngine = 'unavailable';

final _language = RegExp(r'^[A-Za-z]{2,8}(-[A-Za-z0-9]{1,8})*$');

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

int _asInt(Object? value, {int defaultValue = 0}) {
  if (value == null) return defaultValue;
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String && value.trim().isNotEmpty) {
    return int.parse(value.trim());
  }
  throw FormatException('expected an integer, got $value');
}

bool _asBool(Object? value, {bool defaultValue = false}) {
  if (value == null) return defaultValue;
  if (value is bool) return value;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'true' || normalized == '1') return true;
    if (normalized == 'false' || normalized == '0') return false;
  }
  throw FormatException('expected a boolean, got $value');
}

String _asString(Object? value, {String defaultValue = ''}) {
  if (value == null) return defaultValue;
  if (value is String) return value;
  return value.toString();
}

Set<String> _asStringSet(Object? value) {
  if (value == null) return const {};
  if (value is String) {
    return value.trim().isEmpty ? const {} : {value};
  }
  if (value is Iterable) {
    return {
      for (final item in value)
        if (item != null && item.toString().isNotEmpty) item.toString(),
    };
  }
  throw FormatException('expected a string list, got $value');
}

List<Map<String, Object?>> _asMapList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw FormatException('$field must be a list');
  }
  return [
    for (final item in value)
      if (item is Map)
        _asStringKeyed(item)
      else
        throw FormatException('$field entries must be objects, got $item'),
  ];
}

Map<String, Object?>? _asStringMap(Object? value) {
  if (value == null) return null;
  if (value is Map) return _asStringKeyed(value);
  throw FormatException('expected an object, got $value');
}

/// One caption cue handed to the local translator or returned with a translation.
final class CaptionTranslationSegment {
  CaptionTranslationSegment({
    required this.id,
    required this.startMs,
    required this.endMs,
    required this.sourceText,
    this.translatedText = '',
    this.protected = false,
    this.manuallyEdited = false,
    this.editedByUser = false,
    this.handEdited = false,
    this.locked = false,
    Set<String> manualFields = const {},
    this.words,
  }) : manualFields = Set.unmodifiable(manualFields) {
    if (id.trim().isEmpty || id.contains('\u0000')) {
      throw const StudioException(CaptionTranslateCodes.invalidRequest);
    }
    if (startMs < 0 || endMs < startMs) {
      throw const StudioException(CaptionTranslateCodes.invalidRequest);
    }
    if (sourceText.contains('\u0000') || translatedText.contains('\u0000')) {
      throw const StudioException(CaptionTranslateCodes.invalidRequest);
    }
  }

  factory CaptionTranslationSegment.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final source = _asString(
      map['sourceText'] ?? map['text'] ?? map['primaryText'],
    );
    return CaptionTranslationSegment(
      id: _asString(map['id']),
      startMs: _asInt(map['startMs']),
      endMs: _asInt(map['endMs']),
      sourceText: source,
      translatedText: _asString(map['translatedText'] ?? map['secondaryText']),
      protected: _asBool(map['protected']),
      manuallyEdited: _asBool(map['manuallyEdited']),
      editedByUser: _asBool(map['editedByUser']),
      handEdited: _asBool(map['handEdited']),
      locked: _asBool(map['locked']),
      manualFields: _asStringSet(map['manualFields']),
      words: map['words'],
    );
  }

  final String id;
  final int startMs, endMs;
  final String sourceText;
  final String translatedText;
  final bool protected, manuallyEdited, editedByUser, handEdited, locked;
  final Set<String> manualFields;

  /// Opaque word-level payload passed through to/from the Python runner.
  final Object? words;

  /// Official I-010 / 8.04 semantics: hand-edited text or timing is frozen.
  bool get isProtected {
    if (protected || manuallyEdited || editedByUser || handEdited || locked) {
      return true;
    }
    return manualFields.contains('text') ||
        manualFields.contains('timing') ||
        manualFields.contains('translatedText') ||
        manualFields.contains('secondaryText');
  }

  String get protectionReason {
    if (manualFields.contains('text')) return 'manualFields contains text';
    if (manualFields.contains('translatedText')) {
      return 'manualFields contains translatedText';
    }
    if (manualFields.contains('secondaryText')) {
      return 'manualFields contains secondaryText';
    }
    if (manualFields.contains('timing')) return 'manualFields contains timing';
    if (manuallyEdited) return 'manuallyEdited';
    if (editedByUser) return 'editedByUser';
    if (handEdited) return 'handEdited';
    if (locked) return 'locked';
    if (protected) return 'protected';
    return '';
  }

  CaptionTranslationSegment copyWith({
    String? translatedText,
    bool clearTranslatedText = false,
  }) => CaptionTranslationSegment(
    id: id,
    startMs: startMs,
    endMs: endMs,
    sourceText: sourceText,
    translatedText: clearTranslatedText
        ? ''
        : (translatedText ?? this.translatedText),
    protected: protected,
    manuallyEdited: manuallyEdited,
    editedByUser: editedByUser,
    handEdited: handEdited,
    locked: locked,
    manualFields: manualFields,
    words: words,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'startMs': startMs,
    'endMs': endMs,
    'sourceText': sourceText,
    'translatedText': translatedText,
    'manuallyEdited': manuallyEdited,
    'protected': protected,
    'editedByUser': editedByUser,
    'handEdited': handEdited,
    'locked': locked,
    'manualFields': [for (final field in manualFields) field]..sort(),
    if (words != null) 'words': words,
  };
}

/// Request handed to [LocalCaptionTranslator] or `translate_captions.py`.
final class CaptionTranslationRequest {
  CaptionTranslationRequest({
    required this.sourceLang,
    required this.targetLang,
    required List<CaptionTranslationSegment> segments,
    this.modelId = '',
    Map<String, Object?> options = const {},
  }) : segments = List.unmodifiable(segments),
       options = Map.unmodifiable(options) {
    if (!_language.hasMatch(sourceLang) || !_language.hasMatch(targetLang)) {
      throw const StudioException(CaptionTranslateCodes.invalidRequest);
    }
    if (segments.length > 10000) {
      throw const StudioException(CaptionTranslateCodes.invalidRequest);
    }
    final ids = <String>{};
    for (final segment in segments) {
      if (!ids.add(segment.id)) {
        throw const StudioException(CaptionTranslateCodes.invalidRequest);
      }
    }
  }

  factory CaptionTranslationRequest.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawSegments =
        map['segments'] ?? map['captions'] ?? map['cues'] ?? const [];
    return CaptionTranslationRequest(
      sourceLang: _asString(map['sourceLang'] ?? map['source-lang']),
      targetLang: _asString(map['targetLang'] ?? map['target-lang']),
      segments: [
        for (final item in _asMapList(rawSegments, 'segments'))
          CaptionTranslationSegment.fromJson(item),
      ],
      modelId: _asString(map['modelId']),
      options: _asStringMap(map['options']) ?? const {},
    );
  }

  final String sourceLang, targetLang;
  final List<CaptionTranslationSegment> segments;
  final String modelId;
  final Map<String, Object?> options;

  Map<String, Object?> toJson() => {
    'sourceLang': sourceLang,
    'targetLang': targetLang,
    'segments': [for (final segment in segments) segment.toJson()],
    if (modelId.isNotEmpty) 'modelId': modelId,
    if (options.isNotEmpty) 'options': options,
  };
}

/// Runner JSON aligned with `tools/local_translate/translate_captions.py`.
final class CaptionTranslationResult {
  CaptionTranslationResult({
    required this.ok,
    required this.performsModelInference,
    required this.modelId,
    required this.sourceLang,
    required this.targetLang,
    required List<CaptionTranslationSegment> segments,
    this.engine = '',
    this.elapsedMs = 0,
    this.errorCode = '',
    this.message = '',
    this.schemaVersion = localCaptionTranslateSchemaVersion,
  }) : segments = List.unmodifiable(segments) {
    _validate();
  }

  factory CaptionTranslationResult.unavailable({
    String sourceLang = '',
    String targetLang = '',
    List<CaptionTranslationSegment> segments = const [],
    String code = CaptionTranslateCodes.unavailable,
    String message = captionTranslateUnavailableMessage,
    String engine = captionTranslateUnavailableEngine,
  }) => CaptionTranslationResult(
    ok: false,
    performsModelInference: false,
    engine: engine,
    modelId: '',
    sourceLang: sourceLang,
    targetLang: targetLang,
    elapsedMs: 0,
    segments: [
      for (final segment in segments)
        segment.copyWith(clearTranslatedText: true),
    ],
    errorCode: code,
    message: message,
  );

  factory CaptionTranslationResult.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final error = _asStringMap(map['error']);
    final errorCode = _asString(map['errorCode'] ?? error?['code']);
    final message = _asString(map['message'] ?? error?['message']);
    try {
      return CaptionTranslationResult(
        ok: _asBool(map['ok']),
        performsModelInference: _asBool(map['performsModelInference']),
        engine: _asString(map['engine'] ?? map['engineId']),
        modelId: _asString(map['modelId']),
        sourceLang: _asString(map['sourceLang'] ?? map['source-lang']),
        targetLang: _asString(map['targetLang'] ?? map['target-lang']),
        elapsedMs: _asInt(map['elapsedMs']),
        segments: [
          for (final item in _asMapList(map['segments'], 'segments'))
            CaptionTranslationSegment.fromJson(item),
        ],
        errorCode: errorCode,
        message: message,
        schemaVersion: _asString(
          map['schemaVersion'],
          defaultValue: localCaptionTranslateSchemaVersion,
        ),
      );
    } on FormatException catch (error) {
      throw StudioException(CaptionTranslateCodes.invalidReport, error.message);
    } on StudioException {
      rethrow;
    }
  }

  final bool ok;
  final bool performsModelInference;
  final String engine;
  final String modelId;
  final String sourceLang, targetLang;
  final int elapsedMs;
  final List<CaptionTranslationSegment> segments;
  final String errorCode;
  final String message;
  final String schemaVersion;

  void _validate() {
    if (schemaVersion != localCaptionTranslateSchemaVersion) {
      throw FormatException('Unsupported schemaVersion: $schemaVersion');
    }
    if (elapsedMs < 0) {
      throw const FormatException('elapsedMs must be >= 0');
    }
    if (ok) {
      if (!_language.hasMatch(sourceLang) || !_language.hasMatch(targetLang)) {
        throw const FormatException(
          'successful results require valid sourceLang and targetLang',
        );
      }
      if (performsModelInference && modelId.trim().isEmpty) {
        throw const FormatException(
          'A result must not claim model inference without modelId',
        );
      }
      if (performsModelInference && engine.trim().isEmpty) {
        throw const FormatException(
          'A result must not claim model inference without engine',
        );
      }
      if (errorCode.isNotEmpty) {
        throw FormatException(
          'successful results must not carry errorCode=$errorCode',
        );
      }
    } else {
      if (performsModelInference) {
        throw const FormatException(
          'Failed results must not claim model inference',
        );
      }
      if (errorCode.trim().isEmpty) {
        throw const FormatException('failed results require errorCode');
      }
      for (final segment in segments) {
        if (segment.translatedText.trim().isNotEmpty) {
          throw const FormatException(
            'Failed results must not invent translatedText',
          );
        }
      }
    }
  }

  Map<String, Object?> toJson() => {
    'ok': ok,
    'performsModelInference': performsModelInference,
    'engine': engine,
    'modelId': modelId,
    'sourceLang': sourceLang,
    'targetLang': targetLang,
    'elapsedMs': elapsedMs,
    'segments': [for (final segment in segments) segment.toJson()],
    'errorCode': errorCode,
    'message': message,
    'schemaVersion': schemaVersion,
  };
}

/// Platform caption-translation port. Web stays on
/// [UnavailableLocalCaptionTranslator]. Implementations must not import
/// `dart:io` or invent translations they did not produce.
abstract interface class LocalCaptionTranslator {
  bool get isAvailable;
  bool get performsModelInference;
  String get engine;
  String get capabilityNote;

  Future<CaptionTranslationResult> translate(CaptionTranslationRequest request);
}

/// Honest degradation when running on Web or when no local runner is bound.
final class UnavailableLocalCaptionTranslator
    implements LocalCaptionTranslator {
  const UnavailableLocalCaptionTranslator({
    this.reasonCode = CaptionTranslateCodes.unavailable,
    this.capabilityNote = captionTranslateUnavailableMessage,
    this.engine = captionTranslateUnavailableEngine,
  });

  final String reasonCode;

  @override
  final String capabilityNote;

  @override
  final String engine;

  @override
  bool get isAvailable => false;

  @override
  bool get performsModelInference => false;

  @override
  Future<CaptionTranslationResult> translate(
    CaptionTranslationRequest request,
  ) async => CaptionTranslationResult.unavailable(
    sourceLang: request.sourceLang,
    targetLang: request.targetLang,
    segments: request.segments,
    code: reasonCode,
    message: capabilityNote,
    engine: engine,
  );
}

/// Outcome of merging a translation result into a [BilingualSubtitleTrack].
final class CaptionTranslationMergeResult {
  CaptionTranslationMergeResult({
    required this.track,
    required this.updatedCount,
    required this.skippedProtectedCount,
    required this.unmatchedCount,
    required this.skippedEmptyCount,
    required this.unchangedCount,
    required List<ProtectedCaptionSkip> protectedSkipped,
    List<String> unmatchedIds = const [],
    List<String> skippedEmptyIds = const [],
  }) : protectedSkipped = List.unmodifiable(protectedSkipped),
       unmatchedIds = List.unmodifiable(unmatchedIds),
       skippedEmptyIds = List.unmodifiable(skippedEmptyIds);

  final BilingualSubtitleTrack track;
  final int updatedCount;
  final int skippedProtectedCount;
  final int unmatchedCount;
  final int skippedEmptyCount;
  final int unchangedCount;
  final List<ProtectedCaptionSkip> protectedSkipped;
  final List<String> unmatchedIds;
  final List<String> skippedEmptyIds;
}

/// Merges [CaptionTranslationResult] segments onto a bilingual track.
///
/// Hand-edited / protected cues keep their original secondary text and
/// timeline. Word-level timestamps on the existing cues are preserved.
final class CaptionTranslationMerger {
  const CaptionTranslationMerger();

  CaptionTranslationMergeResult merge({
    required BilingualSubtitleTrack track,
    required CaptionTranslationResult translation,
    Set<String> protectedIds = const {},
    Map<String, Set<String>> manualFieldsById = const {},
  }) {
    final byId = <String, CaptionTranslationSegment>{
      for (final segment in translation.segments) segment.id: segment,
    };
    if (byId.length != translation.segments.length) {
      throw const StudioException(CaptionTranslateCodes.invalidRequest);
    }

    final matched = <String>{};
    final protectedSkipped = <ProtectedCaptionSkip>[];
    final skippedEmptyIds = <String>[];
    var updatedCount = 0;
    var unchangedCount = 0;
    final nextCues = <BilingualSubtitleCue>[];

    for (var index = 0; index < track.cues.length; index++) {
      final cue = track.cues[index];
      final segment = byId[cue.id];
      if (segment == null) {
        unchangedCount += 1;
        nextCues.add(cue);
        continue;
      }
      matched.add(cue.id);

      final overlayFields = manualFieldsById[cue.id] ?? const <String>{};
      final protected =
          protectedIds.contains(cue.id) ||
          segment.isProtected ||
          overlayFields.contains('text') ||
          overlayFields.contains('timing') ||
          overlayFields.contains('translatedText') ||
          overlayFields.contains('secondaryText');
      if (protected) {
        final reason = segment.isProtected
            ? (segment.protectionReason.isEmpty
                  ? CaptionTranslateCodes.protectedSkip
                  : segment.protectionReason)
            : (protectedIds.contains(cue.id)
                  ? 'protectedIds'
                  : 'manualFields overlay');
        protectedSkipped.add(
          ProtectedCaptionSkip(
            id: cue.id,
            index: index,
            reason: reason,
            startMs: cue.startMs,
            endMs: cue.endMs,
            text: cue.secondaryText,
          ),
        );
        nextCues.add(cue);
        continue;
      }

      final translated = segment.translatedText.trim();
      if (!translation.ok || translated.isEmpty) {
        skippedEmptyIds.add(cue.id);
        nextCues.add(cue);
        continue;
      }

      nextCues.add(
        BilingualSubtitleCue(
          id: cue.id,
          startMs: cue.startMs,
          endMs: cue.endMs,
          primaryText: cue.primaryText,
          secondaryText: segment.translatedText,
          primaryLanguage: cue.primaryLanguage,
          secondaryLanguage: cue.secondaryLanguage,
          primaryDirection: cue.primaryDirection,
          secondaryDirection: cue.secondaryDirection,
          primaryWords: cue.primaryWords,
          secondaryWords: cue.secondaryWords,
        ),
      );
      updatedCount += 1;
    }

    final unmatchedIds = [
      for (final segment in translation.segments)
        if (!matched.contains(segment.id)) segment.id,
    ];

    return CaptionTranslationMergeResult(
      track: BilingualSubtitleTrack(
        primaryLanguage: track.primaryLanguage,
        secondaryLanguage: track.secondaryLanguage,
        cues: nextCues,
        primaryDirection: track.primaryDirection,
        secondaryDirection: track.secondaryDirection,
      ),
      updatedCount: updatedCount,
      skippedProtectedCount: protectedSkipped.length,
      unmatchedCount: unmatchedIds.length,
      skippedEmptyCount: skippedEmptyIds.length,
      unchangedCount: unchangedCount,
      protectedSkipped: protectedSkipped,
      unmatchedIds: unmatchedIds,
      skippedEmptyIds: skippedEmptyIds,
    );
  }
}
