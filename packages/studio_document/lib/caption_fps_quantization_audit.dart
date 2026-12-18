import 'caption.dart';

/// Quantization rounding mode used when projecting microsecond cue boundaries
/// onto sidecar format quanta (1000us for SRT/WebVTT, 10000us for ASS).
enum CaptionQuantizationMode { nearest, floorStartCeilEnd, truncate }

/// Rational frame rate (e.g. 24000/1001 for 23.976fps, 30000/1001 for 29.97fps).
final class CaptionRationalFrameRate {
  CaptionRationalFrameRate({
    required this.numerator,
    required this.denominator,
  }) {
    if (numerator <= 0) {
      throw ArgumentError.value(numerator, 'numerator', 'must be positive');
    }
    if (denominator <= 0) {
      throw ArgumentError.value(denominator, 'denominator', 'must be positive');
    }
  }

  static final CaptionRationalFrameRate fps23976 = CaptionRationalFrameRate(
    numerator: 24000,
    denominator: 1001,
  );
  static final CaptionRationalFrameRate fps2997 = CaptionRationalFrameRate(
    numerator: 30000,
    denominator: 1001,
  );
  static final CaptionRationalFrameRate fps5994 = CaptionRationalFrameRate(
    numerator: 60000,
    denominator: 1001,
  );
  static final CaptionRationalFrameRate fps24 = CaptionRationalFrameRate(
    numerator: 24,
    denominator: 1,
  );
  static final CaptionRationalFrameRate fps30 = CaptionRationalFrameRate(
    numerator: 30,
    denominator: 1,
  );

  final int numerator;
  final int denominator;

  bool get isNonInteger => numerator % denominator != 0;

  double get fps => numerator / denominator;

  double get frameDurationUs => (denominator * 1000000.0) / numerator;

  Map<String, Object?> toJson() => {
    'numerator': numerator,
    'denominator': denominator,
    'isNonInteger': isNonInteger,
  };
}

/// Read-only cue timing input in timeline microseconds.
final class CaptionTimingCueInput {
  const CaptionTimingCueInput({
    required this.cueId,
    required this.startUs,
    required this.endUs,
  });

  final String cueId;
  final int startUs;
  final int endUs;
}

/// Per-cue quantization drift and collapse audit result for one sidecar format.
final class CaptionQuantizedCueAudit {
  const CaptionQuantizedCueAudit({
    required this.cueId,
    required this.originalStartUs,
    required this.originalEndUs,
    required this.quantizedStartUs,
    required this.quantizedEndUs,
    required this.startDriftUs,
    required this.endDriftUs,
    required this.durationDriftUs,
    required this.collapsed,
    required this.exceededDriftBudget,
  });

  final String cueId;
  final int originalStartUs;
  final int originalEndUs;
  final int quantizedStartUs;
  final int quantizedEndUs;
  final int startDriftUs;
  final int endDriftUs;
  final int durationDriftUs;
  final bool collapsed;
  final bool exceededDriftBudget;

  Map<String, Object?> toJson() => {
    'cueId': cueId,
    'originalStartUs': originalStartUs,
    'originalEndUs': originalEndUs,
    'quantizedStartUs': quantizedStartUs,
    'quantizedEndUs': quantizedEndUs,
    'startDriftUs': startDriftUs,
    'endDriftUs': endDriftUs,
    'durationDriftUs': durationDriftUs,
    'collapsed': collapsed,
    'exceededDriftBudget': exceededDriftBudget,
  };
}

/// Per-format sidecar timecode quantization & drift budget audit result.
final class CaptionFormatQuantizationAudit {
  CaptionFormatQuantizationAudit({
    required this.format,
    required this.quantumUs,
    required this.ready,
    required List<String> blockingIssues,
    required this.maxStartDriftUs,
    required this.maxEndDriftUs,
    required this.maxDurationDriftUs,
    required List<String> collapsedCueIds,
    required List<String> inducedOverlapPairs,
    required List<String> budgetExceededCueIds,
    required List<CaptionQuantizedCueAudit> cueAudits,
    required this.zeroDriftExact,
  }) : blockingIssues = List.unmodifiable(blockingIssues),
       collapsedCueIds = List.unmodifiable(collapsedCueIds),
       inducedOverlapPairs = List.unmodifiable(inducedOverlapPairs),
       budgetExceededCueIds = List.unmodifiable(budgetExceededCueIds),
       cueAudits = List.unmodifiable(cueAudits);

  final CaptionFormat format;
  final int quantumUs;
  final bool ready;
  final List<String> blockingIssues;
  final int maxStartDriftUs;
  final int maxEndDriftUs;
  final int maxDurationDriftUs;
  final List<String> collapsedCueIds;
  final List<String> inducedOverlapPairs;
  final List<String> budgetExceededCueIds;
  final List<CaptionQuantizedCueAudit> cueAudits;
  final bool zeroDriftExact;

