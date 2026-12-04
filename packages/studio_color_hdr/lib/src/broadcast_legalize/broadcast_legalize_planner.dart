/// Deterministic broadcast / platform legal-range planner.
/// Web-safe: no `dart:io`.
library;

import '../color_space.dart';
import '../optical/optical_json.dart';
import 'broadcast_legalize_codes.dart';
import 'broadcast_legalize_models.dart';
import 'broadcast_legalize_preset.dart';

/// Compiles a catalogued [BroadcastLegalizePreset] plus an optional
/// scopes audit into a deterministic FFmpeg 7.1.5 filter graph.
///
/// The planner never mutates its inputs, never reads the clock, never
/// uses a RNG, and never imports `dart:io`.
final class BroadcastLegalizePlanner {
  const BroadcastLegalizePlanner();

  /// Plan legalization from [request] (and an optional already-resolved
  /// [preset]; when omitted the request preset id is used).
  BroadcastLegalizePlan plan(
    BroadcastLegalizeRequest request, {
    BroadcastLegalizePreset? preset,
  }) {
    final target = preset ?? BroadcastLegalizePreset.fromId(request.presetId);
    if (preset != null && preset.id.id != request.presetId) {
      // A mismatched explicit preset is a caller error, not a silent
      // substitution.
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id.id}',
      );
    }

    final bitDepth = request.bitDepth;
    final legalMin = target.legalMinCode(bitDepth);
    final legalMax = target.legalMaxCode(bitDepth);
    final midGray = BroadcastLegalizePreset.midGrayCodeForBitDepth(bitDepth);
    final summary = request.scopeSummary;
    final illegalRatio = summary?.combinedIllegalRatio ?? 0.0;
    final unsafe =
        summary != null &&
        illegalRatio + broadcastLegalizeEpsilon >=
            broadcastLegalizeUnsafeIllegalRatio;

    final alreadyLegal = _isAlreadyLegal(target: target, summary: summary);
    final applyHardLimit = target.hardLimit && !unsafe;
    final applySoftShoulder =
        target.softShoulder &&
        !applyHardLimit &&
        summary != null &&
        summary.outOfGamutRatio > broadcastLegalizeEpsilon &&
        !unsafe;

    final compiled = _compileFilter(
      request: request,
      target: target,
      legalMin: legalMin,
      legalMax: legalMax,
      applyHardLimit: applyHardLimit,
      applySoftShoulder: applySoftShoulder,
    );

    return BroadcastLegalizePlan(
      ok: true,
      request: request,
      preset: target,
      filterGraph: compiled.filterGraph,
      filterNames: compiled.filterNames,
      legalMinCode: legalMin,
      legalMaxCode: legalMax,
      midGrayCode: midGray,
      alreadyLegal: alreadyLegal,
      appliedHardLimit: applyHardLimit,
      appliedSoftShoulder: applySoftShoulder,
      midGrayPreserved: true,
      diagnostics: _diagnostics(
        summary: summary,
        alreadyLegal: alreadyLegal,
        applyHardLimit: applyHardLimit,
        applySoftShoulder: applySoftShoulder,
        unsafe: unsafe,
      ),
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  BroadcastLegalizePlan planPreset(
    BroadcastLegalizePresetId presetId, {
    required int width,
    required int height,
    SampleRangeKind sourceRange = SampleRangeKind.full,
    ColorSpaceKind colorSpace = ColorSpaceKind.rec709Srgb,
    BitDepth bitDepth = BitDepth.bit8,
    BroadcastLegalizeScopeSummary? scopeSummary,
  }) {
    return plan(
      BroadcastLegalizeRequest(
        width: width,
        height: height,
        presetId: presetId.id,
        sourceRange: sourceRange,
        colorSpace: colorSpace,
        bitDepth: bitDepth,
        scopeSummary: scopeSummary,
      ),
    );
  }
}

bool _isAlreadyLegal({
  required BroadcastLegalizePreset target,
  required BroadcastLegalizeScopeSummary? summary,
}) {
  if (summary == null) return false;
  if (target.targetRange == SampleRangeKind.full) {
    return summary.outOfGamutRatio <= broadcastLegalizeEpsilon;
  }
  return summary.isBroadcastLegal &&
      summary.superBlackRatio <= broadcastLegalizeEpsilon &&
      summary.superWhiteRatio <= broadcastLegalizeEpsilon &&
      summary.outOfGamutRatio <= broadcastLegalizeEpsilon;
}

