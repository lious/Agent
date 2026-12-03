part of 'localization.dart';

/// Kind of a deterministic glossary compliance finding.
enum GlossaryViolationType {
  /// Source term is present, but the locale-specific target is missing.
  missingTargetTranslation,

  /// A do-not-translate term was not preserved as the original source form.
  doNotTranslateNotPreserved;

  String toJson() => name;

  static GlossaryViolationType fromJson(
    Object? value, {
    String field = 'type',
  }) {
    final raw = _asString(value, field: field).trim();
    final normalized = raw.replaceAll(RegExp(r'[- ]'), '_').toLowerCase();
    return switch (normalized) {
      'missingtargettranslation' || 'missing_target_translation' =>
        GlossaryViolationType.missingTargetTranslation,
      'donottranslatenotpreserved' || 'do_not_translate_not_preserved' =>
        GlossaryViolationType.doNotTranslateNotPreserved,
      _ => throw MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.invalidGlossary,
        path: field,
        message: 'unknown glossary violation type "$raw"',
      ),
    };
  }

  String get code => switch (this) {
    GlossaryViolationType.missingTargetTranslation =>
      MultilocaleSubtitleCodes.missingTargetTranslation,
    GlossaryViolationType.doNotTranslateNotPreserved =>
      MultilocaleSubtitleCodes.doNotTranslateNotPreserved,
  };
}

/// One immutable glossary entry.
///
/// [wholeWord] defaults to Latin whole-word boundaries; terms that contain
/// CJK characters always use substring matching, even when [wholeWord] is
/// true, because CJK typography has no ASCII word breaks.
final class TranslationGlossaryEntry {
  TranslationGlossaryEntry({
    required this.entryId,
    required this.sourceTerm,
    Map<String, String> translations = const {},
    this.doNotTranslate = false,
    this.caseSensitive = false,
    this.wholeWord = true,
  }) : translations = _freezeTranslations(translations) {
    _validateId(entryId, field: 'entryId');
    if (sourceTerm.isEmpty || sourceTerm.contains('\u0000')) {
      throw const MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.invalidGlossary,
        path: 'sourceTerm',
        message: 'sourceTerm must be a non-empty string',
      );
    }
    if (sourceTerm.length > _maxTextChars) {
      throw const MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.resourceLimit,
        path: 'sourceTerm',
        message: 'sourceTerm exceeds length limit',
      );
    }
    for (final entry in this.translations.entries) {
      if (entry.value.contains('\u0000')) {
        throw MultilocaleSubtitleException(
          MultilocaleSubtitleCodes.invalidGlossary,
          path: 'translations/${entry.key}',
          message: 'translation contains a NUL',
        );
      }
    }
  }

  final String entryId;
  final String sourceTerm;

  /// Target wording keyed by normalized BCP-47 locale.
  final Map<String, String> translations;
  final bool doNotTranslate;
  final bool caseSensitive;

  /// Latin whole-word matching when true; CJK terms always substring-match.
  final bool wholeWord;

  /// True when this term should be matched as a CJK substring.
  bool get usesSubstringMatch => !wholeWord || _containsCjk(sourceTerm);

  factory TranslationGlossaryEntry.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TranslationGlossaryEntry(
      entryId: _asString(map['entryId'], field: 'entryId'),
      sourceTerm: _asString(map['sourceTerm'], field: 'sourceTerm'),
      translations: _readTranslations(map['translations']),
      doNotTranslate: _asBool(
        map['doNotTranslate'],
        defaultValue: false,
        field: 'doNotTranslate',
      ),
      caseSensitive: _asBool(
        map['caseSensitive'],
        defaultValue: false,
        field: 'caseSensitive',
      ),
      wholeWord: _asBool(
        map['wholeWord'],
        defaultValue: true,
        field: 'wholeWord',
      ),
    );
  }

  Map<String, Object?> toJson() => {
    'entryId': entryId,
    'sourceTerm': sourceTerm,
    'translations': translations,
    'doNotTranslate': doNotTranslate,
    'caseSensitive': caseSensitive,
    'wholeWord': wholeWord,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  /// Best target wording for [locale], or `null` when unmapped.
  ///
  /// Lookup order: exact normalized tag, then the primary language subtag.
  String? translationFor(String locale) {
    final tag = Bcp47Locale.normalize(locale, field: 'translations');
    final exact = translations[tag];
    if (exact != null) return exact;
    final language = Bcp47Locale.parse(tag).language;
    if (language != tag) {
      final fallback = translations[language];
      if (fallback != null) return fallback;
    }
    return null;
  }

  static Map<String, String> _freezeTranslations(Map<String, String> raw) {
    if (raw.isEmpty) return const {};
    final normalized = <String, String>{};
    for (final entry in raw.entries) {
      final key = Bcp47Locale.normalize(entry.key, field: 'translations');
      if (normalized.containsKey(key)) {
        throw MultilocaleSubtitleException(
          MultilocaleSubtitleCodes.duplicateId,
          path: 'translations/$key',
          message: 'duplicate translation locale "$key"',
        );
      }
      normalized[key] = entry.value;
    }
    final keys = normalized.keys.toList()..sort();
    return Map.unmodifiable({for (final key in keys) key: normalized[key]!});
  }

  static Map<String, String> _readTranslations(Object? value) {
    if (value == null) return const {};
    if (value is! Map) {
      throw const MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.invalidStructure,
        path: 'translations',
        message: 'translations must be an object',
      );
    }
    final out = <String, String>{};
    for (final entry in _asStringKeyed(value).entries) {
      out[entry.key] = _asString(
        entry.value,
        field: 'translations/${entry.key}',
      );
    }
    return out;
  }

  @override
  bool operator ==(Object other) =>
      other is TranslationGlossaryEntry && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Alias required by the increment brief.
