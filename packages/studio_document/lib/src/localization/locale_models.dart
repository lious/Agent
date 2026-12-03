part of 'localization.dart';

/// Script / writing-system family inferred from a BCP-47 tag.
enum LocaleScriptFamily {
  latin,
  cjk,
  rtl,
  other;

  String toJson() => name;

  static LocaleScriptFamily fromJson(Object? value, {String field = 'family'}) {
    final raw = _asString(value, field: field).trim().toLowerCase();
    return switch (raw) {
      'latin' => LocaleScriptFamily.latin,
      'cjk' => LocaleScriptFamily.cjk,
      'rtl' => LocaleScriptFamily.rtl,
      'other' => LocaleScriptFamily.other,
      _ => throw MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.invalidLocale,
        path: field,
        message: 'unknown script family "$raw"',
      ),
    };
  }
}

/// Translation workflow state of a single [LocalizedSubtitleCue].
enum SubtitleTranslationStatus {
  untranslated,
  machineDraft,
  reviewed,
  locked;

  bool get isLocked => this == SubtitleTranslationStatus.locked;

  String toJson() => name;

  static SubtitleTranslationStatus fromJson(
    Object? value, {
    String field = 'status',
  }) {
    final raw = _asString(value, field: field).trim();
    final normalized = raw.replaceAll(RegExp(r'[- ]'), '_').toLowerCase();
    return switch (normalized) {
      'untranslated' => SubtitleTranslationStatus.untranslated,
      'machinedraft' ||
      'machine_draft' => SubtitleTranslationStatus.machineDraft,
      'reviewed' => SubtitleTranslationStatus.reviewed,
      'locked' => SubtitleTranslationStatus.locked,
      _ => throw MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.invalidStatus,
        path: field,
        message: 'unknown status "$raw"',
      ),
    };
  }
}

/// Parsed, normalized BCP-47 locale with script-family and RTL inference.
final class Bcp47Locale {
  Bcp47Locale._({
    required this.tag,
    required this.language,
    required this.script,
    required this.region,
    required this.family,
    required this.defaultRtl,
  });

  /// Normalize and validate [raw], throwing on a structurally illegal tag.
  factory Bcp47Locale.parse(String raw, {String field = 'locale'}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || !_bcp47Pattern.hasMatch(trimmed)) {
      throw MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.invalidLocale,
        path: field,
        message: 'invalid BCP-47 locale "$raw"',
      );
    }
    final parts = trimmed.split('-');
    final language = parts.first.toLowerCase();
    String? script;
    String? region;
    final rest = <String>[];
    for (var i = 1; i < parts.length; i++) {
      final part = parts[i];
      if (script == null &&
          part.length == 4 &&
          RegExp(r'^[A-Za-z]{4}$').hasMatch(part)) {
        script = '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}';
        continue;
      }
      if (region == null &&
          ((part.length == 2 && RegExp(r'^[A-Za-z]{2}$').hasMatch(part)) ||
              (part.length == 3 && RegExp(r'^[0-9]{3}$').hasMatch(part)))) {
        region = part.length == 2 ? part.toUpperCase() : part;
        continue;
      }
      rest.add(part);
    }
    final tag = [language, ?script, ?region, ...rest].join('-');
    final family = _familyFor(language: language, script: script);
    final defaultRtl =
        family == LocaleScriptFamily.rtl || _rtlLanguages.contains(language);
    return Bcp47Locale._(
      tag: tag,
      language: language,
      script: script,
      region: region,
      family: family,
      defaultRtl: defaultRtl,
    );
  }

  /// Canonical BCP-47 tag (language lower, script title, region upper).
  final String tag;
  final String language;
  final String? script;
  final String? region;
  final LocaleScriptFamily family;
  final bool defaultRtl;

  static const _rtlLanguages = {
    'ar',
    'he',
    'fa',
    'ur',
    'yi',
    'ps',
    'ug',
    'sd',
    'ckb',
    'dv',
    'ku',
  };

  static const _cjkLanguages = {'zh', 'ja', 'ko', 'yue', 'wuu', 'nan'};

  static const _cjkScripts = {
    'Hans',
    'Hant',
    'Jpan',
    'Kore',
    'Hani',
    'Hang',
    'Hrkt',
    'Kana',
    'Hira',
  };

  static const _rtlScripts = {'Arab', 'Hebr', 'Thaa', 'Syrc', 'Nkoo'};

  static LocaleScriptFamily _familyFor({
    required String language,
    required String? script,
  }) {
    if (script != null) {
      if (_cjkScripts.contains(script)) return LocaleScriptFamily.cjk;
      if (_rtlScripts.contains(script)) return LocaleScriptFamily.rtl;
      if (script == 'Latn') return LocaleScriptFamily.latin;
    }
    if (_rtlLanguages.contains(language)) return LocaleScriptFamily.rtl;
    if (_cjkLanguages.contains(language)) return LocaleScriptFamily.cjk;
    if (language == 'und') return LocaleScriptFamily.other;
    return LocaleScriptFamily.latin;
  }

  /// Canonical form of a valid tag, or throw.
  static String normalize(String raw, {String field = 'locale'}) =>
      Bcp47Locale.parse(raw, field: field).tag;

  static bool isValid(String raw) =>
      raw.trim().isNotEmpty && _bcp47Pattern.hasMatch(raw.trim());

  Map<String, Object?> toJson() => {
    'tag': tag,
    'language': language,
    if (script != null) 'script': script,
    if (region != null) 'region': region,
    'family': family.toJson(),
    'defaultRtl': defaultRtl,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is Bcp47Locale && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;

  @override
  String toString() => 'Bcp47Locale($tag)';
}

