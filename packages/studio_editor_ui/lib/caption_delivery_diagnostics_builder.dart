// Caption Batch 20 (2026-12-19):
// Pure-Dart, Web-safe real-time derivation of CaptionDeliveryDiagnosticsData
// from a live ProjectDocument. Read-only: never mutates the document, never
// burns captions into MP4 or preview frames, and never claims arbitrary ASS
// lossless roundtrip.

import 'package:studio_document/studio_document.dart';

import 'caption_delivery_diagnostics_dock.dart';
import 'workbench_session.dart';

/// Resolves passive caption delivery diagnostics from the active workbench
/// session without mutating document state.
typedef CaptionDeliveryDiagnosticsResolver =
    CaptionDeliveryDiagnosticsData? Function(DesktopWorkbenchSession session);

/// Derives [CaptionDeliveryDiagnosticsData] from a live [ProjectDocument] using
/// existing `studio_document` audit, readiness gate, bundle, manifest, and
/// package primitives.
final class CaptionDeliveryDiagnosticsBuilder {
  const CaptionDeliveryDiagnosticsBuilder._();

  static const List<CaptionFormat> defaultFormats = <CaptionFormat>[
    CaptionFormat.srt,
    CaptionFormat.vtt,
    CaptionFormat.ass,
  ];

  /// Safely resolves diagnostics for [session] from its bound program document.
  ///
  /// Returns `null` when no program document is bound or when the document has
  /// no captions, allowing the dock to render its honest empty state.
  static CaptionDeliveryDiagnosticsData? resolveForSession(
    DesktopWorkbenchSession session,
  ) {
    final document = session.professional.workbenchProgramDocument?.call();
    if (document == null) {
      return null;
    }
    final derived = fromProjectDocument(document);
    return derived.hasAnyArtifact ? derived : null;
  }

