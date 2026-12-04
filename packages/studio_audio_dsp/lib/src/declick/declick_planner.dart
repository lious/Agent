/// Deterministic impulse declick / de-tick planner.
/// Web-safe: no dart:io.
library;

import 'declick_filter.dart';
import 'declick_input.dart';
import 'declick_plan.dart';
import 'declick_preset.dart';
import 'declick_preset_id.dart';
import 'declick_reported_impulse.dart';
import 'declick_scope_window.dart';
import 'declick_units.dart';
import 'declick_warning.dart';

/// Plans an `adeclick` pass (or a report-only no-op) that removes
/// impulsive clicks, pops, and crackle in dialogue or location
/// sound.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports dart:io, never emits
/// `acrossfade` / `adeclip`, and never forges impulse-detection
/// timestamps. When the caller supplies no impulse points it still
/// plans a full-segment declick and records
/// [DeclickWarning.impulsePointsUnspecifiedCode].
final class DeclickPlanner {
  const DeclickPlanner();

  /// Plan a declick from [input] and an optional preset.
  ///
  /// When [preset] is omitted, [presetId] is resolved from the
  /// catalog (default: [DeclickPresetId.dialoguePops]).
  DeclickPlan plan({
    required DeclickInput input,
    DeclickPreset? preset,
    DeclickPresetId? presetId,
  }) {
    final target =
        preset ?? DeclickPreset.byId(presetId ?? DeclickPresetId.dialoguePops);
    final warningCodes = <String>{};
    final reported = <DeclickReportedImpulse>[];
    var anyClamped = false;
    var anyPeakMissing = false;

    for (final point in input.impulsePoints) {
      final scoped = _scopeAround(
        timeSec: point.timeSec,
        durationSec: input.durationSec,
        halfWindowSec: target.scopeHalfWindowSec,
      );
      if (scoped.clamped) anyClamped = true;
      if (point.measuredPeak == null) anyPeakMissing = true;
      reported.add(
        DeclickReportedImpulse(
          id: point.id,
          timeSec: point.timeSec,
          measuredPeak: point.measuredPeak,
          scopeStartSec: scoped.startSec,
          scopeEndSec: scoped.endSec,
          clamped: scoped.clamped,
        ),
      );
    }

    if (!input.hasImpulsePoints) {
      warningCodes.add(DeclickWarning.impulsePointsUnspecifiedCode);
    }
    if (target.reportsOnly) {
      warningCodes.add(DeclickWarning.reportOnlyNoRepairCode);
      if (anyPeakMissing || !input.hasImpulsePoints) {
        warningCodes.add(DeclickWarning.impulsePeakUnmeasuredCode);
      }
    }
    if (anyClamped) {
      warningCodes.add(DeclickWarning.impulseScopeClampedToMediaEdgeCode);
    }

    // Scope windows are only compiled into `enable` when the caller
    // supplied points *and* the preset actually repairs. Report-only
    // still records per-point inspection windows on [reported], but
    // the compiled graph stays empty. No points means a full-segment
    // repair with an empty [scopeWindows] list (no forged times).
    final scopeWindows = (!target.reportsOnly && input.hasImpulsePoints)
        ? _mergeScopeWindows(reported)
        : const <DeclickScopeWindow>[];

    final filter = DeclickFilterSpec.compile(
      preset: target,
      inputIndex: input.inputIndex,
      scopeWindows: scopeWindows,
    );
    return DeclickPlan(
      preset: target,
      input: input,
      reportedImpulses: reported,
      scopeWindows: scopeWindows,
      warnings: _warningsInCanonicalOrder(warningCodes),
      filter: filter,
      expectedOutputDurationSec: input.durationSec,
    );
  }

  static _RawScope _scopeAround({
    required double timeSec,
    required double durationSec,
    required double halfWindowSec,
  }) {
    var start = canonicalizeDeclickDouble(timeSec - halfWindowSec);
    var end = canonicalizeDeclickDouble(timeSec + halfWindowSec);
    var clamped = false;
    if (start < declickTimeMin) {
      start = declickTimeMin;
      clamped = true;
    }
    if (end > durationSec) {
      end = canonicalizeDeclickDouble(durationSec);
      clamped = true;
    }
    if (end - start <= declickEpsilon) {
      // Defensive: duration is already > 0, so widen to the bed.
      start = declickTimeMin;
      end = canonicalizeDeclickDouble(durationSec);
      clamped = true;
    }
    return _RawScope(startSec: start, endSec: end, clamped: clamped);
  }

  static List<DeclickScopeWindow> _mergeScopeWindows(
    List<DeclickReportedImpulse> reported,
  ) {
    if (reported.isEmpty) return const <DeclickScopeWindow>[];
    final ordered = List<DeclickReportedImpulse>.from(reported)
      ..sort((a, b) {
        final byStart = a.scopeStartSec.compareTo(b.scopeStartSec);
        if (byStart != 0) return byStart;
        return a.timeSec.compareTo(b.timeSec);
      });
    final merged = <DeclickScopeWindow>[];
    var start = ordered.first.scopeStartSec;
    var end = ordered.first.scopeEndSec;
    var clamped = ordered.first.clamped;
    final ids = <String>[ordered.first.id];
    for (var i = 1; i < ordered.length; i++) {
      final next = ordered[i];
      if (next.scopeStartSec <= end + declickEpsilon) {
        if (next.scopeEndSec > end) end = next.scopeEndSec;
        clamped = clamped || next.clamped;
        ids.add(next.id);
      } else {
        merged.add(
          DeclickScopeWindow(
            startSec: start,
            endSec: end,
            sourceIds: List<String>.from(ids),
            clamped: clamped,
          ),
        );
        start = next.scopeStartSec;
        end = next.scopeEndSec;
        clamped = next.clamped;
        ids
          ..clear()
          ..add(next.id);
      }
    }
    merged.add(
      DeclickScopeWindow(
        startSec: start,
        endSec: end,
        sourceIds: List<String>.from(ids),
        clamped: clamped,
      ),
    );
    return merged;
  }

  static List<DeclickWarning> _warningsInCanonicalOrder(Set<String> codes) {
    final warnings = <DeclickWarning>[];
    for (final code in DeclickWarning.canonicalCodeOrder) {
      if (!codes.contains(code)) continue;
      warnings.add(_warningFor(code));
    }
    return warnings;
  }

  static DeclickWarning _warningFor(String code) {
    switch (code) {
      case DeclickWarning.impulsePointsUnspecifiedCode:
        return DeclickWarning.impulsePointsUnspecified();
      case DeclickWarning.reportOnlyNoRepairCode:
        return DeclickWarning.reportOnlyNoRepair();
      case DeclickWarning.impulsePeakUnmeasuredCode:
        return DeclickWarning.impulsePeakUnmeasured();
      case DeclickWarning.impulseScopeClampedToMediaEdgeCode:
        return DeclickWarning.impulseScopeClampedToMediaEdge();
      default:
        throw ArgumentError.value(code, 'code', 'unknown warning code');
    }
  }
}

final class _RawScope {
  const _RawScope({
    required this.startSec,
    required this.endSec,
    required this.clamped,
  });

  final double startSec;
  final double endSec;
  final bool clamped;
}