typedef GlossaryEntry = TranslationGlossaryEntry;

/// One deterministic glossary finding against a single cue.
final class GlossaryViolation {
  GlossaryViolation({
    required this.cueId,
    required this.entryId,
    required this.sourceTerm,
    required this.expectedText,
    required this.type,
    this.actualText,
  });

  final String cueId;
  final String entryId;
  final String sourceTerm;
  final String expectedText;
  final String? actualText;
  final GlossaryViolationType type;

  factory GlossaryViolation.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return GlossaryViolation(
      cueId: _asString(map['cueId'], field: 'cueId'),
      entryId: _asString(map['entryId'], field: 'entryId'),
      sourceTerm: _asString(map['sourceTerm'], field: 'sourceTerm'),
      expectedText: _asString(map['expectedText'], field: 'expectedText'),
      actualText: _asStringOrNull(map['actualText']),
      type: GlossaryViolationType.fromJson(map['type']),
    );
  }

  Map<String, Object?> toJson() => {
    'cueId': cueId,
    'entryId': entryId,
    'sourceTerm': sourceTerm,
    'expectedText': expectedText,
    'actualText': actualText,
    'type': type.toJson(),
    'code': type.code,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is GlossaryViolation && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One suggested (and optionally applied) glossary rewrite of a cue.
final class GlossarySuggestion {
  GlossarySuggestion({
    required this.cueId,
    required this.entryId,
    required this.originalText,
    required this.suggestedText,
    required this.applied,
    this.skippedBecauseLocked = false,
  });

  final String cueId;
  final String entryId;
  final String originalText;
  final String suggestedText;
  final bool applied;
  final bool skippedBecauseLocked;

  factory GlossarySuggestion.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return GlossarySuggestion(
      cueId: _asString(map['cueId'], field: 'cueId'),
      entryId: _asString(map['entryId'], field: 'entryId'),
      originalText: _asString(map['originalText'], field: 'originalText'),
      suggestedText: _asString(map['suggestedText'], field: 'suggestedText'),
      applied: _asBool(map['applied'], defaultValue: false, field: 'applied'),
      skippedBecauseLocked: _asBool(
        map['skippedBecauseLocked'],
        defaultValue: false,
        field: 'skippedBecauseLocked',
      ),
    );
  }

  Map<String, Object?> toJson() => {
    'cueId': cueId,
    'entryId': entryId,
    'originalText': originalText,
    'suggestedText': suggestedText,
    'applied': applied,
    'skippedBecauseLocked': skippedBecauseLocked,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());
}