/// One immutable cue on a [SubtitleLocaleTrack].
///
/// Timing may be reversed or zero so [LocaleTimingComplianceAuditor] can
/// report those defects; there is no numeric upper bound (use `int?` at
/// call sites that need an open-ended interval).
final class LocalizedSubtitleCue {
  LocalizedSubtitleCue({
    required this.cueId,
    required this.startMs,
    required this.endMs,
    required this.sourceText,
    this.translatedText,
    this.status = SubtitleTranslationStatus.untranslated,
  }) {
    _validateId(cueId, field: 'cueId');
    _validateNonNegative(startMs, field: 'startMs');
    // endMs is allowed to be <= startMs so auditors can flag 逆序 / 零时长.
    _validateText(sourceText, field: 'sourceText');
    final translated = translatedText;
    if (translated != null) {
      _validateText(translated, field: 'translatedText');
    }
  }

  final String cueId;
  final int startMs;
  final int endMs;
  final String sourceText;
  final String? translatedText;
  final SubtitleTranslationStatus status;

  /// Duration in milliseconds; may be zero or negative when timing is invalid.
  int get durationMs => endMs - startMs;

  bool get hasPositiveDuration => endMs > startMs;

  bool get isLocked => status.isLocked;

  bool get hasTranslation {
    final text = translatedText;
    return text != null && text.isNotEmpty;
  }

  /// On-screen text: non-empty translation, otherwise [sourceText].
  String get displayText => hasTranslation ? translatedText! : sourceText;

  factory LocalizedSubtitleCue.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return LocalizedSubtitleCue(
      cueId: _asString(map['cueId'], field: 'cueId'),
      startMs: _asInt(map['startMs'], field: 'startMs'),
      endMs: _asInt(map['endMs'], field: 'endMs'),
      sourceText: _asString(map['sourceText'], field: 'sourceText'),
      translatedText: _asStringOrNull(map['translatedText']),
      status: map['status'] == null
          ? SubtitleTranslationStatus.untranslated
          : SubtitleTranslationStatus.fromJson(map['status']),
    );
  }

  Map<String, Object?> toJson() => {
    'cueId': cueId,
    'startMs': startMs,
    'endMs': endMs,
    'sourceText': sourceText,
    'translatedText': translatedText,
    'status': status.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  /// Immutable update. Text or timing mutations of a [locked] cue throw
  /// unless [status] first unlocks the cue in the same call.
  LocalizedSubtitleCue copyWith({
    int? startMs,
    int? endMs,
    String? sourceText,
    String? translatedText,
    bool clearTranslatedText = false,
    SubtitleTranslationStatus? status,
  }) {
    final nextStatus = status ?? this.status;
    final textChanging =
        sourceText != null || translatedText != null || clearTranslatedText;
    final timeChanging = startMs != null || endMs != null;
    if (isLocked && (textChanging || timeChanging) && nextStatus.isLocked) {
      throw const MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.cueLocked,
        path: 'status',
        message: 'locked cues cannot be mutated without unlocking',
      );
    }
    return LocalizedSubtitleCue(
      cueId: cueId,
      startMs: startMs ?? this.startMs,
      endMs: endMs ?? this.endMs,
      sourceText: sourceText ?? this.sourceText,
      translatedText: clearTranslatedText
          ? null
          : (translatedText ?? this.translatedText),
      status: nextStatus,
    );
  }

  /// Unlock the cue without changing its texts or timing.
  LocalizedSubtitleCue unlock({
    SubtitleTranslationStatus to = SubtitleTranslationStatus.reviewed,
  }) {
    if (to.isLocked) {
      throw const MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.invalidStatus,
        path: 'status',
        message: 'unlock target must not be locked',
      );
    }
    return copyWith(status: to);
  }

  @override
  bool operator ==(Object other) =>
      other is LocalizedSubtitleCue && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;

  @override
  String toString() =>
      'LocalizedSubtitleCue($cueId, $startMs-$endMs, ${status.name})';
}

