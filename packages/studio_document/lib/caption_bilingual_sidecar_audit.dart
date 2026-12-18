/// Pure-Dart bilingual subtitle sidecar preflight, dual-script ASS font
/// coverage audit, safe-area layout validation, and roundtrip fidelity report.
///
/// Pure Dart, Web-safe: no native I/O, FFI, or Flutter dependencies.
/// Never burns bilingual subtitles into MP4 or preview frames; S4 compositor
/// remains the sole frame renderer. Never weakens [CaptionStore] or
/// [AssFontLayoutPolicy] fail-closed admission, and never claims arbitrary ASS
/// lossless roundtrip.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// Immutable, non-throwing bilingual subtitle sidecar audit report
/// (`studio.bilingualCaptionAudit.v1`).
final class BilingualCaptionSidecarAuditReport {
  const BilingualCaptionSidecarAuditReport({
    required this.format,
    required this.stack,
    required this.ready,
    required this.blockingIssues,
    required this.cueCount,
    required this.roundtrippedCueCount,
    required this.primaryScripts,
    required this.secondaryScripts,
    required this.combinedScripts,
    required this.missingScripts,
    required this.hasRtl,
    required this.hasEmoji,
    required this.resolvedAssFontFamily,
    required this.fallbackFontUsed,
    required this.layoutChecked,
    required this.layoutCompressed,
    required this.layoutClamped,
    required this.exactTextMatch,
    required this.exactTimingMatch,
    required this.lossless,
    required this.maxStartDriftMs,
    required this.maxEndDriftMs,
    required this.quantizedCueIds,
    required this.exportWarnings,
    required this.importWarnings,
    required this.warningDescriptions,
  });

  final CaptionFormat format;
  final BilingualStack stack;
  final bool ready;
  final List<CaptionSidecarPreflightIssue> blockingIssues;
  final int cueCount;
  final int roundtrippedCueCount;
  final List<String> primaryScripts;
  final List<String> secondaryScripts;
  final List<String> combinedScripts;
  final List<String> missingScripts;
  final bool hasRtl;
  final bool hasEmoji;
  final String? resolvedAssFontFamily;
  final bool fallbackFontUsed;
  final bool layoutChecked;
  final bool layoutCompressed;
  final bool layoutClamped;
  final bool exactTextMatch;
  final bool exactTimingMatch;
  final bool lossless;
  final double maxStartDriftMs;
  final double maxEndDriftMs;
  final List<String> quantizedCueIds;
  final Set<String> exportWarnings;
  final Set<String> importWarnings;
  final List<String> warningDescriptions;

  Map<String, Object?> toJson() {
    final sortedExportWarnings = exportWarnings.toList()..sort();
    final sortedImportWarnings = importWarnings.toList()..sort();
    return <String, Object?>{
      'schema': 'studio.bilingualCaptionAudit.v1',
      'format': format.name,
      'stack': stack.name,
      'ready': ready,
      'blockingIssues': [for (final i in blockingIssues) i.toJson()],
      'cueCount': cueCount,
      'roundtrippedCueCount': roundtrippedCueCount,
      'primaryScripts': primaryScripts,
      'secondaryScripts': secondaryScripts,
      'combinedScripts': combinedScripts,
      'missingScripts': missingScripts,
      'hasRtl': hasRtl,
      'hasEmoji': hasEmoji,
      'resolvedAssFontFamily': resolvedAssFontFamily,
      'fallbackFontUsed': fallbackFontUsed,
      'layoutChecked': layoutChecked,
      'layoutCompressed': layoutCompressed,
      'layoutClamped': layoutClamped,
      'exactTextMatch': exactTextMatch,
      'exactTimingMatch': exactTimingMatch,
      'lossless': lossless,
      'maxStartDriftMs': maxStartDriftMs,
      'maxEndDriftMs': maxEndDriftMs,
      'quantizedCueIds': quantizedCueIds,
      'exportWarnings': sortedExportWarnings,
      'importWarnings': sortedImportWarnings,
      'warningDescriptions': warningDescriptions,
    };
  }
}

double _rationalDriftMs(Q source, Q roundtripped) {
  final diff = roundtripped - source;
  return (diff.n.abs().toDouble() / diff.d.toDouble()) * 1000.0;
}

