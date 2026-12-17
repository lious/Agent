/// Export-strategy admission for the optional true-peak limiter.
///
/// Contract (commercial plan §4.5 / I-060):
/// - Before V-024 advanced-dsp qualification: the limiter option is
///   unavailable and states why. It never enters the default export path.
/// - After qualification: the limiter remains optional and defaults off;
///   only an explicit user opt-in for that export admits it.
/// - Preview and export share the same [TruePeakLimiterNode].
/// - Manual gain (I-009) is never rewritten here.
/// - Official V-024 / I-060 stay planned until the frozen-profile gate
///   passes; local CPU fixtures do not flip the official gate.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'limiter.dart';
import 'normalizer.dart';

/// Snapshot of how the export strategy must present the limiter option.
final class LimiterExportOptionState {
  const LimiterExportOptionState({
    required this.available,
    required this.defaultEnabled,
    required this.reasonZh,
    required this.reasonEn,
    required this.advancedDspQualified,
    required this.v024Claimed,
    required this.i060Claimed,
  });

  final bool available;
  final bool defaultEnabled;
  final String reasonZh;
  final String reasonEn;
  final bool advancedDspQualified;
  final bool v024Claimed;
  final bool i060Claimed;

  Map<String, Object?> toJson() => {
        'available': available,
        'defaultEnabled': defaultEnabled,
        'reasonZh': reasonZh,
        'reasonEn': reasonEn,
        'advancedDspQualified': advancedDspQualified,
        'v024Claimed': v024Claimed,
        'i060Claimed': i060Claimed,
        'defaultExportUsesLimiter': false,
      };
}

/// Request to put the advanced limiter on one export.
final class LimiterExportRequest {
  const LimiterExportRequest({
    this.userOptIn = false,
    this.forceDefaultOn = false,
  });

  /// User opened the optional limiter for this export only.
  final bool userOptIn;

  /// Illegal attempt to force the limiter onto the default export path.
  final bool forceDefaultOn;
}

/// Receipt when the limiter is considered for one export (never default).
final class LimiterExportReceipt {
  const LimiterExportReceipt({
    required this.limiterApplied,
    required this.userOptIn,
    required this.sharedPreviewExportNode,
  });

  final bool limiterApplied;
  final bool userOptIn;
  final bool sharedPreviewExportNode;

  Map<String, Object?> toJson() => {
        'limiterApplied': limiterApplied,
        'userOptIn': userOptIn,
        'sharedPreviewExportNode': sharedPreviewExportNode,
        'defaultExportUsesLimiter': false,
      };
}

/// Gate used by [LimiterExportAdmission].
///
/// Production [OfficialLimiterAdvancedDspGate] always returns false.
/// Unit tests may inject a fake only to exercise the post-qualification
/// "optional, default off" branch. A fake gate never rewrites
/// [TruePeakLimiterNode] honesty flags and never updates task-status.
abstract interface class LimiterAdvancedDspGate {
  bool get isQualified;
}

final class OfficialLimiterAdvancedDspGate implements LimiterAdvancedDspGate {
  const OfficialLimiterAdvancedDspGate();

  @override
  bool get isQualified => false;
}

/// DEV-PURE export admission for I-060 / V-024.
///
/// This is not a UI panel, not a claim that official V-024 passed, not
/// an I-023 rewrite, and not permission to mark task-status complete.
final class LimiterExportAdmission {
  LimiterExportAdmission({
    TruePeakLimiterNode? node,
    LoudnessNormalizer? normalizer,
    this.gate = const OfficialLimiterAdvancedDspGate(),
  })  : node = node ?? TruePeakLimiterNode(),
        normalizer = normalizer ?? LoudnessNormalizer();

  final TruePeakLimiterNode node;
  final LoudnessNormalizer normalizer;
  final LimiterAdvancedDspGate gate;

  /// Export-option gate. Official production gate stays false.
  bool get advancedDspQualified => gate.isQualified;

  bool get v024Claimed => node.v024Claimed;
  bool get i060Claimed => node.i060Claimed;
  bool get nodeAdvancedDspQualified => node.advancedDspQualified;
  bool get defaultExportUsesLimiter => false;
  bool get previewUsesExportAlgorithm =>
      node.previewUsesExportAlgorithm &&
      normalizer.previewUsesExportAlgorithm;

  /// Shared limiter instance used for both preview measure and export.
  TruePeakLimiterNode get sharedNode => node;

  LimiterExportOptionState optionState() {
    if (!gate.isQualified) {
      return const LimiterExportOptionState(
        available: false,
        defaultEnabled: false,
        reasonZh:
            'V-024 advanced-dsp 门禁未通过；limiter 不可用于导出。本地 CPU 夹具不能把官方资格写成通过。',
        reasonEn:
            'V-024 advanced-dsp gate is not passed; the limiter option is unavailable for export. Local CPU fixtures do not authorize an official pass.',
        advancedDspQualified: false,
        v024Claimed: false,
        i060Claimed: false,
      );
    }
    // After qualification: still optional, default off.
    return LimiterExportOptionState(
      available: true,
      defaultEnabled: false,
      reasonZh: 'Limiter 已资格化，但仍是可选处理，默认关闭；仅当用户打开时进入该次导出。',
      reasonEn:
          'Limiter is qualified but remains optional and defaults off; it enters only the export the user opts into.',
      advancedDspQualified: true,
      v024Claimed: v024Claimed,
      i060Claimed: i060Claimed,
    );
  }

  /// Admit the limiter onto one export. Default path and non-opt-in
  /// requests never apply it. Unqualified opt-in is refused with reason.
  LimiterExportReceipt admit(LimiterExportRequest request) {
    if (request.forceDefaultOn || defaultExportUsesLimiter) {
      throw const StudioException(advancedDspNotDefaultExport, 'export');
    }
    final state = optionState();
    if (!request.userOptIn) {
      return const LimiterExportReceipt(
        limiterApplied: false,
        userOptIn: false,
        sharedPreviewExportNode: true,
      );
    }
    if (!state.available) {
      throw StudioException(
        advancedDspNotQualified,
        'export:${state.reasonEn}',
      );
    }
    return LimiterExportReceipt(
      limiterApplied: true,
      userOptIn: true,
      sharedPreviewExportNode: previewUsesExportAlgorithm,
    );
  }
}
