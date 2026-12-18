import 'package:studio_contracts/studio_contracts.dart';

import 'caption.dart';

/// Read-only style profile input for cross-format SRT/WebVTT/ASS capability
/// and degradation auditing prior to sidecar export.
final class CaptionStyleProfileInput {
  const CaptionStyleProfileInput({
    required this.fontFamily,
    required this.fontSize,
    this.hasOutlineOrShadow = false,
    this.hasCustomAlignment = false,
    this.hasMotionOverrides = false,
    this.hasRtlText = false,
    this.hasEmoji = false,
    this.hasMultiline = false,
    this.usesNonIntegerFrameRate = false,
    this.sampleText = '',
  });

  final String fontFamily;
  final double fontSize;
  final bool hasOutlineOrShadow;
  final bool hasCustomAlignment;
  final bool hasMotionOverrides;
  final bool hasRtlText;
  final bool hasEmoji;
  final bool hasMultiline;
  final bool usesNonIntegerFrameRate;
  final String sampleText;

  Map<String, Object?> toJson() => {
    'fontFamily': fontFamily,
    'fontSize': fontSize,
    'hasOutlineOrShadow': hasOutlineOrShadow,
    'hasCustomAlignment': hasCustomAlignment,
    'hasMotionOverrides': hasMotionOverrides,
    'hasRtlText': hasRtlText,
    'hasEmoji': hasEmoji,
    'hasMultiline': hasMultiline,
    'usesNonIntegerFrameRate': usesNonIntegerFrameRate,
    'sampleTextLength': sampleText.length,
  };
}

/// Per-format capability preservation, degradation, drop, and fail-closed
/// blocking outcome for a single sidecar format.
final class CaptionFormatSubsetAudit {
  CaptionFormatSubsetAudit({
    required this.format,
    required this.ready,
    required List<String> blockingIssues,
    required List<String> preservedCapabilities,
    required List<String> degradedCapabilities,
    required List<String> droppedCapabilities,
    required List<String> warningCodes,
    required this.losslessStylePreservation,
    this.resolvedAssFontFamily,
    this.fallbackFontUsed = false,
    List<String> requiredScripts = const [],
    List<String> missingScripts = const [],
  }) : blockingIssues = List.unmodifiable(blockingIssues),
       preservedCapabilities = List.unmodifiable(preservedCapabilities),
       degradedCapabilities = List.unmodifiable(degradedCapabilities),
       droppedCapabilities = List.unmodifiable(droppedCapabilities),
       warningCodes = List.unmodifiable(warningCodes),
       requiredScripts = List.unmodifiable(requiredScripts),
       missingScripts = List.unmodifiable(missingScripts);

  final CaptionFormat format;
  final bool ready;
  final List<String> blockingIssues;
  final List<String> preservedCapabilities;
  final List<String> degradedCapabilities;
  final List<String> droppedCapabilities;
  final List<String> warningCodes;
  final bool losslessStylePreservation;
  final String? resolvedAssFontFamily;
  final bool fallbackFontUsed;
  final List<String> requiredScripts;
  final List<String> missingScripts;

  Map<String, Object?> toJson() => {
    'format': format.name,
    'ready': ready,
    'blockingIssues': blockingIssues,
    'preservedCapabilities': preservedCapabilities,
    'degradedCapabilities': degradedCapabilities,
    'droppedCapabilities': droppedCapabilities,
    'warningCodes': warningCodes,
    'losslessStylePreservation': losslessStylePreservation,
    'resolvedAssFontFamily': resolvedAssFontFamily,
    'fallbackFontUsed': fallbackFontUsed,
    'requiredScripts': requiredScripts,
    'missingScripts': missingScripts,
  };
}

/// Deterministic cross-format style subset & degradation audit report.
///
/// This report strictly describes standalone sidecar export behavior:
/// captions are never burned into MP4 or preview frames, and arbitrary ASS
/// roundtrip is never claimed to be lossless.
final class CaptionStyleSubsetAuditReport {
  CaptionStyleSubsetAuditReport({
    required this.profile,
    required List<CaptionFormatSubsetAudit> formats,
  }) : formats = List.unmodifiable(formats);

  static const String schemaVersion = 'studio.captionStyleSubsetAudit.v1';

  String get schema => schemaVersion;
  final CaptionStyleProfileInput profile;
  final List<CaptionFormatSubsetAudit> formats;

  bool get neverBurnsInCaptions => true;
  bool get arbitraryAssLosslessClaimed => false;
  bool get verifiedOnLinuxOnly => true;

  Map<String, Object?> toJson() => {
    'schema': schema,
    'profile': profile.toJson(),
    'formats': [for (final f in formats) f.toJson()],
    'neverBurnsInCaptions': neverBurnsInCaptions,
    'arbitraryAssLosslessClaimed': arbitraryAssLosslessClaimed,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
  };
}