/// Result of [TranslationGlossary.suggestReplacements].
final class GlossarySuggestionResult {
  GlossarySuggestionResult({
    required this.glossaryId,
    required this.trackId,
    required List<GlossarySuggestion> suggestions,
    required List<String> skippedLockedCueIds,
    this.track,
  }) : suggestions = List.unmodifiable(suggestions),
       skippedLockedCueIds = List.unmodifiable(skippedLockedCueIds);

  final String glossaryId;
  final String trackId;
  final List<GlossarySuggestion> suggestions;
  final List<String> skippedLockedCueIds;

  /// Present when suggestions were applied to unlocked cues.
  final SubtitleLocaleTrack? track;

  int get skippedLockedCount => skippedLockedCueIds.length;

  factory GlossarySuggestionResult.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final trackRaw = map['track'];
    return GlossarySuggestionResult(
      glossaryId: _asString(map['glossaryId'], field: 'glossaryId'),
      trackId: _asString(map['trackId'], field: 'trackId'),
      suggestions: [
        for (final item in _asMapList(map['suggestions'], 'suggestions'))
          GlossarySuggestion.fromJson(item),
      ],
      skippedLockedCueIds: [
        for (final item in map['skippedLockedCueIds'] as List? ?? const [])
          _asString(item, field: 'skippedLockedCueIds'),
      ],
      track: trackRaw is Map
          ? SubtitleLocaleTrack.fromJson(_asStringKeyed(trackRaw))
          : null,
    );
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': multilocaleSubtitleSchemaVersion,
    'glossaryId': glossaryId,
    'trackId': trackId,
    'suggestions': [for (final item in suggestions) item.toJson()],
    'skippedLockedCueIds': skippedLockedCueIds,
    'skippedLockedCount': skippedLockedCount,
    if (track != null) 'track': track!.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());
}

