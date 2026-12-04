/// Deterministic generic A/V delay planner.
/// Web-safe: no dart:io.
library;

import 'av_delay_error.dart';
import 'av_delay_filter.dart';
import 'av_delay_input.dart';
import 'av_delay_plan.dart';
import 'av_delay_preset.dart';
import 'av_delay_preset_id.dart';
import 'av_delay_units.dart';
import 'av_delay_warning.dart';

/// Plans a program-level `adelay` pass (or a report-only / all-zero /
/// negative-delay no-op) on a single audio stream.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports dart:io, never emits
/// `acrossfade` / `afade` / `adeclick` / `adeclip` / `loudnorm` /
/// `highpass` / `limiter` / room-tone bed filters, never forges A/V
/// offset detection timestamps, never invents an `atrim`+pad
/// substitute for negative delay, and never silently emits a no-op
/// `adelay=0` as a successful "already aligned" apply path.
/// Out-of-range positive delays are clamped to
/// [avDelayMsMin]..[avDelayMsMax] with [AvDelayWarning.delayClampedCode].
/// Negative delays return an empty graph with
/// [AvDelayError.negativeDelayUnsupportedCode].
final class AvDelayPlanner {
  const AvDelayPlanner();

  /// Plan an A/V delay from [input] and an optional preset.
  ///
  /// When [preset] is omitted, [presetId] is resolved from the
  /// catalog (default: [AvDelayPresetId.audioLag40ms]).
  AvDelayPlan plan({
    required AvDelayInput input,
    AvDelayPreset? preset,
    AvDelayPresetId? presetId,
  }) {
    final target =
        preset ??
        AvDelayPreset.byId(presetId ?? AvDelayPresetId.audioLag40ms);

    if (target.reportsOnly) {
      return AvDelayPlan(
        preset: target,
        input: input,
        requestedDelaysMs: <double>[target.delayMs],
        appliedDelaysMs: const <double>[0.0],
        usesAll: false,
        warnings: <AvDelayWarning>[AvDelayWarning.reportOnlyNoDelay()],
        filter: AvDelayFilterSpec.empty(),
        expectedOutputDurationSec: input.durationSec,
        error: null,
      );
    }

    final requested = _requestedDelays(input, target);
    if (requested.any((delay) => delay < -avDelayEpsilonMs)) {
      return AvDelayPlan(
        preset: target,
        input: input,
        requestedDelaysMs: requested,
        appliedDelaysMs: const <double>[],
        usesAll: false,
        warnings: const <AvDelayWarning>[],
        filter: AvDelayFilterSpec.empty(),
        expectedOutputDurationSec: input.durationSec,
        error: AvDelayError.negativeDelayUnsupported(
          requestedDelaysMs: requested,
        ),
      );
    }

    final applied = <double>[
      for (final delay in requested) _clampDelayMs(delay),
    ];
    final warnings = <AvDelayWarning>[];
    if (!_sameList(requested, applied)) {
      warnings.add(
        AvDelayWarning.delayClamped(
          requestedDelaysMs: requested,
          appliedDelaysMs: applied,
        ),
      );
    }

    if (applied.every((delay) => nearlyEqualMs(delay, 0))) {
      warnings.add(AvDelayWarning.allZeroNoDelay());
      return AvDelayPlan(
        preset: target,
        input: input,
        requestedDelaysMs: requested,
        appliedDelaysMs: applied,
        usesAll: false,
        warnings: _warningsInCanonicalOrder(warnings),
        filter: AvDelayFilterSpec.empty(),
        expectedOutputDurationSec: input.durationSec,
        error: null,
      );
    }

    final useAll = applied.length == 1 || applied.length < input.channelCount;
    final filter = AvDelayFilterSpec.compile(
      delaysMs: applied,
      useAll: useAll,
      inputIndex: input.inputIndex,
    );
    final maxDelay = applied.reduce((a, b) => a > b ? a : b);
    return AvDelayPlan(
      preset: target,
      input: input,
      requestedDelaysMs: requested,
      appliedDelaysMs: applied,
      usesAll: useAll,
      warnings: _warningsInCanonicalOrder(warnings),
      filter: filter,
      expectedOutputDurationSec: canonicalizeAvDelayDouble(
        input.durationSec + (maxDelay / 1000.0),
      ),
      error: null,
    );
  }

  static List<double> _requestedDelays(
    AvDelayInput input,
    AvDelayPreset preset,
  ) {
    final channels = input.channelDelaysMs;
    if (channels != null) {
      return List<double>.from(channels);
    }
    final uniform = input.delayMs;
    if (uniform != null) {
      return <double>[uniform];
    }
    return <double>[preset.delayMs];
  }

  static double _clampDelayMs(double delayMs) {
    if (delayMs > avDelayMsMax) return avDelayMsMax;
    if (delayMs < avDelayMsMin) return avDelayMsMin;
    return delayMs;
  }

  static bool _sameList(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!nearlyEqualMs(a[i], b[i])) return false;
    }
    return true;
  }

  static List<AvDelayWarning> _warningsInCanonicalOrder(
    List<AvDelayWarning> warnings,
  ) {
    final byCode = <String, AvDelayWarning>{
      for (final warning in warnings) warning.code: warning,
    };
    final ordered = <AvDelayWarning>[];
    for (final code in AvDelayWarning.canonicalCodeOrder) {
      final warning = byCode.remove(code);
      if (warning != null) ordered.add(warning);
    }
    ordered.addAll(byCode.values);
    return ordered;
  }
}
