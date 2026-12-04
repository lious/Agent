/// Planner input: already-aligned segments (or cut points) and
/// optional fade / seam-measurement overrides. Web-safe: no dart:io.
library;

import 'edit_join_smooth_fade_curve.dart';
import 'edit_join_smooth_segment.dart';
import 'edit_join_smooth_units.dart';

/// Everything [EditJoinSmoothPlanner] needs to compile a join graph.
/// The planner never reads the clock, never uses a RNG, and never
/// opens media. Optional [measuredSeamPeaks] / [measuredSeamClicks]
/// are already-measured linear values, one per join (length
/// `segments.length - 1`); the planner will not invent them.
final class EditJoinSmoothInput {
  EditJoinSmoothInput({
    required List<EditJoinSmoothSegment> segments,
    int? sampleRateHz,
    double? requestedCrossfadeSec,
    this.fadeCurve,
    List<double?>? measuredSeamPeaks,
    List<double?>? measuredSeamClicks,
  }) : segments = List<EditJoinSmoothSegment>.unmodifiable(segments),
       sampleRateHz = requireSampleRate(
         sampleRateHz ?? editJoinSmoothDefaultSampleRateHz,
       ),
       requestedCrossfadeSec = requestedCrossfadeSec == null
           ? null
           : canonicalizeEditJoinSmoothDouble(requestedCrossfadeSec),
       measuredSeamPeaks = List<double?>.unmodifiable(
         measuredSeamPeaks ?? const <double?>[],
       ),
       measuredSeamClicks = List<double?>.unmodifiable(
         measuredSeamClicks ?? const <double?>[],
       ) {
    _validate();
  }

  /// Two already-aligned PCM / clip windows on separate FFmpeg
  /// inputs (`[0:a]` and `[1:a]`).
  factory EditJoinSmoothInput.twoWindows({
    required double incomingDurationSec,
    required double outgoingDurationSec,
    int? sampleRateHz,
    double? requestedCrossfadeSec,
    EditJoinSmoothFadeCurve? fadeCurve,
    List<double?>? measuredSeamPeaks,
    List<double?>? measuredSeamClicks,
    String incomingId = 'incoming',
    String outgoingId = 'outgoing',
  }) {
    return EditJoinSmoothInput(
      segments: [
        EditJoinSmoothSegment(
          id: incomingId,
          durationSec: incomingDurationSec,
          inputIndex: 0,
        ),
        EditJoinSmoothSegment(
          id: outgoingId,
          durationSec: outgoingDurationSec,
          inputIndex: 1,
        ),
      ],
      sampleRateHz: sampleRateHz,
      requestedCrossfadeSec: requestedCrossfadeSec,
      fadeCurve: fadeCurve,
      measuredSeamPeaks: measuredSeamPeaks,
      measuredSeamClicks: measuredSeamClicks,
    );
  }

  /// Split a single bed at already-aligned [cutPointsSec] (strictly
  /// increasing, all inside `(0, bedDurationSec)`). Every slice
  /// shares [inputIndex] and carries `atrim` source bounds.
  factory EditJoinSmoothInput.fromCutPoints({
    required double bedDurationSec,
    required List<double> cutPointsSec,
    int inputIndex = 0,
    int? sampleRateHz,
    double? requestedCrossfadeSec,
    EditJoinSmoothFadeCurve? fadeCurve,
    List<double?>? measuredSeamPeaks,
    List<double?>? measuredSeamClicks,
  }) {
    requireFinite(bedDurationSec, 'bedDurationSec');
    requireInRange(
      bedDurationSec,
      'bedDurationSec',
      editJoinSmoothEpsilon,
      editJoinSmoothTimeMax,
    );
    if (cutPointsSec.isEmpty) {
      throw ArgumentError.value(
        cutPointsSec,
        'cutPointsSec',
        'must contain at least one cut',
      );
    }
    final cuts = <double>[];
    var previous = 0.0;
    for (var i = 0; i < cutPointsSec.length; i++) {
      final cut = canonicalizeEditJoinSmoothDouble(cutPointsSec[i]);
      requireInRange(
        cut,
        'cutPointsSec[$i]',
        editJoinSmoothEpsilon,
        bedDurationSec,
      );
      if (cut <= previous + editJoinSmoothEpsilon) {
        throw ArgumentError.value(
          cut,
          'cutPointsSec[$i]',
          'cuts must be strictly increasing and inside the bed',
        );
      }
      if (bedDurationSec - cut <= editJoinSmoothEpsilon) {
        throw ArgumentError.value(
          cut,
          'cutPointsSec[$i]',
          'must be < bedDurationSec',
        );
      }
      cuts.add(cut);
      previous = cut;
    }
    final edges = <double>[
      0.0,
      ...cuts,
      canonicalizeEditJoinSmoothDouble(bedDurationSec),
    ];
    final segments = <EditJoinSmoothSegment>[
      for (var i = 0; i < edges.length - 1; i++)
        EditJoinSmoothSegment(
          id: 'seg$i',
          durationSec: edges[i + 1] - edges[i],
          inputIndex: inputIndex,
          sourceStartSec: edges[i],
          sourceEndSec: edges[i + 1],
        ),
    ];
    return EditJoinSmoothInput(
      segments: segments,
      sampleRateHz: sampleRateHz,
      requestedCrossfadeSec: requestedCrossfadeSec,
      fadeCurve: fadeCurve,
      measuredSeamPeaks: measuredSeamPeaks,
      measuredSeamClicks: measuredSeamClicks,
    );
  }