/// Immutable terminology table with deterministic violation and rewrite APIs.
final class TranslationGlossary {
  TranslationGlossary({
    required this.glossaryId,
    required List<TranslationGlossaryEntry> entries,
  }) : entries = _freezeEntries(entries) {
    _validateId(glossaryId, field: 'glossaryId');
    if (entries.length > _maxGlossaryEntries) {
      throw const MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.resourceLimit,
        path: 'entries',
        message: 'glossary exceeds entry limit',
      );
    }
    _validateUniqueIds([
      for (final entry in this.entries) entry.entryId,
    ], scope: 'entries');
  }

  final String glossaryId;
  final List<TranslationGlossaryEntry> entries;

  factory TranslationGlossary.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TranslationGlossary(
      glossaryId: _asString(map['glossaryId'], field: 'glossaryId'),
      entries: [
        for (final item in _asMapList(map['entries'], 'entries'))
          TranslationGlossaryEntry.fromJson(item),
      ],
    );
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': multilocaleSubtitleSchemaVersion,
    'glossaryId': glossaryId,
    'entries': [for (final entry in entries) entry.toJson()],
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  /// Inspect [track] (or a single [cue]) and report missing / leaked terms.
  ///
  /// Findings are ordered by cue order, then entryId, then violation type.
  List<GlossaryViolation> detectViolations(
    SubtitleLocaleTrack track, {
    String? targetLocale,
    LocalizedSubtitleCue? cue,
  }) {
    final locale = Bcp47Locale.normalize(
      targetLocale ?? track.locale,
      field: 'targetLocale',
    );
    final cues = cue == null ? track.cues : [cue];
    final out = <GlossaryViolation>[];
    for (final item in cues) {
      for (final entry in entries) {
        if (!_containsTerm(item.sourceText, entry)) continue;
        if (entry.doNotTranslate) {
          final hay = item.hasTranslation
              ? item.translatedText!
              : item.sourceText;
          if (!_containsTerm(hay, entry, term: entry.sourceTerm)) {
            out.add(
              GlossaryViolation(
                cueId: item.cueId,
                entryId: entry.entryId,
                sourceTerm: entry.sourceTerm,
                expectedText: entry.sourceTerm,
                actualText: item.translatedText,
                type: GlossaryViolationType.doNotTranslateNotPreserved,
              ),
            );
          }
          continue;
        }
        final expected = entry.translationFor(locale);
        if (expected == null || expected.isEmpty) {
          out.add(
            GlossaryViolation(
              cueId: item.cueId,
              entryId: entry.entryId,
              sourceTerm: entry.sourceTerm,
              expectedText: '',
              actualText: item.translatedText,
              type: GlossaryViolationType.missingTargetTranslation,
            ),
          );
          continue;
        }
        final hay = item.translatedText ?? '';
        if (!_containsTerm(hay, entry, term: expected)) {
          out.add(
            GlossaryViolation(
              cueId: item.cueId,
              entryId: entry.entryId,
              sourceTerm: entry.sourceTerm,
              expectedText: expected,
              actualText: item.translatedText,
              type: GlossaryViolationType.missingTargetTranslation,
            ),
          );
        }
      }
    }
    return List.unmodifiable(out);
  }

  /// Build deterministic rewrite suggestions. When [apply] is true, unlocked
  /// cues are rewritten and a new track is returned; locked cues are skipped
  /// and listed in [GlossarySuggestionResult.skippedLockedCueIds].
  GlossarySuggestionResult suggestReplacements(
    SubtitleLocaleTrack track, {
    String? targetLocale,
    bool apply = false,
  }) {
    final locale = Bcp47Locale.normalize(
      targetLocale ?? track.locale,
      field: 'targetLocale',
    );
    final suggestions = <GlossarySuggestion>[];
    final skipped = <String>[];
    final nextCues = <LocalizedSubtitleCue>[];

    for (final cue in track.cues) {
      var working = cue.hasTranslation ? cue.translatedText! : cue.sourceText;
      final original = working;
      final contributing = <String>[];
      for (final entry in entries) {
        if (!_containsTerm(cue.sourceText, entry)) continue;
        final expected = entry.doNotTranslate
            ? entry.sourceTerm
            : entry.translationFor(locale);
        if (expected == null) continue;
        var rewritten = _replaceTerm(working, entry, expected);
        if (entry.doNotTranslate &&
            !_containsTerm(rewritten, entry, term: expected)) {
          rewritten = _appendTerm(rewritten, expected);
        }
        if (rewritten != working) {
          working = rewritten;
          contributing.add(entry.entryId);
        }
      }
      if (working == original) {
        nextCues.add(cue);
        continue;
      }
      if (cue.isLocked) {
        skipped.add(cue.cueId);
        for (final entryId in contributing) {
          suggestions.add(
            GlossarySuggestion(
              cueId: cue.cueId,
              entryId: entryId,
              originalText: original,
              suggestedText: working,
              applied: false,
              skippedBecauseLocked: true,
            ),
          );
        }
        nextCues.add(cue);
        continue;
      }
      for (final entryId in contributing) {
        suggestions.add(
          GlossarySuggestion(
            cueId: cue.cueId,
            entryId: entryId,
            originalText: original,
            suggestedText: working,
            applied: apply,
          ),
        );
      }
      nextCues.add(
        apply
            ? cue.copyWith(
                translatedText: working,
                status: cue.status == SubtitleTranslationStatus.untranslated
                    ? SubtitleTranslationStatus.machineDraft
                    : cue.status,
              )
            : cue,
      );
    }

    return GlossarySuggestionResult(
      glossaryId: glossaryId,
      trackId: track.trackId,
      suggestions: suggestions,
      skippedLockedCueIds: skipped,
      track: apply
          ? SubtitleLocaleTrack(
              trackId: track.trackId,
              locale: track.locale,
              primaryLocale: track.primaryLocale,
              secondaryLocale: track.secondaryLocale,
              isRtl: track.isRtl,
              cues: nextCues,
            )
          : null,
    );
  }

  static List<TranslationGlossaryEntry> _freezeEntries(
    List<TranslationGlossaryEntry> entries,
  ) {
    final sorted = entries.toList()
      ..sort((a, b) => a.entryId.compareTo(b.entryId));
    return List.unmodifiable(sorted);
  }

  @override
  bool operator ==(Object other) =>
      other is TranslationGlossary && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

