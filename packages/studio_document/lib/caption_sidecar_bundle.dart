/// Pure-Dart non-throwing ASS font fallback coverage audit and deterministic
/// multi-format (SRT / WebVTT / ASS) caption sidecar bundle export.
///
/// Pure Dart, Web-safe: no native I/O, FFI, or Flutter dependencies.
/// Never burns subtitles into MP4 or preview frames; S4 compositor remains the
/// sole frame renderer. Never weakens [CaptionStore] or [AssFontLayoutPolicy]
/// fail-closed admission.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// Immutable, non-throwing ASS font fallback and script coverage audit report
/// (`studio.assFontAudit.v1`).
final class AssFontFallbackAuditReport {
  const AssFontFallbackAuditReport({
    required this.ready,
    required this.blockingCode,
    required this.blockingDescription,
    required this.requestedFamily,
    required this.resolvedFamily,
    required this.fallbackUsed,
    required this.detectedScripts,
    required this.missingScripts,
    required this.hasRtl,
    required this.hasEmoji,
    required this.warnings,
    required this.warningDescriptions,
  });

  final bool ready;
  final String? blockingCode;
  final String? blockingDescription;
  final String? requestedFamily;
  final String? resolvedFamily;
  final bool fallbackUsed;
  final List<String> detectedScripts;
  final List<String> missingScripts;
  final bool hasRtl;
  final bool hasEmoji;
  final Set<String> warnings;
  final List<String> warningDescriptions;

  Map<String, Object?> toJson() {
    final sortedWarnings = warnings.toList()..sort();
    return <String, Object?>{
      'schema': 'studio.assFontAudit.v1',
      'ready': ready,
      'blockingCode': blockingCode,
      'blockingDescription': blockingDescription,
      'requestedFamily': requestedFamily,
      'resolvedFamily': resolvedFamily,
      'fallbackUsed': fallbackUsed,
      'detectedScripts': detectedScripts,
      'missingScripts': missingScripts,
      'hasRtl': hasRtl,
      'hasEmoji': hasEmoji,
      'warnings': sortedWarnings,
      'warningDescriptions': warningDescriptions,
    };
  }
}

/// One sidecar format result inside [CaptionSidecarBundleResult].
final class CaptionSidecarBundleEntry {
  const CaptionSidecarBundleEntry({
    required this.format,
    required this.preflight,
    required this.export,
  });

  final CaptionFormat format;
  final CaptionSidecarPreflightReport preflight;
  final CaptionExport? export;

  Map<String, Object?> toJson() => <String, Object?>{
    'format': format.name,
    'preflight': preflight.toJson(),
    'export': export == null
        ? null
        : <String, Object?>{
            'text': export!.text,
            'warnings': export!.warnings.toList()..sort(),
          },
  };
}

/// Deterministic multi-format caption sidecar bundle export result
/// (`studio.captionSidecarBundle.v1`).
final class CaptionSidecarBundleResult {
  const CaptionSidecarBundleResult({
    required this.allReady,
    required this.requestedFormats,
    required this.blockingFormats,
    required this.entries,
    required this.assFontAudit,
  });

  final bool allReady;
  final List<CaptionFormat> requestedFormats;
  final List<CaptionFormat> blockingFormats;
  final Map<CaptionFormat, CaptionSidecarBundleEntry> entries;
  final AssFontFallbackAuditReport? assFontAudit;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': 'studio.captionSidecarBundle.v1',
    'allReady': allReady,
    'requestedFormats': [for (final f in requestedFormats) f.name],
    'blockingFormats': [for (final f in blockingFormats) f.name],
    'entries': <String, Object?>{
      for (final f in requestedFormats) f.name: entries[f]!.toJson(),
    },
    'assFontAudit': assFontAudit?.toJson(),
  };
}

List<String> _computeMissingScripts(
  AssFontLayoutPolicy policy,
  List<String> detectedScripts,
  String blockingCode,
) {
  if (detectedScripts.isEmpty) {
    return const <String>[];
  }
  if (blockingCode == 'ASS_FONT_UNAVAILABLE') {
    return List<String>.unmodifiable(detectedScripts);
  }
  final availableCandidates = <String>[
    for (final candidate in <String>[
      policy.requestedFontFamily,
      ...policy.fallbackFontFamilies,
    ])
      if (policy.availableFontFamilies.contains(candidate)) candidate,
  ];
  if (availableCandidates.isEmpty) {
    return List<String>.unmodifiable(detectedScripts);
  }
  final unionCovered = <String>{
    for (final candidate in availableCandidates)
      ...?policy.scriptCoverage[candidate],
  };
  final uncoveredByAny = detectedScripts
      .where((s) => !unionCovered.contains(s))
      .toList();
  if (uncoveredByAny.isNotEmpty) {
    uncoveredByAny.sort();
    return List<String>.unmodifiable(uncoveredByAny);
  }
  final primaryCovered =
      policy.scriptCoverage[availableCandidates.first] ?? const <String>{};
  final missingFromPrimary = detectedScripts
      .where((s) => !primaryCovered.contains(s))
      .toList();
  if (missingFromPrimary.isNotEmpty) {
    missingFromPrimary.sort();
    return List<String>.unmodifiable(missingFromPrimary);
  }
  return List<String>.unmodifiable(detectedScripts);
}