List<BroadcastLegalizeDiagnostic> _diagnostics({
  required BroadcastLegalizeScopeSummary? summary,
  required bool alreadyLegal,
  required bool applyHardLimit,
  required bool applySoftShoulder,
  required bool unsafe,
}) {
  final diagnostics = <BroadcastLegalizeDiagnostic>[];
  if (summary == null) {
    diagnostics.add(
      BroadcastLegalizeDiagnostic(
        code: broadcastLegalizeNoScopeAudit,
        severity: BroadcastLegalizeSeverity.info,
        messageZh: '未提供示波器摘要，已按预设输出确定性合法化滤镜，未宣称已测量非法样本。',
        messageEn: 'No scopes audit was supplied; the preset legalize filter is still emitted and this is not a claim that illegal samples were measured.',
      ),
    );
  }
  if (alreadyLegal) {
    diagnostics.add(
      BroadcastLegalizeDiagnostic(
        code: broadcastLegalizeAlreadyLegal,
        severity: BroadcastLegalizeSeverity.info,
        messageZh: '示波器摘要显示画面已在目标合法范围内，规划器仍给出安全滤镜以免交付漏检。',
        messageEn: 'The scopes audit already reports the frame inside the target legal range; the planner still emits a safety filter so delivery does not skip the check.',
      ),
    );
  }
  if (summary != null &&
      summary.superBlackRatio > broadcastLegalizeEpsilon &&
      (applyHardLimit || applySoftShoulder)) {
    diagnostics.add(
      BroadcastLegalizeDiagnostic(
        code: broadcastLegalizeSuperBlack,
        severity: BroadcastLegalizeSeverity.warning,
        messageZh: '检测到超黑样本，已规划把过低电平压回目标合法下限。',
        messageEn: 'Super-black samples were reported; the plan presses those levels up to the target legal floor.',
      ),
    );
  }
  if (summary != null &&
      summary.superWhiteRatio > broadcastLegalizeEpsilon &&
      (applyHardLimit || applySoftShoulder)) {
    diagnostics.add(
      BroadcastLegalizeDiagnostic(
        code: broadcastLegalizeSuperWhite,
        severity: BroadcastLegalizeSeverity.warning,
        messageZh: '检测到超白样本，已规划把过高电平压回目标合法上限。',
        messageEn: 'Super-white samples were reported; the plan presses those levels down to the target legal ceiling.',
      ),
    );
  }
  if (summary != null &&
      summary.outOfGamutRatio > broadcastLegalizeEpsilon &&
      (applyHardLimit || applySoftShoulder)) {
    diagnostics.add(
      BroadcastLegalizeDiagnostic(
        code: broadcastLegalizeOutOfGamut,
        severity: BroadcastLegalizeSeverity.warning,
        messageZh: '检测到越界饱和或色域外样本，已规划压回目标合法范围。',
        messageEn: 'Out-of-gamut or over-saturated samples were reported; the plan presses them back into the target legal range.',
      ),
    );
  }
  if (applySoftShoulder) {
    diagnostics.add(
      BroadcastLegalizeDiagnostic(
        code: broadcastLegalizeSoftShoulder,
        severity: BroadcastLegalizeSeverity.info,
        messageZh: '网页 Full Range 审核仅在必要时施加中灰锚点软肩，不硬裁整个画面。',
        messageEn: 'Web full-range audit applies a mid-gray-anchored soft shoulder only when needed, and does not hard-clip the entire frame.',
      ),
    );
  }
  if (unsafe) {
    diagnostics.add(
      BroadcastLegalizeDiagnostic(
        code: broadcastLegalizeUnsafeClipAvoided,
        severity: BroadcastLegalizeSeverity.warning,
        messageZh: '非法样本占比过高，硬裁会静默削掉整帧，已放弃硬限幅并保留警告。',
        messageEn: 'The illegal-sample ratio is high enough that a hard clip would silently flatten the frame; the hard limiter is withheld and a warning is emitted instead.',
      ),
    );
  }
  return List<BroadcastLegalizeDiagnostic>.unmodifiable(diagnostics);
}

final class _CompiledFilter {
  const _CompiledFilter({required this.filterGraph, required this.filterNames});

  final String filterGraph;
  final List<String> filterNames;
}

_CompiledFilter _compileFilter({
  required BroadcastLegalizeRequest request,
  required BroadcastLegalizePreset target,
  required int legalMin,
  required int legalMax,
  required bool applyHardLimit,
  required bool applySoftShoulder,
}) {
  final names = <String>['format'];
  final parts = <String>['format=${_pixelFormat(request.bitDepth)}'];

  if (applySoftShoulder) {
    names.add('curves');
    parts.add(_softShoulderFilter());
  }

  if (applyHardLimit) {
    names.add('limiter');
    parts.add('limiter=min=$legalMin:max=$legalMax:planes=15');
  }

  names.add('scale');
  final range = target.targetRange.name;
  parts.add(
    'scale=w=${request.width}:h=${request.height}:in_range=$range:out_range=$range:flags=accurate_rnd',
  );

  names.add('setparams');
  parts.add('setparams=range=$range');

  return _CompiledFilter(
    filterGraph: parts.join(','),
    filterNames: List<String>.unmodifiable(names),
  );
}

String _pixelFormat(BitDepth bitDepth) {
  return switch (bitDepth) {
    BitDepth.bit8 => 'gbrp',
    BitDepth.bit10 => 'gbrp10le',
    BitDepth.bit12 => 'gbrp12le',
  };
}

/// `curves` string with a fixed key order (`all`, `interp`) and
/// canonical decimal formatting so the graph is byte-identical across
/// runtimes.
String _softShoulderFilter() {
  final points = [
    for (final (x, y) in broadcastLegalizeSoftShoulderPoints)
      '${formatCanonicalDouble(x)}/${formatCanonicalDouble(y)}',
  ].join(' ');
  return "curves=all='$points':interp=pchip";
}