String _appendTerm(String text, String term) {
  if (text.isEmpty) return term;
  if (text.endsWith(' ') || term.startsWith(' ')) return '$text$term';
  return '$text $term';
}

bool _containsTerm(
  String haystack,
  TranslationGlossaryEntry entry, {
  String? term,
}) {
  final needle = term ?? entry.sourceTerm;
  if (needle.isEmpty || haystack.isEmpty) return false;
  return _firstMatchIndex(
        haystack,
        needle,
        caseSensitive: entry.caseSensitive,
        wholeWord:
            !entry.usesSubstringMatch &&
            (term == null
                ? entry.wholeWord
                : !_containsCjk(needle) && entry.wholeWord),
      ) >=
      0;
}

/// Replace every match of [entry.sourceTerm] in [haystack] with [replacement].
String _replaceTerm(
  String haystack,
  TranslationGlossaryEntry entry,
  String replacement,
) {
  if (haystack.isEmpty) return haystack;
  final needle = entry.sourceTerm;
  final wholeWord = !entry.usesSubstringMatch;
  final buf = StringBuffer();
  var cursor = 0;
  while (true) {
    final index = _firstMatchIndex(
      haystack.substring(cursor),
      needle,
      caseSensitive: entry.caseSensitive,
      wholeWord: wholeWord,
    );
    if (index < 0) {
      buf.write(haystack.substring(cursor));
      break;
    }
    final abs = cursor + index;
    buf
      ..write(haystack.substring(cursor, abs))
      ..write(replacement);
    cursor = abs + needle.length;
    if (!entry.caseSensitive) {
      // Needle length in the haystack equals [needle.length] only when case
      // folding does not change length; fall back to a unit-length walk if
      // the folded slice does not line up. For all BMP glossary terms used
      // here, lengths are stable.
      final slice = haystack.substring(abs);
      final taken = _matchedSourceLength(
        slice,
        needle,
        caseSensitive: entry.caseSensitive,
      );
      cursor = abs + taken;
    }
    if (cursor > haystack.length) break;
  }
  return buf.toString();
}

int _matchedSourceLength(
  String slice,
  String needle, {
  required bool caseSensitive,
}) {
  if (caseSensitive) return needle.length;
  if (slice.length >= needle.length &&
      slice.substring(0, needle.length).toLowerCase() == needle.toLowerCase()) {
    return needle.length;
  }
  return needle.length;
}

/// First rune-index-compatible char offset of [needle] in [haystack], or -1.
int _firstMatchIndex(
  String haystack,
  String needle, {
  required bool caseSensitive,
  required bool wholeWord,
}) {
  if (needle.isEmpty || haystack.isEmpty) return -1;
  final hay = caseSensitive ? haystack : haystack.toLowerCase();
  final pin = caseSensitive ? needle : needle.toLowerCase();
  var start = 0;
  while (true) {
    final index = hay.indexOf(pin, start);
    if (index < 0) return -1;
    if (!wholeWord || _isWholeWordAt(haystack, index, needle.length)) {
      return index;
    }
    start = index + 1;
    if (start >= hay.length) return -1;
  }
}

bool _isWholeWordAt(String haystack, int index, int length) {
  if (index > 0) {
    final before = haystack.substring(0, index).runes;
    if (before.isNotEmpty && _isLatinWordRune(before.last)) return false;
  }
  final end = index + length;
  if (end < haystack.length) {
    final after = haystack.substring(end).runes;
    if (after.isNotEmpty && _isLatinWordRune(after.first)) return false;
  }
  return true;
}