/// Audits cross-format SRT/WebVTT/ASS style subset preservation, degradation,
/// dropped features, and ASS font/script policy fail-closed admission without
/// mutating any track or burning captions into video or preview frames.
CaptionStyleSubsetAuditReport auditCaptionStyleSubsetCompatibility({
  required CaptionStyleProfileInput profile,
  required List<CaptionFormat> formats,
  AssFontLayoutPolicy? assFontPolicy,
}) {
  if (formats.isEmpty) {
    throw ArgumentError.value(formats, 'formats', 'must not be empty');
  }
  if (!profile.fontSize.isFinite || profile.fontSize <= 0) {
    throw ArgumentError.value(
      profile.fontSize,
      'profile.fontSize',
      'must be a finite positive number',
    );
  }
  if (profile.fontFamily.trim().isEmpty) {
    throw ArgumentError.value(
      profile.fontFamily,
      'profile.fontFamily',
      'must not be empty',
    );
  }

  final uniqueFormats = <CaptionFormat>{...formats}.toList()
    ..sort((a, b) => a.index.compareTo(b.index));

  final requiredScripts = _detectRequiredScripts(profile);

  final results = <CaptionFormatSubsetAudit>[
    for (final format in uniqueFormats)
      switch (format) {
        CaptionFormat.srt => _auditSrt(profile, requiredScripts),
        CaptionFormat.vtt => _auditVtt(profile, requiredScripts),
        CaptionFormat.ass => _auditAss(profile, requiredScripts, assFontPolicy),
      },
  ];

  return CaptionStyleSubsetAuditReport(profile: profile, formats: results);
}

List<String> _detectRequiredScripts(CaptionStyleProfileInput profile) {
  final scripts = <String>{
    ...assDeclaredScriptsIn(profile.sampleText),
    if (profile.hasEmoji) 'Zsye',
  };
  if (profile.hasRtlText &&
      !scripts.contains('Arab') &&
      !scripts.contains('Hebr')) {
    scripts.add('Arab');
  }
  final sorted = scripts.toList()..sort();
  return sorted;
}

CaptionFormatSubsetAudit _auditSrt(
  CaptionStyleProfileInput profile,
  List<String> requiredScripts,
) {
  final preserved = <String>[
    'plain_utf8_text',
    if (profile.hasMultiline) 'multiline_breaks',
    if (profile.hasRtlText) 'rtl_unicode_text',
    if (profile.hasEmoji) 'emoji_unicode_text',
  ]..sort();

  final degraded = <String>[
    if (profile.usesNonIntegerFrameRate) 'non_integer_fps_timing',
  ]..sort();

  final dropped = <String>[
    'font_family',
    'font_size',
    if (profile.hasOutlineOrShadow) 'outline_and_shadow',
    if (profile.hasCustomAlignment) 'custom_alignment',
    if (profile.hasMotionOverrides) 'motion_overrides',
  ]..sort();

  final warnings = <String>[
    'SRT_DROPS_FONT_AND_STYLE',
    if (profile.usesNonIntegerFrameRate) 'NON_INTEGER_FPS_TIMECODE_QUANTIZED',
  ]..sort();

  return CaptionFormatSubsetAudit(
    format: CaptionFormat.srt,
    ready: true,
    blockingIssues: const [],
    preservedCapabilities: preserved,
    degradedCapabilities: degraded,
    droppedCapabilities: dropped,
    warningCodes: warnings,
    losslessStylePreservation: false,
    requiredScripts: requiredScripts,
  );
}

CaptionFormatSubsetAudit _auditVtt(
  CaptionStyleProfileInput profile,
  List<String> requiredScripts,
) {
  final preserved = <String>[
    'plain_utf8_text',
    if (profile.hasMultiline) 'multiline_breaks',
    if (profile.hasRtlText) 'rtl_unicode_text',
    if (profile.hasEmoji) 'emoji_unicode_text',
  ]..sort();

  final degraded = <String>[
    if (profile.hasCustomAlignment) 'custom_alignment',
    if (profile.usesNonIntegerFrameRate) 'non_integer_fps_timing',
  ]..sort();

  final dropped = <String>[
    'font_family',
    'font_size',
    if (profile.hasOutlineOrShadow) 'outline_and_shadow',
    if (profile.hasMotionOverrides) 'motion_overrides',
  ]..sort();

  final warnings = <String>[
    if (profile.hasOutlineOrShadow || profile.hasMotionOverrides)
      'VTT_DROPS_ASS_OUTLINE_AND_MOTION',
    'VTT_DROPS_FONT_FAMILY',
    if (profile.usesNonIntegerFrameRate) 'NON_INTEGER_FPS_TIMECODE_QUANTIZED',
  ]..sort();

  return CaptionFormatSubsetAudit(
    format: CaptionFormat.vtt,
    ready: true,
    blockingIssues: const [],
    preservedCapabilities: preserved,
    degradedCapabilities: degraded,
    droppedCapabilities: dropped,
    warningCodes: warnings,
    losslessStylePreservation: false,
    requiredScripts: requiredScripts,
  );
}