/// Runs a non-throwing, fail-closed ASS font fallback and script coverage audit
/// for [document] against [fontPolicy].
///
/// Preserves [AssFontLayoutPolicy.resolve] fail-closed contracts
/// (`ASS_EXPORT_FONT_POLICY_REQUIRED`, `ASS_FONT_UNAVAILABLE`,
/// `ASS_FONT_COVERAGE_UNAVAILABLE`) without silently downgrading failures to
/// ready.
AssFontFallbackAuditReport auditAssFontFallbackCoverage(
  ProjectDocument document, {
  AssFontLayoutPolicy? fontPolicy,
}) {
  final docJson = document.toJson();
  final cues = (docJson['captions'] as List)
      .map((c) => CaptionCue.fromProjectJson(c as Map<String, dynamic>))
      .toList(growable: false);
  final texts = <String>[for (final cue in cues) cue.text];

  final scripts = <String>{};
  for (final text in texts) {
    scripts.addAll(assDeclaredScriptsIn(text));
  }
  final detectedScripts = List<String>.unmodifiable(scripts.toList()..sort());
  final hasRtl = scripts.contains('Arab') || scripts.contains('Hebr');
  final hasEmoji = scripts.contains('Zsye');

  if (fontPolicy == null) {
    return AssFontFallbackAuditReport(
      ready: false,
      blockingCode: 'ASS_EXPORT_FONT_POLICY_REQUIRED',
      blockingDescription:
          '导出 ASS 边车必须显式提供 AssFontLayoutPolicy（ASS_EXPORT_FONT_POLICY_REQUIRED）',
      requestedFamily: null,
      resolvedFamily: null,
      fallbackUsed: false,
      detectedScripts: detectedScripts,
      missingScripts: detectedScripts,
      hasRtl: hasRtl,
      hasEmoji: hasEmoji,
      warnings: const <String>{},
      warningDescriptions: const <String>[],
    );
  }

  try {
    final resolution = fontPolicy.resolve(texts: texts);
    final warnings = Set<String>.unmodifiable(resolution.warnings);
    return AssFontFallbackAuditReport(
      ready: true,
      blockingCode: null,
      blockingDescription: null,
      requestedFamily: fontPolicy.requestedFontFamily,
      resolvedFamily: resolution.usedFontFamily,
      fallbackUsed:
          resolution.usedFontFamily != fontPolicy.requestedFontFamily,
      detectedScripts: detectedScripts,
      missingScripts: const <String>[],
      hasRtl: hasRtl,
      hasEmoji: hasEmoji,
      warnings: warnings,
      warningDescriptions: describeCaptionSidecarWarnings(warnings),
    );
  } on StudioException catch (e) {
    return AssFontFallbackAuditReport(
      ready: false,
      blockingCode: e.code,
      blockingDescription: describeCaptionSidecarWarnings(<String>{e.code}).first,
      requestedFamily: fontPolicy.requestedFontFamily,
      resolvedFamily: null,
      fallbackUsed: false,
      detectedScripts: detectedScripts,
      missingScripts: _computeMissingScripts(
        fontPolicy,
        detectedScripts,
        e.code,
      ),
      hasRtl: hasRtl,
      hasEmoji: hasEmoji,
      warnings: const <String>{},
      warningDescriptions: const <String>[],
    );
  }
}

/// Deterministically exports a multi-format caption sidecar bundle (`srt`,
/// `vtt`, `ass`) for [document] with per-format blocking isolation.
///
/// Throws [StudioException] with code `CAPTION_BUNDLE_FORMATS_EMPTY` when
/// [formats] is empty. Reuses [preflightCaptionSidecarExport] and
/// [exportCaptionSidecar] so `CAPTION_OVERLAP` and ASS font policy failures
/// remain strictly fail-closed.
CaptionSidecarBundleResult exportCaptionSidecarBundle(
  ProjectDocument document,
  Set<CaptionFormat> formats, {
  AssFontLayoutPolicy? fontPolicy,
  bool includeMotion = true,
}) {
  if (formats.isEmpty) {
    throw const StudioException('CAPTION_BUNDLE_FORMATS_EMPTY');
  }

  final sortedFormats = formats.toList()
    ..sort((a, b) => a.name.compareTo(b.name));
  final blockingFormats = <CaptionFormat>[];
  final entries = <CaptionFormat, CaptionSidecarBundleEntry>{};

  for (final format in sortedFormats) {
    final preflight = preflightCaptionSidecarExport(
      document,
      format,
      fontPolicy: fontPolicy,
      includeMotion: includeMotion,
    );
    CaptionExport? exported;
    if (preflight.exportReady) {
      exported = exportCaptionSidecar(
        document,
        format,
        fontPolicy: fontPolicy,
        includeMotion: includeMotion,
      );
    } else {
      blockingFormats.add(format);
    }
    entries[format] = CaptionSidecarBundleEntry(
      format: format,
      preflight: preflight,
      export: exported,
    );
  }

  final assFontAudit = sortedFormats.contains(CaptionFormat.ass)
      ? auditAssFontFallbackCoverage(document, fontPolicy: fontPolicy)
      : null;

  return CaptionSidecarBundleResult(
    allReady: blockingFormats.isEmpty,
    requestedFormats: List<CaptionFormat>.unmodifiable(sortedFormats),
    blockingFormats: List<CaptionFormat>.unmodifiable(blockingFormats),
    entries: Map<CaptionFormat, CaptionSidecarBundleEntry>.unmodifiable(
      entries,
    ),
    assFontAudit: assFontAudit,
  );
}