  Map<String, Object?> toJson() => {
    'format': format.name,
    'quantumUs': quantumUs,
    'ready': ready,
    'blockingIssues': blockingIssues,
    'maxStartDriftUs': maxStartDriftUs,
    'maxEndDriftUs': maxEndDriftUs,
    'maxDurationDriftUs': maxDurationDriftUs,
    'collapsedCueIds': collapsedCueIds,
    'inducedOverlapPairs': inducedOverlapPairs,
    'budgetExceededCueIds': budgetExceededCueIds,
    'cueAudits': [for (final c in cueAudits) c.toJson()],
    'zeroDriftExact': zeroDriftExact,
  };
}

/// Deterministic cross-format timecode quantization & drift budget audit report.
///
/// Standalone sidecar export audit only: captions are never burned into MP4
/// or preview frames, user timings are never silently mutated, and arbitrary
/// ASS roundtrip is never claimed to be lossless.
final class CaptionFpsQuantizationAuditReport {
  CaptionFpsQuantizationAuditReport({
    required this.frameRate,
    required this.mode,
    required this.maxAllowedDriftUs,
    required List<CaptionFormatQuantizationAudit> formats,
  }) : formats = List.unmodifiable(formats);

  static const String schemaVersion = 'studio.captionFpsQuantizationAudit.v1';

  String get schema => schemaVersion;
  final CaptionRationalFrameRate frameRate;
  final CaptionQuantizationMode mode;
  final int maxAllowedDriftUs;
  final List<CaptionFormatQuantizationAudit> formats;

  bool get isNonIntegerFrameRate => frameRate.isNonInteger;
  bool get neverBurnsInCaptions => true;
  bool get arbitraryAssLosslessClaimed => false;
  bool get verifiedOnLinuxOnly => true;

  Map<String, Object?> toJson() => {
    'schema': schema,
    'frameRate': frameRate.toJson(),
    'isNonIntegerFrameRate': isNonIntegerFrameRate,
    'mode': mode.name,
    'maxAllowedDriftUs': maxAllowedDriftUs,
    'formats': [for (final f in formats) f.toJson()],
    'neverBurnsInCaptions': neverBurnsInCaptions,
    'arbitraryAssLosslessClaimed': arbitraryAssLosslessClaimed,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
  };
}

/// Audits microsecond-to-sidecar timecode quantization drift, zero-duration
/// cue collapse, and quantization-induced overlaps across requested formats.
CaptionFpsQuantizationAuditReport auditCaptionFpsQuantization({
  required CaptionRationalFrameRate frameRate,
  required List<CaptionTimingCueInput> cues,
  required List<CaptionFormat> formats,
  int maxAllowedDriftUs = 5000,
  CaptionQuantizationMode mode = CaptionQuantizationMode.nearest,
}) {
  if (formats.isEmpty) {
    throw ArgumentError.value(formats, 'formats', 'must not be empty');
  }
  if (maxAllowedDriftUs < 0) {
    throw ArgumentError.value(
      maxAllowedDriftUs,
      'maxAllowedDriftUs',
      'must be non-negative',
    );
  }

  final seenIds = <String>{};
  for (final cue in cues) {
    final trimmed = cue.cueId.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(cue.cueId, 'cue.cueId', 'must not be empty');
    }
    if (!seenIds.add(trimmed)) {
      throw ArgumentError.value(
        cue.cueId,
        'cue.cueId',
        'duplicate cueId: $trimmed',
      );
    }
    if (cue.startUs < 0) {
      throw ArgumentError.value(
        cue.startUs,
        'cue.startUs',
        'must be non-negative',
      );
    }
    if (cue.endUs <= cue.startUs) {
      throw ArgumentError.value(
        cue.endUs,
        'cue.endUs',
        'must be strictly greater than startUs',
      );
    }
  }

  final orderedCues = List<CaptionTimingCueInput>.from(cues)
    ..sort((a, b) {
      final byStart = a.startUs.compareTo(b.startUs);
      if (byStart != 0) return byStart;
      final byEnd = a.endUs.compareTo(b.endUs);
      if (byEnd != 0) return byEnd;
      return a.cueId.compareTo(b.cueId);
    });

  final uniqueFormats = <CaptionFormat>{...formats}.toList()
    ..sort((a, b) => a.index.compareTo(b.index));

  final formatAudits = <CaptionFormatQuantizationAudit>[
    for (final format in uniqueFormats)
      _auditFormat(
        format: format,
        orderedCues: orderedCues,
        maxAllowedDriftUs: maxAllowedDriftUs,
        mode: mode,
      ),
  ];

  return CaptionFpsQuantizationAuditReport(
    frameRate: frameRate,
    mode: mode,
    maxAllowedDriftUs: maxAllowedDriftUs,
    formats: formatAudits,
  );
}

int _quantumForFormat(CaptionFormat format) => switch (format) {
  CaptionFormat.srt => 1000,
  CaptionFormat.vtt => 1000,
  CaptionFormat.ass => 10000,
};

