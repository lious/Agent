/// Deterministic audio finisher-bake planner.
/// Web-safe: no dart:io.
library;

import '../apad/apad.dart';
import '../dynaudnorm/dynaudnorm.dart';
import 'finisher_bake_error.dart';
import 'finisher_bake_filter.dart';
import 'finisher_bake_input.dart';
import 'finisher_bake_plan.dart';
import 'finisher_bake_preset.dart';
import 'finisher_bake_preset_id.dart';
import 'finisher_bake_units.dart';
import 'finisher_bake_warning.dart';

/// Plans an export-bound audio finisher bake by calling already-
/// landed [DynaudnormPlanner] / [ApadPlanner] instances and
/// rewriting their pads into a single `[aout]` endpoint.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports dart:io, never launches FFmpeg,
/// never hand-writes a second `dynaudnorm=` / `apad=` semantic,
/// never emits `loudnorm` / a bare `apad` / `enable=`, never
/// changes sample rate or channel count, never forges ASR /
/// detection timestamps, and never silently swaps dynaudnorm /
/// apad order. Illegal combinations return an empty graph with
/// [AudioFinisherBakeError.invalidBakeSpecCode]. When every
/// candidate segment is skipped the graph is empty with
/// [AudioFinisherBakeError.insufficientBakeSpecCode].
final class AudioFinisherBakePlanner {
  const AudioFinisherBakePlanner({
    this.dynaudnormPlanner = const DynaudnormPlanner(),
    this.apadPlanner = const ApadPlanner(),
  });

  final DynaudnormPlanner dynaudnormPlanner;
  final ApadPlanner apadPlanner;