CaptionFormatSubsetAudit _auditAss(
  CaptionStyleProfileInput profile,
  List<String> requiredScripts,
  AssFontLayoutPolicy? assFontPolicy,
) {
  final blockingIssues = <String>[];
  final preserved = <String>[
    'plain_utf8_text',
    'font_size',
    if (profile.hasOutlineOrShadow) 'outline_and_shadow',
    if (profile.hasCustomAlignment) 'custom_alignment',
    if (profile.hasMultiline) 'multiline_breaks',
    if (profile.hasRtlText) 'rtl_unicode_text',
    if (profile.hasEmoji) 'emoji_unicode_text',
  ];
  final degraded = <String>[
    if (profile.hasMotionOverrides) 'motion_overrides',
    if (profile.usesNonIntegerFrameRate) 'non_integer_fps_timing',
  ];
  final dropped = <String>[];
  final warnings = <String>[
    if (profile.hasMotionOverrides) 'ASS_MOTION_SUBSET_ONLY',
    if (profile.usesNonIntegerFrameRate) 'NON_INTEGER_FPS_TIMECODE_QUANTIZED',
  ];

  String? resolvedFontFamily;
  var fallbackFontUsed = false;
  var missingScripts = <String>[];

  if (assFontPolicy == null) {
    blockingIssues.add('ASS_EXPORT_FONT_POLICY_REQUIRED');
    missingScripts = List<String>.from(requiredScripts);
  } else {
    try {
      final effectivePolicy = assFontPolicy.withRequested(
        profile.fontFamily.trim(),
      );
      final resolution = effectivePolicy.resolve(
        texts: [if (profile.sampleText.isNotEmpty) profile.sampleText],
      );
      resolvedFontFamily = resolution.usedFontFamily;
      fallbackFontUsed =
          resolution.usedFontFamily != profile.fontFamily.trim() ||
          resolution.warnings.any(
            (w) =>
                w.startsWith('ASS_FONT_SUBSTITUTED:') ||
                w.startsWith('ASS_FONT_COVERAGE_SUBSTITUTED:'),
          );

      if (effectivePolicy.scriptCoverage.isNotEmpty &&
          requiredScripts.isNotEmpty) {
        final covered =
            effectivePolicy.scriptCoverage[resolution.usedFontFamily] ??
            const <String>{};
        missingScripts =
            requiredScripts.where((s) => !covered.contains(s)).toList()..sort();
        if (missingScripts.isNotEmpty) {
          blockingIssues.add('ASS_FONT_SCRIPT_COVERAGE_MISSING');
        }
      }

      if (fallbackFontUsed) {
        degraded.add('font_family');
        warnings.add('ASS_FONT_FALLBACK_SUBSTITUTED');
      } else {
        preserved.add('font_family');
      }
    } on StudioException catch (e) {
      if (e.code == 'ASS_FONT_COVERAGE_UNAVAILABLE') {
        blockingIssues.add('ASS_FONT_SCRIPT_COVERAGE_MISSING');
        missingScripts = _computeMissingScriptsForPolicy(
          assFontPolicy,
          requiredScripts,
        );
      } else {
        blockingIssues.add(e.code);
      }
    }
  }

  blockingIssues.sort();
  preserved.sort();
  degraded.sort();
  dropped.sort();
  warnings.sort();

  final ready = blockingIssues.isEmpty;
  final lossless =
      ready &&
      degraded.isEmpty &&
      dropped.isEmpty &&
      !fallbackFontUsed &&
      !profile.hasMotionOverrides &&
      !profile.usesNonIntegerFrameRate;

  return CaptionFormatSubsetAudit(
    format: CaptionFormat.ass,
    ready: ready,
    blockingIssues: blockingIssues,
    preservedCapabilities: preserved,
    degradedCapabilities: degraded,
    droppedCapabilities: dropped,
    warningCodes: warnings,
    losslessStylePreservation: lossless,
    resolvedAssFontFamily: resolvedFontFamily,
    fallbackFontUsed: fallbackFontUsed,
    requiredScripts: requiredScripts,
    missingScripts: missingScripts,
  );
}

List<String> _computeMissingScriptsForPolicy(
  AssFontLayoutPolicy policy,
  List<String> requiredScripts,
) {
  final coveredByAnyAvailable = <String>{};
  for (final family in policy.availableFontFamilies) {
    final coverage = policy.scriptCoverage[family];
    if (coverage != null) {
      coveredByAnyAvailable.addAll(coverage);
    }
  }
  final missing =
      requiredScripts.where((s) => !coveredByAnyAvailable.contains(s)).toList()
        ..sort();
  return missing.isEmpty ? List<String>.from(requiredScripts) : missing;
}