  static const jsonKeys = <String>[
    'sampleRateHz',
    'requestedCrossfadeSec',
    'fadeCurve',
    'segments',
    'measuredSeamPeaks',
    'measuredSeamClicks',
  ];

  /// Adjacent editorial segments; there is one join between each
  /// consecutive pair. At least two are required.
  final List<EditJoinSmoothSegment> segments;

  final int sampleRateHz;

  /// Optional caller override for the per-join overlap, in seconds.
  /// Ignored (with a warning) by the hard-cut report preset.
  final double? requestedCrossfadeSec;

  /// Optional caller override for the fade curve.
  final EditJoinSmoothFadeCurve? fadeCurve;

  /// Already-measured linear seam peaks, one per join. Empty when
  /// unmeasured. A shorter list is treated as trailing nulls.
  final List<double?> measuredSeamPeaks;

  /// Already-measured linear seam clicks (max absolute first
  /// difference), one per join. Empty when unmeasured.
  final List<double?> measuredSeamClicks;

  /// Number of editorial joins (`segments.length - 1`).
  int get joinCount => segments.length - 1;

  double? measuredSeamPeakAt(int index) =>
      index >= 0 && index < measuredSeamPeaks.length
      ? measuredSeamPeaks[index]
      : null;

  double? measuredSeamClickAt(int index) =>
      index >= 0 && index < measuredSeamClicks.length
      ? measuredSeamClicks[index]
      : null;

  void _validate() {
    if (segments.length < 2) {
      throw ArgumentError.value(
        segments,
        'segments',
        'must contain at least two windows to join',
      );
    }
    final ids = <String>{};
    for (var i = 0; i < segments.length; i++) {
      final id = segments[i].id;
      if (!ids.add(id)) {
        throw ArgumentError.value(id, 'segments[$i].id', 'must be unique');
      }
    }
    final requested = requestedCrossfadeSec;
    if (requested != null) {
      requireInRange(
        requested,
        'requestedCrossfadeSec',
        editJoinSmoothCrossfadeAbsMin,
        editJoinSmoothCrossfadeAbsMax,
      );
    }
    _validateMeasurements(measuredSeamPeaks, 'measuredSeamPeaks');
    _validateMeasurements(measuredSeamClicks, 'measuredSeamClicks');
  }

  void _validateMeasurements(List<double?> values, String name) {
    if (values.length > joinCount) {
      throw ArgumentError.value(
        values,
        name,
        'must not be longer than the join count ($joinCount)',
      );
    }
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      if (value == null) continue;
      requireInRange(
        value,
        '$name[$i]',
        editJoinSmoothPeakAbsMin,
        editJoinSmoothPeakAbsMax,
      );
    }
  }

  Map<String, Object?> toJson() => {
    'sampleRateHz': sampleRateHz,
    'requestedCrossfadeSec': requestedCrossfadeSec,
    'fadeCurve': fadeCurve?.id,
    'segments': [for (final segment in segments) segment.toJson()],
    'measuredSeamPeaks': <Object?>[
      for (final value in measuredSeamPeaks)
        value == null ? null : canonicalizeEditJoinSmoothDouble(value),
    ],
    'measuredSeamClicks': <Object?>[
      for (final value in measuredSeamClicks)
        value == null ? null : canonicalizeEditJoinSmoothDouble(value),
    ],
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static EditJoinSmoothInput fromJson(Map<String, Object?> json) {
    final curveId = optionalJsonStringArg(json, 'fadeCurve');
    return EditJoinSmoothInput(
      sampleRateHz: optionalJsonIntArg(json, 'sampleRateHz'),
      requestedCrossfadeSec: optionalJsonFiniteArg(
        json,
        'requestedCrossfadeSec',
      ),
      fadeCurve: curveId == null
          ? null
          : EditJoinSmoothFadeCurve.fromId(curveId),
      segments: mapJsonObjectList(
        json,
        'segments',
        EditJoinSmoothSegment.fromJson,
      ),
      measuredSeamPeaks: json.containsKey('measuredSeamPeaks')
          ? requireJsonNullableDoubleListArg(json, 'measuredSeamPeaks')
          : const <double?>[],
      measuredSeamClicks: json.containsKey('measuredSeamClicks')
          ? requireJsonNullableDoubleListArg(json, 'measuredSeamClicks')
          : const <double?>[],
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! EditJoinSmoothInput) return false;
    if (other.sampleRateHz != sampleRateHz ||
        other.requestedCrossfadeSec != requestedCrossfadeSec ||
        other.fadeCurve != fadeCurve ||
        other.segments.length != segments.length ||
        other.measuredSeamPeaks.length != measuredSeamPeaks.length ||
        other.measuredSeamClicks.length != measuredSeamClicks.length) {
      return false;
    }
    for (var i = 0; i < segments.length; i++) {
      if (other.segments[i] != segments[i]) return false;
    }
    for (var i = 0; i < measuredSeamPeaks.length; i++) {
      if (other.measuredSeamPeaks[i] != measuredSeamPeaks[i]) return false;
    }
    for (var i = 0; i < measuredSeamClicks.length; i++) {
      if (other.measuredSeamClicks[i] != measuredSeamClicks[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    sampleRateHz,
    requestedCrossfadeSec,
    fadeCurve,
    Object.hashAll(segments),
    Object.hashAll(measuredSeamPeaks),
    Object.hashAll(measuredSeamClicks),
  );
}