  /// Plan a bake from [input] and an optional catalogued bake
  /// preset. When both [preset] and [presetId] are omitted, the
  /// caller must supply [AudioFinisherBakeInput.segmentPresetIds].
  /// A missing segment list with no preset is
  /// [AudioFinisherBakeError.insufficientBakeSpecCode].
  AudioFinisherBakePlan plan({
    required AudioFinisherBakeInput input,
    AudioFinisherBakePreset? preset,
    AudioFinisherBakePresetId? presetId,
    String? bakePresetId,
  }) {
    if (preset != null &&
        bakePresetId != null &&
        preset.id.id != bakePresetId) {
      throw ArgumentError.value(
        bakePresetId,
        'bakePresetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    if (presetId != null &&
        bakePresetId != null &&
        presetId.id != bakePresetId) {
      throw ArgumentError.value(
        bakePresetId,
        'bakePresetId',
        'must match presetId.id ${presetId.id}',
      );
    }
    final explicitlySelectedPreset =
        preset != null || presetId != null || bakePresetId != null;
    AudioFinisherBakePreset? target;
    if (explicitlySelectedPreset) {
      try {
        if (preset != null) {
          target = preset;
        } else if (presetId != null) {
          target = AudioFinisherBakePreset.byId(presetId);
        } else {
          target = AudioFinisherBakePreset.fromId(bakePresetId!);
        }
      } on ArgumentError {
        final unknown = bakePresetId ?? presetId?.id ?? preset?.id.id ?? '';
        return _empty(
          target: AudioFinisherBakePreset.audioBakeDynaudnormMildThenApad1s,
          input: input,
          requested: input.segmentPresetIds ?? const <String>[],
          skipped: const <String>[],
          warnings: const <AudioFinisherBakeWarning>[],
          error: AudioFinisherBakeError.invalidBakeSpec(
            detailZh: '未知烘焙预设 “$unknown”',
            detailEn: 'unknown bake preset "$unknown"',
          ),
        );
      }
    }

    final geometryError = _geometryError(input);
    if (geometryError != null) {
      return _empty(
        target: target ??
            AudioFinisherBakePreset.audioBakeDynaudnormMildThenApad1s,
        input: input,
        requested: input.segmentPresetIds ??
            target?.segmentPresetIds ??
            const <String>[],
        skipped: const <String>[],
        warnings: const <AudioFinisherBakeWarning>[],
        error: geometryError,
      );
    }

    if (target != null && target.reportsOnly) {
      return _empty(
        target: target,
        input: input,
        requested: const <String>[],
        skipped: const <String>[],
        warnings: <AudioFinisherBakeWarning>[
          AudioFinisherBakeWarning.reportOnlyNoFilter(
            sourceDurationSec: input.durationSec,
            channelCount: input.channelCount,
          ),
        ],
        error: null,
      );
    }

    final requested = _resolveRequestedSegments(
      input: input,
      preset: target,
    );
    if (requested == null) {
      return _empty(
        target: target ??
            AudioFinisherBakePreset.audioBakeDynaudnormMildThenApad1s,
        input: input,
        requested: const <String>[],
        skipped: const <String>[],
        warnings: const <AudioFinisherBakeWarning>[],
        error: AudioFinisherBakeError.insufficientBakeSpec(
          requested: const <String>[],
          skipped: const <String>[],
        ),
      );
    }

    final orderError = _validateSegmentOrder(requested);
    if (orderError != null) {
      return _empty(
        target: target ??
            AudioFinisherBakePreset.audioBakeDynaudnormMildThenApad1s,
        input: input,
        requested: requested,
        skipped: const <String>[],
        warnings: const <AudioFinisherBakeWarning>[],
        error: AudioFinisherBakeError.invalidBakeSpec(
          detailZh: orderError.$1,
          detailEn: orderError.$2,
        ),
      );
    }

    final warnings = <AudioFinisherBakeWarning>[];
    final pending = <_PendingSegment>[];
    final skipped = <String>[];
    var expectedDurationSec = input.durationSec;

    for (final segmentId in requested) {
      AudioFinisherBakeSegmentFamily? family;
      try {
        family = tryResolveAudioFinisherBakeSegmentFamily(segmentId);
      } on ArgumentError {
        return _empty(
          target: target ??
              AudioFinisherBakePreset.audioBakeDynaudnormMildThenApad1s,
          input: input,
          requested: requested,
          skipped: skipped,
          warnings: warnings,
          error: AudioFinisherBakeError.invalidBakeSpec(
            detailZh: '未知或禁止的混音烘焙段 “$segmentId”',
            detailEn: 'unknown or forbidden audio bake segment "$segmentId"',
          ),
        );
      }
      if (family == null) {
        skipped.add(segmentId);
        warnings.add(
          AudioFinisherBakeWarning.segmentSkipped(
            segmentId: segmentId,
            reasonZh: '仅报告',
            reasonEn: 'report_only',
          ),
        );
        continue;
      }

      final child = _planChildSegment(
        family: family,
        segmentId: segmentId,
        input: input,
      );
      if (!_isAppliedChild(child)) {
        skipped.add(segmentId);
        warnings.add(
          AudioFinisherBakeWarning.segmentSkipped(
            segmentId: segmentId,
            reasonZh:
                '空图/不足规格/失败（ok=${child.ok}, reportOnly=${child.reportOnly}）',
            reasonEn:
                'empty / insufficient / failed (ok=${child.ok}, reportOnly=${child.reportOnly})',
          ),
        );
        continue;
      }
      pending.add(
        _PendingSegment(
          segmentId: segmentId,
          family: family,
          sourceGraph: child.filterGraph,
          childOutputLabel: child.outputLabel,
          expectedOutputDurationSec: child.expectedOutputDurationSec,
        ),
      );
      if (family == AudioFinisherBakeSegmentFamily.apad) {
        expectedDurationSec = child.expectedOutputDurationSec;
      }
    }

    if (pending.isEmpty) {
      return _empty(
        target: target ??
            AudioFinisherBakePreset.audioBakeDynaudnormMildThenApad1s,
        input: input,
        requested: requested,
        skipped: skipped,
        warnings: warnings,
        error: AudioFinisherBakeError.insufficientBakeSpec(
          requested: requested,
          skipped: skipped,
        ),
      );
    }

    final rewritten = <AudioFinisherBakeSegment>[];
    final parts = <String>[];
    for (var i = 0; i < pending.length; i++) {
      final item = pending[i];
      final inputPad = i == 0
          ? '${input.inputIndex}:$audioFinisherBakeInputStreamKind'
          : audioFinisherBakeIntermediatePad(i - 1);
      final outputPad = i == pending.length - 1
          ? audioFinisherBakeOutputPad
          : audioFinisherBakeIntermediatePad(i);
      final piece = rewriteAudioFinisherBakePads(
        sourceGraph: item.sourceGraph,
        childOutputLabel: item.childOutputLabel,
        inputPad: inputPad,
        outputPad: outputPad,
      );
      parts.add(piece);
      rewritten.add(
        AudioFinisherBakeSegment(
          segmentPresetId: item.segmentId,
          family: item.family,
          sourceFilterGraph: item.sourceGraph,
          rewrittenFilterGraph: piece,
        ),
      );
    }

    final carrier = target ??
        AudioFinisherBakePreset.audioBakeDynaudnormMildThenApad1s;
    return AudioFinisherBakePlan(
      preset: carrier,
      input: input,
      requestedSegmentPresetIds: requested,
      appliedSegmentPresetIds: [
        for (final item in rewritten) item.segmentPresetId,
      ],
      skippedSegmentPresetIds: skipped,
      segments: rewritten,
      warnings: warnings,
      filter: AudioFinisherBakeFilterSpec.applied(parts.join(';')),
      expectedOutputDurationSec: expectedDurationSec,
      error: null,
    );
  }

  /// Convenience: plan one of the catalogued bake-chain presets by id.
  AudioFinisherBakePlan planPreset(
    AudioFinisherBakePresetId presetId, {
    required double durationSec,
    int sampleRateHz = audioFinisherBakeDefaultSampleRateHz,
    int channelCount = audioFinisherBakeDefaultChannelCount,
    int inputIndex = 0,
    List<String>? segmentPresetIds,
  }) {
    return plan(
      input: AudioFinisherBakeInput(
        durationSec: durationSec,
        sampleRateHz: sampleRateHz,
        channelCount: channelCount,
        inputIndex: inputIndex,
        segmentPresetIds: segmentPresetIds,
      ),
      presetId: presetId,
    );
  }

  List<String>? _resolveRequestedSegments({
    required AudioFinisherBakeInput input,
    required AudioFinisherBakePreset? preset,
  }) {
    if (input.segmentPresetIds != null) {
      return List<String>.from(input.segmentPresetIds!);
    }
    if (preset != null) {
      return List<String>.from(preset.segmentPresetIds);
    }
    return null;
  }

  (String, String)? _validateSegmentOrder(List<String> requested) {
    var seenApad = false;
    for (final segmentId in requested) {
      AudioFinisherBakeSegmentFamily? family;
      try {
        family = tryResolveAudioFinisherBakeSegmentFamily(segmentId);
      } on ArgumentError {
        // Unknown ids are handled in the main loop.
        continue;
      }
      if (family == null) continue;
      if (family == AudioFinisherBakeSegmentFamily.apad) {
        seenApad = true;
      } else if (seenApad &&
          family == AudioFinisherBakeSegmentFamily.dynaudnorm) {
        return (
          'apad 在 dynaudnorm 之前',
          'apad before dynaudnorm',
        );
      }
    }
    return null;
  }

  _ChildPlanView _planChildSegment({
    required AudioFinisherBakeSegmentFamily family,
    required String segmentId,
    required AudioFinisherBakeInput input,
  }) {
    switch (family) {
      case AudioFinisherBakeSegmentFamily.dynaudnorm:
        final plan = dynaudnormPlanner.plan(
          input: DynaudnormInput(
            durationSec: input.durationSec,
            sampleRateHz: input.sampleRateHz,
            channelCount: input.channelCount,
            inputIndex: input.inputIndex,
          ),
          presetId: DynaudnormPresetId.fromId(segmentId),
        );
        return _ChildPlanView(
          ok: !plan.hasError,
          reportOnly: plan.isReportOnly,
          appliedFilter: plan.appliesDynaudnorm,
          filterGraph: plan.filterGraph,
          outputLabel: plan.outputLabel,
          expectedOutputDurationSec: plan.expectedOutputDurationSec,
        );
      case AudioFinisherBakeSegmentFamily.apad:
        // Dynaudnorm does not change duration, so ApadPlanner still
        // receives the source program duration.
        final plan = apadPlanner.plan(
          input: ApadInput(
            durationSec: input.durationSec,
            sampleRateHz: input.sampleRateHz,
            channelCount: input.channelCount,
            inputIndex: input.inputIndex,
          ),
          presetId: ApadPresetId.fromId(segmentId),
        );
        return _ChildPlanView(
          ok: !plan.hasError,
          reportOnly: plan.isReportOnly,
          appliedFilter: plan.appliesApad,
          filterGraph: plan.filterGraph,
          outputLabel: plan.outputLabel,
          expectedOutputDurationSec: plan.expectedOutputDurationSec,
        );
    }
  }

  static AudioFinisherBakeError? _geometryError(AudioFinisherBakeInput input) {
    if (!isValidSampleRate(input.sampleRateHz)) {
      return AudioFinisherBakeError.invalidSampleRate(
        sampleRateHz: input.sampleRateHz,
      );
    }
    if (!isValidChannelCount(input.channelCount)) {
      return AudioFinisherBakeError.invalidChannelCount(
        channelCount: input.channelCount,
      );
    }
    if (!isSupportedChannelLayout(input.channelCount)) {
      return AudioFinisherBakeError.unsupportedChannelLayout(
        channelCount: input.channelCount,
      );
    }
    if (!isValidDurationSec(input.durationSec)) {
      return AudioFinisherBakeError.invalidDuration(
        durationSec: input.durationSec,
      );
    }
    if (!isValidInputIndex(input.inputIndex)) {
      return AudioFinisherBakeError.invalidInputIndex(
        inputIndex: input.inputIndex,
      );
    }
    return null;
  }

  static AudioFinisherBakePlan _empty({
    required AudioFinisherBakePreset target,
    required AudioFinisherBakeInput input,
    required List<String> requested,
    required List<String> skipped,
    required List<AudioFinisherBakeWarning> warnings,
    required AudioFinisherBakeError? error,
  }) {
    final expected = isValidDurationSec(input.durationSec)
        ? input.durationSec
        : 0.0;
    return AudioFinisherBakePlan(
      preset: target,
      input: input,
      requestedSegmentPresetIds: requested,
      appliedSegmentPresetIds: const <String>[],
      skippedSegmentPresetIds: skipped,
      segments: const <AudioFinisherBakeSegment>[],
      warnings: warnings,
      filter: AudioFinisherBakeFilterSpec.empty(),
      expectedOutputDurationSec: expected,
      error: error,
    );
  }
}

/// Rewrite a child planner's labeled short graph so it consumes
/// [inputPad] and produces [outputPad]. The child graph must end
/// with `[childOutputLabel]` (`dn_out` or `ap_out`); the filter body
/// is kept intact so the bake never invents a second
/// `dynaudnorm=` / `apad=` semantic.
String rewriteAudioFinisherBakePads({
  required String sourceGraph,
  required String childOutputLabel,
  required String inputPad,
  required String outputPad,
}) {
  final trailing = '[$childOutputLabel]';
  if (!sourceGraph.endsWith(trailing)) {
    throw ArgumentError.value(
      sourceGraph,
      'sourceGraph',
      'must end with $trailing',
    );
  }
  final open = sourceGraph.indexOf('[');
  final close = sourceGraph.indexOf(']');
  if (open != 0 || close <= open) {
    throw ArgumentError.value(
      sourceGraph,
      'sourceGraph',
      'must start with a labeled input pad',
    );
  }
  final body = sourceGraph.substring(close + 1, sourceGraph.length - trailing.length);
  return '[$inputPad]$body[$outputPad]';
}

bool _isAppliedChild(_ChildPlanView child) {
  return child.ok &&
      child.appliedFilter &&
      !child.reportOnly &&
      child.filterGraph.isNotEmpty;
}

final class _PendingSegment {
  const _PendingSegment({
    required this.segmentId,
    required this.family,
    required this.sourceGraph,
    required this.childOutputLabel,
    required this.expectedOutputDurationSec,
  });

  final String segmentId;
  final AudioFinisherBakeSegmentFamily family;
  final String sourceGraph;
  final String childOutputLabel;
  final double expectedOutputDurationSec;
}

final class _ChildPlanView {
  const _ChildPlanView({
    required this.ok,
    required this.reportOnly,
    required this.appliedFilter,
    required this.filterGraph,
    required this.outputLabel,
    required this.expectedOutputDurationSec,
  });

  final bool ok;
  final bool reportOnly;
  final bool appliedFilter;
  final String filterGraph;
  final String outputLabel;
  final double expectedOutputDurationSec;
}