List<String> _computeMissingScripts(
  AssFontLayoutPolicy policy,
  List<String> combinedScripts,
  String blockingCode,
) {
  if (combinedScripts.isEmpty) {
    return const <String>[];
  }
  if (blockingCode == 'ASS_FONT_UNAVAILABLE') {
    return List<String>.unmodifiable(combinedScripts);
  }
  final availableCandidates = <String>[
    for (final candidate in <String>[
      policy.requestedFontFamily,
      ...policy.fallbackFontFamilies,
    ])
      if (policy.availableFontFamilies.contains(candidate)) candidate,
  ];
  if (availableCandidates.isEmpty) {
    return List<String>.unmodifiable(combinedScripts);
  }
  final unionCovered = <String>{
    for (final candidate in availableCandidates)
      ...?policy.scriptCoverage[candidate],
  };
  final uncoveredByAny = combinedScripts
      .where((s) => !unionCovered.contains(s))
      .toList();
  if (uncoveredByAny.isNotEmpty) {
    uncoveredByAny.sort();
    return List<String>.unmodifiable(uncoveredByAny);
  }
  final primaryCovered =
      policy.scriptCoverage[availableCandidates.first] ?? const <String>{};
  final missingFromPrimary = combinedScripts
      .where((s) => !primaryCovered.contains(s))
      .toList();
  if (missingFromPrimary.isNotEmpty) {
    missingFromPrimary.sort();
    return List<String>.unmodifiable(missingFromPrimary);
  }
  return List<String>.unmodifiable(combinedScripts);
}

String _describeBilingualWarning(String code) {
  switch (code) {
    case 'BILINGUAL_LAYOUT_GAP_COMPRESSED':
      return '双语字幕安全区高度受限，已自动压缩主副行间距至最小间距。';
    case 'BILINGUAL_LAYOUT_COMPRESSED':
      return '双语字幕安全区高度不足，已按比例缩小主副字号以防越界或重叠。';
    case 'BILINGUAL_LAYOUT_CLAMPED':
      return '双语字幕缩放已触及下限（<0.5×），请核查画幅安全区与换行长度。';
    case 'BILINGUAL_LAYOUT_INVALID':
      return '双语字幕安全区布局参数非法或无法无重叠放入安全区（BILINGUAL_LAYOUT_INVALID）。';
  }
  return describeCaptionImportWarnings(<String>{code}).single;
}