  /// Derives passive caption delivery diagnostics from [document].
  ///
  /// Returns an empty [CaptionDeliveryDiagnosticsData] (`hasAnyArtifact == false`)
  /// when [document] contains no caption cues.
  static CaptionDeliveryDiagnosticsData fromProjectDocument(
    ProjectDocument document, {
    List<CaptionFormat> formats = defaultFormats,
    AssFontLayoutPolicy? fontPolicy,
    String? baseName,
    bool includeMotion = true,
    BilingualSubtitleTrack? bilingualTrack,
    BilingualStack bilingualStack = BilingualStack.secondaryBelow,
    BilingualLayoutRequest? bilingualLayoutRequest,
    String? importPreviewSidecarText,
    List<CaptionAsrCandidateCue>? asrCandidates,
    bool allowRemoveMissingUnprotectedAsr = false,
  }) {
    final docJson = document.toJson();
    final rawCaptions = docJson['captions'];
    if (rawCaptions is! List || rawCaptions.isEmpty) {
      return const CaptionDeliveryDiagnosticsData();
    }

    final effectiveFormats = formats.isEmpty ? defaultFormats : formats;
    final cues = <CaptionCue>[];
    var hasMotionOverrides = false;
    var hasOutlineOrShadow = false;
    var hasCustomAlignment = false;
    String? firstFontFamily;
    double? firstFontSize;

    for (final raw in rawCaptions) {
      if (raw is! Map) {
        continue;
      }
      final map = Map<String, dynamic>.from(raw);
      cues.add(CaptionCue.fromProjectJson(map));
      if (map['motion'] != null) {
        hasMotionOverrides = true;
      }
      final style = map['style'];
      if (style is Map) {
        if (style['outline'] != null || style['shadow'] != null) {
          hasOutlineOrShadow = true;
        }
        if (style['alignment'] != null) {
          hasCustomAlignment = true;
        }
        if (firstFontFamily == null && style['fontFamily'] is String) {
          final candidate = (style['fontFamily'] as String).trim();
          if (candidate.isNotEmpty) {
            firstFontFamily = candidate;
          }
        }
        if (firstFontSize == null && style['fontSize'] is num) {
          final candidate = (style['fontSize'] as num).toDouble();
          if (candidate > 0) {
            firstFontSize = candidate;
          }
        }
      }
    }

    if (cues.isEmpty) {
      return const CaptionDeliveryDiagnosticsData();
    }

    final frameRate = _extractFrameRate(docJson);
    final scripts = <String>{};
    var hasMultiline = false;
    final sampleBuffer = StringBuffer();
    for (final cue in cues) {
      scripts.addAll(assDeclaredScriptsIn(cue.text));
      if (cue.text.contains('\n')) {
        hasMultiline = true;
      }
      if (sampleBuffer.length < 160) {
        if (sampleBuffer.isNotEmpty) {
          sampleBuffer.write(' ');
        }
        sampleBuffer.write(cue.text);
      }
    }

    final effectiveFontFamily =
        fontPolicy?.requestedFontFamily ?? firstFontFamily ?? 'Noto Sans';
    final effectiveFontSize =
        (fontPolicy?.fontSize.toDouble()) ?? firstFontSize ?? 48.0;
    final sampleText = sampleBuffer.toString();

    final styleAudit = auditCaptionStyleSubsetCompatibility(
      profile: CaptionStyleProfileInput(
        fontFamily: effectiveFontFamily,
        fontSize: effectiveFontSize,
        hasOutlineOrShadow: hasOutlineOrShadow,
        hasCustomAlignment: hasCustomAlignment,
        hasMotionOverrides: hasMotionOverrides,
        hasRtlText: scripts.contains('Arab') || scripts.contains('Hebr'),
        hasEmoji: scripts.contains('Zsye'),
        hasMultiline: hasMultiline,
        usesNonIntegerFrameRate: frameRate.isNonInteger,
        sampleText: sampleText,
      ),
      formats: effectiveFormats,
      assFontPolicy: fontPolicy,
    );

    final timingCues = cues
        .map(
          (cue) => CaptionTimingCueInput(
            cueId: cue.id,
            startUs: _qToMicros(cue.range.start),
            endUs: _qToMicros(cue.range.end),
          ),
        )
        .toList(growable: false);
    final fpsAudit = auditCaptionFpsQuantization(
      frameRate: frameRate,
      cues: timingCues,
      formats: effectiveFormats,
    );

    final overlapCues = cues
        .map((cue) => CaptionOverlapCueInput.fromCaptionCue(cue))
        .toList(growable: false);
    final overlapAudit = auditCaptionOverlapConflicts(
      incomingCues: overlapCues,
    );

    final projectTitle = _extractProjectLabel(docJson);
    final effectiveBaseName = _sanitizeBaseName(baseName ?? projectTitle);
    final readinessLabel = '$projectTitle (${cues.length} cues)';

    final readinessGate = evaluateCaptionExportReadinessGate(
      label: readinessLabel,
      styleAudit: styleAudit,
      fpsAudit: fpsAudit,
      overlapAudit: overlapAudit,
    );

    final deliveryBundle = exportCaptionSidecarBundle(
      document,
      effectiveFormats.toSet(),
      fontPolicy: fontPolicy,
      includeMotion: includeMotion,
    );

    final bilingualAudits = bilingualTrack == null
        ? const <BilingualCaptionSidecarAuditReport>[]
        : effectiveFormats
              .map(
                (format) => auditBilingualCaptionSidecar(
                  bilingualTrack,
                  format,
                  stack: bilingualStack,
                  fontPolicy: fontPolicy,
                  layoutRequest: bilingualLayoutRequest,
                ),
              )
              .toList(growable: false);

    final hasImportPreviewText =
        importPreviewSidecarText != null &&
        importPreviewSidecarText.trim().isNotEmpty;

    final List<CaptionAsrFieldCueSnapshot>? asrExistingCues =
        asrCandidates == null
        ? null
        : cues
              .map(
                (cue) => CaptionAsrFieldCueSnapshot(
                  cueId: cue.id,
                  startUs: _qToMicros(cue.range.start),
                  endUs: _qToMicros(cue.range.end),
                  text: cue.text,
                  manualFields: cue.manualFields,
                ),
              )
              .toList(growable: false);

    final CaptionAsrFieldMergePlan? asrMergePlan = asrCandidates == null
        ? null
        : planCaptionAsrFieldMerge(
            existingCues: asrExistingCues!,
            asrCandidates: asrCandidates,
            allowRemoveMissingUnprotected: allowRemoveMissingUnprotectedAsr,
          );

    final deliveryManifest = buildCaptionSidecarDeliveryManifest(
      deliveryLabel: readinessLabel,
      readinessGate: readinessGate,
      bilingualAudits: bilingualAudits,
      asrMergePlan: asrMergePlan,
    );

    final preassembledPackage = deliveryManifest.manifestSha256 == null
        ? null
        : assembleCaptionSidecarDeliveryPackage(
            baseFileName: effectiveBaseName,
            manifest: deliveryManifest,
            bundle: deliveryBundle,
          );

    return CaptionDeliveryDiagnosticsData(
      readinessLabel: readinessLabel,
      styleAudit: styleAudit,
      fpsAudit: fpsAudit,
      overlapAudit: overlapAudit,
      bundleDocument: document,
      deliveryManifestLabel: readinessLabel,
      readinessGate: readinessGate,
      bilingualAudits: bilingualAudits,
      asrMergePlan: asrMergePlan,
      deliveryPackageBaseName: effectiveBaseName,
      deliveryManifest: deliveryManifest,
      deliveryBundle: deliveryBundle,
      preassembledPackage: preassembledPackage,
      roundtripDocument: document,
      bilingualTrack: bilingualTrack,
      importDiagnosticsInitialText: hasImportPreviewText
          ? importPreviewSidecarText
          : null,
      importDiagnosticsTargetDocument: hasImportPreviewText ? document : null,
      importMergeDocument: document,
      asrExistingCues: asrExistingCues,
      asrCandidates: asrCandidates,
    );
  }

  static CaptionRationalFrameRate _extractFrameRate(
    Map<String, dynamic> docJson,
  ) {
    final sequences = docJson['sequences'];
    if (sequences is List && sequences.isNotEmpty) {
      final first = sequences.first;
      if (first is Map) {
        final fps = first['frameRate'];
        if (fps is Map) {
          final n = fps['n'];
          final d = fps['d'];
          if (n is int && d is int && n > 0 && d > 0) {
            return CaptionRationalFrameRate(numerator: n, denominator: d);
          }
        }
      }
    }
    return CaptionRationalFrameRate(numerator: 30000, denominator: 1001);
  }

  static int _qToMicros(Q value) => ((value.n * BigInt.from(1000000)) ~/ value.d).toInt();

  static String _extractProjectLabel(Map<String, dynamic> docJson) {
    final title = docJson['title'];
    if (title is String && title.trim().isNotEmpty) {
      return title.trim();
    }
    final projectId = docJson['id'];
    if (projectId is String && projectId.trim().isNotEmpty) {
      return projectId.trim();
    }
    return 'studio_captions';
  }

  static String _sanitizeBaseName(String raw) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? 'studio_captions' : cleaned;
  }
}