/// One language-tagged subtitle track, optionally bound into a bilingual pair.
final class SubtitleLocaleTrack {
  SubtitleLocaleTrack({
    required this.trackId,
    required String locale,
    String? primaryLocale,
    String? secondaryLocale,
    bool? isRtl,
    required List<LocalizedSubtitleCue> cues,
  }) : locale = Bcp47Locale.normalize(locale, field: 'locale'),
       primaryLocale = primaryLocale == null
           ? null
           : Bcp47Locale.normalize(primaryLocale, field: 'primaryLocale'),
       secondaryLocale = secondaryLocale == null
           ? null
           : Bcp47Locale.normalize(secondaryLocale, field: 'secondaryLocale'),
       isRtl = isRtl ?? Bcp47Locale.parse(locale, field: 'locale').defaultRtl,
       cues = _freezeCues(cues) {
    _validateId(trackId, field: 'trackId');
    if (cues.length > _maxCuesPerTrack) {
      throw const MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.resourceLimit,
        path: 'cues',
        message: 'track exceeds $_maxCuesPerTrack cues',
      );
    }
    _validateUniqueIds([for (final cue in this.cues) cue.cueId], scope: 'cues');
  }

  final String trackId;

  /// Normalized BCP-47 tag of this track (e.g. `zh-Hans`, `ar-SA`).
  final String locale;
  final String? primaryLocale;
  final String? secondaryLocale;

  /// Explicit or inferred RTL writing direction for this track.
  final bool isRtl;

  /// Cues in deterministic order: [LocalizedSubtitleCue.startMs], then cueId.
  final List<LocalizedSubtitleCue> cues;

  Bcp47Locale get parsedLocale => Bcp47Locale.parse(locale);

  LocaleScriptFamily get scriptFamily => parsedLocale.family;

  bool get isBilingualBound => primaryLocale != null && secondaryLocale != null;

  bool get isPrimary => isBilingualBound && primaryLocale == locale;

  bool get isSecondary => isBilingualBound && secondaryLocale == locale;

  factory SubtitleLocaleTrack.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return SubtitleLocaleTrack(
      trackId: _asString(map['trackId'], field: 'trackId'),
      locale: _asString(map['locale'], field: 'locale'),
      primaryLocale: _asStringOrNull(map['primaryLocale']),
      secondaryLocale: _asStringOrNull(map['secondaryLocale']),
      isRtl: map.containsKey('isRtl')
          ? _asBool(map['isRtl'], defaultValue: false, field: 'isRtl')
          : null,
      cues: [
        for (final item in _asMapList(map['cues'], 'cues'))
          LocalizedSubtitleCue.fromJson(item),
      ],
    );
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': multilocaleSubtitleSchemaVersion,
    'trackId': trackId,
    'locale': locale,
    'primaryLocale': primaryLocale,
    'secondaryLocale': secondaryLocale,
    'isRtl': isRtl,
    'cues': [for (final cue in cues) cue.toJson()],
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  LocalizedSubtitleCue? cueById(String cueId) {
    for (final cue in cues) {
      if (cue.cueId == cueId) return cue;
    }
    return null;
  }

  /// Replace an existing cue. Locked cues still protect their text.
  SubtitleLocaleTrack replacingCue(LocalizedSubtitleCue next) {
    final index = cues.indexWhere((cue) => cue.cueId == next.cueId);
    if (index < 0) {
      throw MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.notFound,
        path: 'cues/${next.cueId}',
        message: 'cue "${next.cueId}" is not on track $trackId',
      );
    }
    final copy = [...cues];
    copy[index] = next;
    return SubtitleLocaleTrack(
      trackId: trackId,
      locale: locale,
      primaryLocale: primaryLocale,
      secondaryLocale: secondaryLocale,
      isRtl: isRtl,
      cues: copy,
    );
  }

  static List<LocalizedSubtitleCue> _freezeCues(
    List<LocalizedSubtitleCue> cues,
  ) {
    final sorted = cues.toList()
      ..sort((a, b) {
        final byStart = a.startMs.compareTo(b.startMs);
        return byStart != 0 ? byStart : a.cueId.compareTo(b.cueId);
      });
    return List.unmodifiable(sorted);
  }

  @override
  bool operator ==(Object other) =>
      other is SubtitleLocaleTrack && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;

  @override
  String toString() =>
      'SubtitleLocaleTrack($trackId, $locale, ${cues.length} cues)';
}