/// Runs a non-throwing, fail-closed preflight, dual-script ASS font coverage
/// audit, optional safe-area layout check, and export -> import roundtrip
/// fidelity audit for [track] in [format].
BilingualCaptionSidecarAuditReport auditBilingualCaptionSidecar(
  BilingualSubtitleTrack track,
  CaptionFormat format, {
  BilingualStack stack = BilingualStack.secondaryBelow,
  AssFontLayoutPolicy? fontPolicy,
  BilingualLayoutRequest? layoutRequest,
}) {
  final primaryScriptSet = <String>{};
  final secondaryScriptSet = <String>{};
  final expectedTexts = <String>[];
  final expectedStarts = <Q>[];
  final expectedEnds = <Q>[];

  for (final cue in track.cues) {
    primaryScriptSet.addAll(assDeclaredScriptsIn(cue.primaryText));
    secondaryScriptSet.addAll(assDeclaredScriptsIn(cue.secondaryText));
    final primary = cue.isolatedPrimaryText;
    final secondary = cue.isolatedSecondaryText;
    expectedTexts.add(switch (stack) {
      BilingualStack.secondaryBelow => '$primary\n$secondary',
      BilingualStack.primaryBelow => '$secondary\n$primary',
    });
    expectedStarts.add(Q.of(cue.startMs, 1000));
    expectedEnds.add(Q.of(cue.endMs, 1000));
  }

  final primaryScripts = List<String>.unmodifiable(
    primaryScriptSet.toList()..sort(),
  );
  final secondaryScripts = List<String>.unmodifiable(
    secondaryScriptSet.toList()..sort(),
  );
  final combinedSet = <String>{...primaryScriptSet, ...secondaryScriptSet};
  final combinedScripts = List<String>.unmodifiable(
    combinedSet.toList()..sort(),
  );
  final hasRtl = combinedSet.contains('Arab') || combinedSet.contains('Hebr');
  final hasEmoji = combinedSet.contains('Zsye');

  final blockingIssues = <CaptionSidecarPreflightIssue>[];
  final layoutWarnings = <String>{};
  var layoutChecked = false;
  var layoutCompressed = false;
  var layoutClamped = false;

  if (layoutRequest != null) {
    layoutChecked = true;
    try {
      final layoutResult = const BilingualSafeAreaLayout().layout(layoutRequest);
      layoutCompressed = layoutResult.compressed;
      layoutClamped = layoutResult.clamped;
      layoutWarnings.addAll(layoutResult.warnings);
    } on StudioException catch (e) {
      blockingIssues.add(
        CaptionSidecarPreflightIssue(
          code: e.code,
          blocking: true,
          description: _describeBilingualWarning(e.code),
        ),
      );
    }
  }

  String? resolvedAssFontFamily;
  var fallbackFontUsed = false;
  var missingScripts = const <String>[];

  if (format == CaptionFormat.ass) {
    if (fontPolicy == null) {
      missingScripts = combinedScripts;
      blockingIssues.add(
        const CaptionSidecarPreflightIssue(
          code: 'ASS_EXPORT_FONT_POLICY_REQUIRED',
          blocking: true,
          description:
              '导出双语 ASS 边车必须显式提供 AssFontLayoutPolicy（ASS_EXPORT_FONT_POLICY_REQUIRED）。',
        ),
      );
    } else {
      try {
        final resolution = fontPolicy.resolve(texts: expectedTexts);
        resolvedAssFontFamily = resolution.usedFontFamily;
        fallbackFontUsed =
            resolution.usedFontFamily != fontPolicy.requestedFontFamily;
      } on StudioException catch (e) {
        missingScripts = _computeMissingScripts(
          fontPolicy,
          combinedScripts,
          e.code,
        );
        blockingIssues.add(
          CaptionSidecarPreflightIssue(
            code: e.code,
            blocking: true,
            description: describeCaptionSidecarWarnings(<String>{e.code}).single,
          ),
        );
      }
    }
  }

  if (blockingIssues.isNotEmpty) {
    final immutableExportWarnings = Set<String>.unmodifiable(layoutWarnings);
    final descriptions = <String>{
      for (final w in immutableExportWarnings) _describeBilingualWarning(w),
    }.toList()
      ..sort();
    return BilingualCaptionSidecarAuditReport(
      format: format,
      stack: stack,
      ready: false,
      blockingIssues: List<CaptionSidecarPreflightIssue>.unmodifiable(
        blockingIssues,
      ),
      cueCount: track.cues.length,
      roundtrippedCueCount: 0,
      primaryScripts: primaryScripts,
      secondaryScripts: secondaryScripts,
      combinedScripts: combinedScripts,
      missingScripts: missingScripts,
      hasRtl: hasRtl,
      hasEmoji: hasEmoji,
      resolvedAssFontFamily: resolvedAssFontFamily,
      fallbackFontUsed: fallbackFontUsed,
      layoutChecked: layoutChecked,
      layoutCompressed: layoutCompressed,
      layoutClamped: layoutClamped,
      exactTextMatch: false,
      exactTimingMatch: false,
      lossless: false,
      maxStartDriftMs: 0.0,
      maxEndDriftMs: 0.0,
      quantizedCueIds: const <String>[],
      exportWarnings: immutableExportWarnings,
      importWarnings: const <String>{},
      warningDescriptions: List<String>.unmodifiable(descriptions),
    );
  }

  late CaptionExport exported;
  try {
    exported = exportBilingualCaptionSidecar(
      track,
      format,
      stack: stack,
      fontPolicy: fontPolicy,
      isolateBidi: true,
    );
  } on StudioException catch (e) {
    final issues = <CaptionSidecarPreflightIssue>[
      CaptionSidecarPreflightIssue(
        code: e.code,
        blocking: true,
        description: describeCaptionSidecarWarnings(<String>{e.code}).single,
      ),
    ];
    final immutableExportWarnings = Set<String>.unmodifiable(layoutWarnings);
    final descriptions = <String>{
      for (final w in immutableExportWarnings) _describeBilingualWarning(w),
    }.toList()
      ..sort();
    return BilingualCaptionSidecarAuditReport(
      format: format,
      stack: stack,
      ready: false,
      blockingIssues: List<CaptionSidecarPreflightIssue>.unmodifiable(issues),
      cueCount: track.cues.length,
      roundtrippedCueCount: 0,
      primaryScripts: primaryScripts,
      secondaryScripts: secondaryScripts,
      combinedScripts: combinedScripts,
      missingScripts: missingScripts,
      hasRtl: hasRtl,
      hasEmoji: hasEmoji,
      resolvedAssFontFamily: resolvedAssFontFamily,
      fallbackFontUsed: fallbackFontUsed,
      layoutChecked: layoutChecked,
      layoutCompressed: layoutCompressed,
      layoutClamped: layoutClamped,
      exactTextMatch: false,
      exactTimingMatch: false,
      lossless: false,
      maxStartDriftMs: 0.0,
      maxEndDriftMs: 0.0,
      quantizedCueIds: const <String>[],
      exportWarnings: immutableExportWarnings,
      importWarnings: const <String>{},
      warningDescriptions: List<String>.unmodifiable(descriptions),
    );
  }

  final imported = CaptionFormats.decode(
    exported.text,
    format,
    fontPolicy: fontPolicy,
  );
  final rtCues = imported.captions.cues;
  final countMatches = track.cues.length == rtCues.length;
  final comparedCount = track.cues.length < rtCues.length
      ? track.cues.length
      : rtCues.length;

  var exactTextMatch = countMatches;
  var exactTimingMatch = countMatches;
  var maxStartDriftMs = 0.0;
  var maxEndDriftMs = 0.0;
  final quantizedCueIds = <String>[];

  for (var i = 0; i < comparedCount; i++) {
    final rt = rtCues[i];
    if (rt.text != expectedTexts[i]) {
      exactTextMatch = false;
    }
    final startExact = rt.range.start == expectedStarts[i];
    final endExact = rt.range.end == expectedEnds[i];
    if (!startExact || !endExact) {
      exactTimingMatch = false;
      quantizedCueIds.add(track.cues[i].id);
      final sDrift = startExact
          ? 0.0
          : _rationalDriftMs(expectedStarts[i], rt.range.start);
      final eDrift = endExact
          ? 0.0
          : _rationalDriftMs(expectedEnds[i], rt.range.end);
      if (sDrift > maxStartDriftMs) maxStartDriftMs = sDrift;
      if (eDrift > maxEndDriftMs) maxEndDriftMs = eDrift;
    }
  }

  final exportWarnings = Set<String>.unmodifiable(<String>{
    ...exported.warnings,
    ...layoutWarnings,
  });
  final importWarnings = Set<String>.unmodifiable(imported.warnings);
  final descriptions = <String>{
    for (final w in exportWarnings) _describeBilingualWarning(w),
    for (final w in importWarnings) _describeBilingualWarning(w),
  }.toList()
    ..sort();

  final lossless =
      countMatches &&
      exactTextMatch &&
      exactTimingMatch &&
      exportWarnings.isEmpty &&
      importWarnings.isEmpty;

  return BilingualCaptionSidecarAuditReport(
    format: format,
    stack: stack,
    ready: true,
    blockingIssues: const <CaptionSidecarPreflightIssue>[],
    cueCount: track.cues.length,
    roundtrippedCueCount: rtCues.length,
    primaryScripts: primaryScripts,
    secondaryScripts: secondaryScripts,
    combinedScripts: combinedScripts,
    missingScripts: const <String>[],
    hasRtl: hasRtl,
    hasEmoji: hasEmoji,
    resolvedAssFontFamily: resolvedAssFontFamily,
    fallbackFontUsed: fallbackFontUsed,
    layoutChecked: layoutChecked,
    layoutCompressed: layoutCompressed,
    layoutClamped: layoutClamped,
    exactTextMatch: exactTextMatch,
    exactTimingMatch: exactTimingMatch,
    lossless: lossless,
    maxStartDriftMs: maxStartDriftMs,
    maxEndDriftMs: maxEndDriftMs,
    quantizedCueIds: List<String>.unmodifiable(quantizedCueIds),
    exportWarnings: exportWarnings,
    importWarnings: importWarnings,
    warningDescriptions: List<String>.unmodifiable(descriptions),
  );
}