int _quantizeStart(int us, int quantumUs, CaptionQuantizationMode mode) =>
    switch (mode) {
      CaptionQuantizationMode.nearest =>
        ((us + (quantumUs ~/ 2)) ~/ quantumUs) * quantumUs,
      CaptionQuantizationMode.floorStartCeilEnd => (us ~/ quantumUs) * quantumUs,
      CaptionQuantizationMode.truncate => (us ~/ quantumUs) * quantumUs,
    };

int _quantizeEnd(int us, int quantumUs, CaptionQuantizationMode mode) =>
    switch (mode) {
      CaptionQuantizationMode.nearest =>
        ((us + (quantumUs ~/ 2)) ~/ quantumUs) * quantumUs,
      CaptionQuantizationMode.floorStartCeilEnd =>
        ((us + quantumUs - 1) ~/ quantumUs) * quantumUs,
      CaptionQuantizationMode.truncate => (us ~/ quantumUs) * quantumUs,
    };

CaptionFormatQuantizationAudit _auditFormat({
  required CaptionFormat format,
  required List<CaptionTimingCueInput> orderedCues,
  required int maxAllowedDriftUs,
  required CaptionQuantizationMode mode,
}) {
  final quantumUs = _quantumForFormat(format);
  final cueAudits = <CaptionQuantizedCueAudit>[];
  final blockingIssues = <String>[];
  final collapsedCueIds = <String>[];
  final inducedOverlapPairs = <String>[];
  final budgetExceededCueIds = <String>[];

  var maxStartDrift = 0;
  var maxEndDrift = 0;
  var maxDurationDrift = 0;

  for (final cue in orderedCues) {
    final qStart = _quantizeStart(cue.startUs, quantumUs, mode);
    final qEnd = _quantizeEnd(cue.endUs, quantumUs, mode);
    final startDrift = (qStart - cue.startUs).abs();
    final endDrift = (qEnd - cue.endUs).abs();
    final origDuration = cue.endUs - cue.startUs;
    final quantDuration = qEnd - qStart;
    final durationDrift = (quantDuration - origDuration).abs();
    final collapsed = qEnd <= qStart;
    final exceeded =
        startDrift > maxAllowedDriftUs || endDrift > maxAllowedDriftUs;

    if (startDrift > maxStartDrift) maxStartDrift = startDrift;
    if (endDrift > maxEndDrift) maxEndDrift = endDrift;
    if (durationDrift > maxDurationDrift) maxDurationDrift = durationDrift;

    if (collapsed) {
      collapsedCueIds.add(cue.cueId);
      blockingIssues.add('CAPTION_QUANTIZATION_COLLAPSED_CUE:${cue.cueId}');
    }
    if (exceeded) {
      budgetExceededCueIds.add(cue.cueId);
      blockingIssues.add(
        'CAPTION_QUANTIZATION_DRIFT_BUDGET_EXCEEDED:${cue.cueId}',
      );
    }

    cueAudits.add(
      CaptionQuantizedCueAudit(
        cueId: cue.cueId,
        originalStartUs: cue.startUs,
        originalEndUs: cue.endUs,
        quantizedStartUs: qStart,
        quantizedEndUs: qEnd,
        startDriftUs: startDrift,
        endDriftUs: endDrift,
        durationDriftUs: durationDrift,
        collapsed: collapsed,
        exceededDriftBudget: exceeded,
      ),
    );
  }

  for (var i = 0; i + 1 < cueAudits.length; i++) {
    final prev = cueAudits[i];
    final next = cueAudits[i + 1];
    final originallyNonOverlapping = prev.originalEndUs <= next.originalStartUs;
    final quantizedOverlaps = prev.quantizedEndUs > next.quantizedStartUs;
    if (originallyNonOverlapping && quantizedOverlaps) {
      final pair = '${prev.cueId}->${next.cueId}';
      inducedOverlapPairs.add(pair);
      blockingIssues.add('CAPTION_QUANTIZATION_INDUCED_OVERLAP:$pair');
    }
  }

  blockingIssues.sort();
  collapsedCueIds.sort();
  inducedOverlapPairs.sort();
  budgetExceededCueIds.sort();

  final ready = blockingIssues.isEmpty;
  final zeroDriftExact = ready && maxStartDrift == 0 && maxEndDrift == 0;

  return CaptionFormatQuantizationAudit(
    format: format,
    quantumUs: quantumUs,
    ready: ready,
    blockingIssues: blockingIssues,
    maxStartDriftUs: maxStartDrift,
    maxEndDriftUs: maxEndDrift,
    maxDurationDriftUs: maxDurationDrift,
    collapsedCueIds: collapsedCueIds,
    inducedOverlapPairs: inducedOverlapPairs,
    budgetExceededCueIds: budgetExceededCueIds,
    cueAudits: cueAudits,
    zeroDriftExact: zeroDriftExact,
  );
}
