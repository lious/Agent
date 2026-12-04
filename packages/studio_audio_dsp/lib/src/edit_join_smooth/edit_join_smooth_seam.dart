/// Pure-Dart unsmoothed-seam peak / click inspector.
/// Web-safe: no dart:io.
library;

import 'edit_join_smooth_units.dart';

/// Peak absolute amplitude and peak sample-to-sample jump around an
/// unsmoothed join of two already-provided PCM windows.
///
/// The inspector never opens a file, never invents samples, and does
/// not apply a fade. A hard polarity flip at full scale yields a
/// click of 2.0; a continuous tone yields a much smaller click equal
/// to the per-sample sine delta.
final class EditJoinSmoothSeamReport {
  EditJoinSmoothSeamReport({
    required this.peak,
    required this.click,
    required this.windowSamples,
    required this.sampleRateHz,
    required this.windowSec,
  }) {
    requireInRange(
      peak,
      'peak',
      editJoinSmoothPeakAbsMin,
      editJoinSmoothPeakAbsMax,
    );
    requireInRange(
      click,
      'click',
      editJoinSmoothPeakAbsMin,
      editJoinSmoothPeakAbsMax,
    );
    requireSampleRate(sampleRateHz);
    requireInRange(
      windowSec,
      'windowSec',
      editJoinSmoothSeamWindowAbsMin,
      editJoinSmoothSeamWindowAbsMax,
    );
    if (windowSamples < 1) {
      throw ArgumentError.value(windowSamples, 'windowSamples', 'must be >= 1');
    }
  }

  static const jsonKeys = <String>[
    'peak',
    'click',
    'windowSamples',
    'sampleRateHz',
    'windowSec',
  ];

  /// Max absolute sample in the inspected window (linear).
  final double peak;

  /// Max absolute first difference, including the join sample
  /// (linear). This is the click metric used by the E2E.
  final double click;

  final int windowSamples;
  final int sampleRateHz;
  final double windowSec;

  Map<String, Object?> toJson() => {
    'peak': peak,
    'click': click,
    'windowSamples': windowSamples,
    'sampleRateHz': sampleRateHz,
    'windowSec': windowSec,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static EditJoinSmoothSeamReport fromJson(Map<String, Object?> json) {
    return EditJoinSmoothSeamReport(
      peak: requireJsonFiniteArg(json, 'peak'),
      click: requireJsonFiniteArg(json, 'click'),
      windowSamples: requireJsonIntArg(json, 'windowSamples'),
      sampleRateHz: requireJsonIntArg(json, 'sampleRateHz'),
      windowSec: requireJsonFiniteArg(json, 'windowSec'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EditJoinSmoothSeamReport &&
        other.peak == peak &&
        other.click == click &&
        other.windowSamples == windowSamples &&
        other.sampleRateHz == sampleRateHz &&
        other.windowSec == windowSec;
  }

  @override
  int get hashCode =>
      Object.hash(peak, click, windowSamples, sampleRateHz, windowSec);
}

/// Inspect the unsmoothed join of [incomingSamples] (left / outgoing
/// end of the incoming clip) and [outgoingSamples] (right / start of
/// the outgoing clip). Only the last / first [windowSec] of each
/// side is read. Both lists must be non-empty.
EditJoinSmoothSeamReport inspectEditJoinSmoothSeam({
  required List<double> incomingSamples,
  required List<double> outgoingSamples,
  required int sampleRateHz,
  double windowSec = editJoinSmoothDefaultSeamWindowSec,
}) {
  requireSampleRate(sampleRateHz);
  requireInRange(
    windowSec,
    'windowSec',
    editJoinSmoothSeamWindowAbsMin,
    editJoinSmoothSeamWindowAbsMax,
  );
  if (incomingSamples.isEmpty) {
    throw ArgumentError.value(
      incomingSamples,
      'incomingSamples',
      'must not be empty',
    );
  }
  if (outgoingSamples.isEmpty) {
    throw ArgumentError.value(
      outgoingSamples,
      'outgoingSamples',
      'must not be empty',
    );
  }
  final windowSamples = durationToSamples(
    windowSec,
    sampleRateHz,
  ).clamp(1, editJoinSmoothSampleCountMax);
  final leftCount = incomingSamples.length < windowSamples
      ? incomingSamples.length
      : windowSamples;
  final rightCount = outgoingSamples.length < windowSamples
      ? outgoingSamples.length
      : windowSamples;
  final joined = <double>[
    ...incomingSamples.sublist(incomingSamples.length - leftCount),
    ...outgoingSamples.sublist(0, rightCount),
  ];
  var peak = 0.0;
  for (final sample in joined) {
    requireFinite(sample, 'pcm');
    final abs = sample.abs();
    if (abs > peak) peak = abs;
  }
  var click = 0.0;
  for (var i = 1; i < joined.length; i++) {
    final delta = (joined[i] - joined[i - 1]).abs();
    if (delta > click) click = delta;
  }
  return EditJoinSmoothSeamReport(
    peak: canonicalizeEditJoinSmoothDouble(peak),
    click: canonicalizeEditJoinSmoothDouble(click),
    windowSamples: windowSamples,
    sampleRateHz: sampleRateHz,
    windowSec: canonicalizeEditJoinSmoothDouble(windowSec),
  );
}
