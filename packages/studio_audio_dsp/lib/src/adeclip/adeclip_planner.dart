/// Deterministic limiter-repair (adeclip) planner.
/// Web-safe: no dart:io.
library;

import 'adeclip_filter.dart';
import 'adeclip_input.dart';
import 'adeclip_plan.dart';
import 'adeclip_preset.dart';
import 'adeclip_preset_id.dart';
import 'adeclip_warning.dart';

/// Plans an `adeclip` pass (or a report-only no-op) that repairs
/// clipped dialogue or location-sound waveforms.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports dart:io, never emits
/// `adeclick` / `acrossfade` / `afade` / `loudnorm` / `limiter`,
/// and never forges clip-detection timestamps. When the caller
/// supplies no already-measured true peak it still plans a
/// full-segment repair and records
/// [AdeclipWarning.clipPeakUnmeasuredCode].
final class AdeclipPlanner {
  const AdeclipPlanner();

  /// Plan an adeclip repair from [input] and an optional preset.
  ///
  /// When [preset] is omitted, [presetId] is resolved from the
  /// catalog (default: [AdeclipPresetId.dialogueSoft]).
  AdeclipPlan plan({
    required AdeclipInput input,
    AdeclipPreset? preset,
    AdeclipPresetId? presetId,
  }) {
    final target =
        preset ?? AdeclipPreset.byId(presetId ?? AdeclipPresetId.dialogueSoft);
    final warningCodes = <String>{};

    if (!input.hasMeasuredTruePeak) {
      warningCodes.add(AdeclipWarning.clipPeakUnmeasuredCode);
    }
    if (target.reportsOnly) {
      warningCodes.add(AdeclipWarning.reportOnlyNoRepairCode);
    }

    final filter = AdeclipFilterSpec.compile(
      preset: target,
      inputIndex: input.inputIndex,
    );
    return AdeclipPlan(
      preset: target,
      input: input,
      warnings: _warningsInCanonicalOrder(warningCodes),
      filter: filter,
      expectedOutputDurationSec: input.durationSec,
    );
  }

  static List<AdeclipWarning> _warningsInCanonicalOrder(Set<String> codes) {
    final warnings = <AdeclipWarning>[];
    for (final code in AdeclipWarning.canonicalCodeOrder) {
      if (!codes.contains(code)) continue;
      warnings.add(_warningFor(code));
    }
    return warnings;
  }

  static AdeclipWarning _warningFor(String code) {
    switch (code) {
      case AdeclipWarning.clipPeakUnmeasuredCode:
        return AdeclipWarning.clipPeakUnmeasured();
      case AdeclipWarning.reportOnlyNoRepairCode:
        return AdeclipWarning.reportOnlyNoRepair();
      default:
        throw ArgumentError.value(code, 'code', 'unknown warning code');
    }
  }
}
