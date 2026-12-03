import 'dart:math' as math;

import '../auto_reframe.dart';
import '../json_values.dart';
import '../platform_safe_zone.dart';
import 'batch_delivery_matrix.dart';
import 'social_delivery_preset.dart';

/// Issue severity used by [DeliveryPreflightChecker].
enum PreflightSeverity { blocking, warning }

/// Deterministic category tags for a [PreflightIssue].
enum PreflightCategory {
  offlineMedia,
  safeZone,
  duration,
  loudness,
  frameRate,
  resolution,
}

/// One structured, bilingual preflight finding.
final class PreflightIssue {
  PreflightIssue({
    required this.code,
    required this.severity,
    required this.presetId,
    required this.category,
    required this.messageZh,
    required this.messageEn,
    required this.fixSuggestionZh,
    required this.fixSuggestionEn,
    Map<String, dynamic> details = const {},
  }) : details = Map.unmodifiable(details) {
    if (code.isEmpty) throw ArgumentError('Issue code must not be empty');
    if (messageZh.isEmpty || messageEn.isEmpty) {
      throw ArgumentError('Issue messages must be non-empty');
    }
    if (fixSuggestionZh.isEmpty || fixSuggestionEn.isEmpty) {
      throw ArgumentError('Fix suggestions must be non-empty');
    }
  }

  final String code;
  final PreflightSeverity severity;
  final SocialDeliveryPresetId presetId;
  final PreflightCategory category;
  final String messageZh;
  final String messageEn;
  final String fixSuggestionZh;
  final String fixSuggestionEn;
  final Map<String, dynamic> details;

  Map<String, dynamic> toJson() => {
    'code': code,
    'severity': severity.name,
    'presetId': presetId.name,
    'category': category.name,
    'messageZh': messageZh,
    'messageEn': messageEn,
    'fixSuggestionZh': fixSuggestionZh,
    'fixSuggestionEn': fixSuggestionEn,
    'details': details,
  };

  factory PreflightIssue.fromJson(Map<String, dynamic> j) => PreflightIssue(
    code: j['code'] as String,
    severity: PreflightSeverity.values.byName(j['severity'] as String),
    presetId: SocialDeliveryPresetId.values.byName(j['presetId'] as String),
    category: PreflightCategory.values.byName(j['category'] as String),
    messageZh: j['messageZh'] as String,
    messageEn: j['messageEn'] as String,
    fixSuggestionZh: j['fixSuggestionZh'] as String,
    fixSuggestionEn: j['fixSuggestionEn'] as String,
    details: Map<String, dynamic>.from(j['details'] as Map? ?? const {}),
  );
}

/// Structured export-preflight report for a [BatchDeliveryMatrix].
final class DeliveryPreflightReport {
  DeliveryPreflightReport({
    required this.projectId,
    required List<PreflightIssue> issues,
    required List<SocialDeliveryPresetId> checkedPresetIds,
  }) : issues = List.unmodifiable(issues),
       checkedPresetIds = List.unmodifiable(checkedPresetIds);

  final String projectId;
  final List<PreflightIssue> issues;
  final List<SocialDeliveryPresetId> checkedPresetIds;

  int get blockingCount =>
      issues.where((i) => i.severity == PreflightSeverity.blocking).length;

  int get warningCount =>
      issues.where((i) => i.severity == PreflightSeverity.warning).length;

  /// `true` when no blocking issue is present. Warnings still allow export.
  bool get canExport => blockingCount == 0;

  Map<SocialDeliveryPresetId, List<PreflightIssue>> get issuesByPreset {
    final grouped = <SocialDeliveryPresetId, List<PreflightIssue>>{};
    for (final id in checkedPresetIds) {
      grouped[id] = [];
    }
    for (final issue in issues) {
      grouped.putIfAbsent(issue.presetId, () => []).add(issue);
    }
    return {
      for (final entry in grouped.entries)
        entry.key: List.unmodifiable(entry.value),
    };
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'projectId': projectId,
    'canExport': canExport,
    'blockingCount': blockingCount,
    'warningCount': warningCount,
    'checkedPresetIds': [for (final id in checkedPresetIds) id.name],
    'issues': issues.map((i) => i.toJson()).toList(),
    'issuesByPreset': {
      for (final entry in issuesByPreset.entries)
        entry.key.name: entry.value.map((i) => i.toJson()).toList(),
    },
  };

  factory DeliveryPreflightReport.fromJson(Map<String, dynamic> j) {
    version(j);
    return DeliveryPreflightReport(
      projectId: j['projectId'] as String,
      checkedPresetIds: [
        for (final id in j['checkedPresetIds'] as List)
          SocialDeliveryPresetId.values.byName(id as String),
      ],
      issues: [
        for (final item in j['issues'] as List)
          PreflightIssue.fromJson(object(item)),
      ],
    );
  }
}

/// Export-time compliance checks for a delivery matrix or a single variant.
///
/// Findings are deterministic: same master + presets always yield the same
/// issue codes, severities, bilingual text and numeric details.
final class DeliveryPreflightChecker {
  const DeliveryPreflightChecker();

  /// Overflow beyond this fraction of the frame is treated as severe
  /// (blocking). Smaller overflow is an edge warning.
  static const severeOverflowFraction = 0.01;

  /// Fraction of an overlay's area that may leave the safe rect before the
  /// finding is promoted from edge warning to blocking.
  static const severeOutsideAreaFraction = 0.25;

  DeliveryPreflightReport checkMatrix(BatchDeliveryMatrix matrix) {
    final issues = <PreflightIssue>[
      for (final variant in matrix.variants)
        ...checkVariant(variant: variant, master: matrix.master),
    ];
    return DeliveryPreflightReport(
      projectId: matrix.master.projectId,
      issues: issues,
      checkedPresetIds: [for (final v in matrix.variants) v.preset.id],
    );
  }

  List<PreflightIssue> checkVariant({
    required DeliveryMatrixVariant variant,
    required DeliveryMasterSpec master,
  }) => checkPreset(preset: variant.preset, master: master);

  List<PreflightIssue> checkPreset({
    required SocialDeliveryPreset preset,
    required DeliveryMasterSpec master,
  }) {
    return [
      ..._checkOfflineMedia(preset, master),
      ..._checkSafeZone(preset, master),
      ..._checkDuration(preset, master),
      ..._checkLoudness(preset, master),
      ..._checkFrameRate(preset, master),
      ..._checkResolution(preset, master),
    ];
  }

  List<PreflightIssue> _checkOfflineMedia(
    SocialDeliveryPreset preset,
    DeliveryMasterSpec master,
  ) {
    if (master.offlineMediaRefs.isEmpty) return const [];
    return [
      PreflightIssue(
        code: 'offline_media',
        severity: PreflightSeverity.blocking,
        presetId: preset.id,
        category: PreflightCategory.offlineMedia,
        messageZh: '工程存在 ${master.offlineMediaRefs.length} 个离线或缺失素材引用，无法导出。',
        messageEn:
            '${master.offlineMediaRefs.length} offline or missing media '
            'reference(s) block export.',
        fixSuggestionZh: '请先重新链接或移除离线素材，确认所有媒体均可访问后再导出。',
        fixSuggestionEn:
            'Relink or remove the offline media, then confirm every referenced '
            'clip is available before exporting.',
        details: {
          'offlineMediaRefs': master.offlineMediaRefs,
          'count': master.offlineMediaRefs.length,
        },
      ),
    ];
  }

  List<PreflightIssue> _checkSafeZone(
    SocialDeliveryPreset preset,
    DeliveryMasterSpec master,
  ) {
    final issues = <PreflightIssue>[];
    final safe = preset.safeZoneRect;
    for (final overlay in master.overlays) {
      final overflow = _overflow(overlay.rect, safe);
      if (!overflow.intersectsOcclusion) continue;
      final severe =
          overflow.maxOverflow > severeOverflowFraction ||
          overflow.outsideAreaFraction >= severeOutsideAreaFraction ||
          overflow.outsideAreaFraction >= 1 - 1e-12;
      final kindZh = switch (overlay.kind) {
        DeliveryOverlayKind.caption => '字幕',
        DeliveryOverlayKind.logo => 'Logo 水印',
        DeliveryOverlayKind.other => '覆盖层',
      };
      final kindEn = switch (overlay.kind) {
        DeliveryOverlayKind.caption => 'caption',
        DeliveryOverlayKind.logo => 'logo watermark',
        DeliveryOverlayKind.other => 'overlay',
      };
      final edgesZh = overflow.edgeLabelsZh.join('、');
      final edgesEn = overflow.edgeLabelsEn.join(', ');
      issues.add(
        PreflightIssue(
          code: severe
              ? 'safe_zone_occlusion_severe'
              : 'safe_zone_occlusion_edge',
          severity: severe
              ? PreflightSeverity.blocking
              : PreflightSeverity.warning,
          presetId: preset.id,
          category: PreflightCategory.safeZone,
          messageZh:
              '$kindZh「${overlay.id}」越出 ${preset.displayName} 安全区（$edgesZh），'
              '最大溢出 ${overflow.maxOverflow.toStringAsFixed(4)}。',
          messageEn:
              '$kindEn "${overlay.id}" leaves the ${preset.displayName} safe '
              'zone on the $edgesEn (max overflow '
              '${overflow.maxOverflow.toStringAsFixed(4)}).',
          fixSuggestionZh: severe
              ? '请将$kindZh移入安全区内，避开平台 UI 遮挡区后再导出。'
              : '建议将$kindZh略向安全区内收，避免贴边被平台控件遮挡。',
          fixSuggestionEn: severe
              ? 'Move the $kindEn fully inside the safe rectangle so it does '
                    'not intersect platform UI chrome, then export again.'
              : 'Nudge the $kindEn further inside the safe rectangle to avoid '
                    'edge occlusion by platform chrome.',
          details: {
            'overlayId': overlay.id,
            'overlayKind': overlay.kind.name,
            'overlayRect': overlay.rect.toJson(),
            'safeZoneRect': safe.toJson(),
            'overflowLeft': overflow.left,
            'overflowRight': overflow.right,
            'overflowTop': overflow.top,
            'overflowBottom': overflow.bottom,
            'maxOverflow': overflow.maxOverflow,
            'outsideAreaFraction': overflow.outsideAreaFraction,
            'edges': overflow.edgeKeys,
          },
        ),
      );
    }
    return issues;
  }

  List<PreflightIssue> _checkDuration(
    SocialDeliveryPreset preset,
    DeliveryMasterSpec master,
  ) {
    final issues = <PreflightIssue>[];
    if (master.durationMs > preset.maxDurationMs) {
      final overflowMs = master.durationMs - preset.maxDurationMs;
      issues.add(
        PreflightIssue(
          code: 'duration_exceeds_limit',
          severity: PreflightSeverity.blocking,
          presetId: preset.id,
          category: PreflightCategory.duration,
          messageZh:
              '成片时长 ${master.durationMs}ms 超过 ${preset.displayName} 上限 '
              '${preset.maxDurationMs}ms，超出 ${overflowMs}ms。',
          messageEn:
              'Duration ${master.durationMs}ms exceeds the '
              '${preset.displayName} limit of ${preset.maxDurationMs}ms by '
              '${overflowMs}ms.',
          fixSuggestionZh:
              '请将成片剪到 ${preset.maxDurationMs}ms 以内（例如裁掉片尾或拆分为多条）后再导出。',
          fixSuggestionEn:
              'Trim the program to at most ${preset.maxDurationMs}ms (cut the '
              'tail or split into multiple posts) before exporting.',
          details: {
            'durationMs': master.durationMs,
            'maxDurationMs': preset.maxDurationMs,
            'overflowMs': overflowMs,
          },
        ),
      );
    } else if (preset.classicDurationLimitMs != null &&
        master.durationMs > preset.classicDurationLimitMs!) {
      final overflowMs = master.durationMs - preset.classicDurationLimitMs!;
      issues.add(
        PreflightIssue(
          code: 'duration_exceeds_classic_limit',
          severity: PreflightSeverity.warning,
          presetId: preset.id,
          category: PreflightCategory.duration,
          messageZh:
              '成片时长 ${master.durationMs}ms 超过 ${preset.displayName} 经典上限 '
              '${preset.classicDurationLimitMs}ms（当前上限为 '
              '${preset.maxDurationMs}ms），超出经典上限 ${overflowMs}ms。',
          messageEn:
              'Duration ${master.durationMs}ms exceeds the classic '
              '${preset.displayName} cap of ${preset.classicDurationLimitMs}ms '
              '(current ceiling ${preset.maxDurationMs}ms) by ${overflowMs}ms.',
          fixSuggestionZh:
              '如需兼容较旧的经典时长限制，请将成片剪到 ${preset.classicDurationLimitMs}ms 以内。',
          fixSuggestionEn:
              'If you need compatibility with the older classic cap, trim the '
              'program to at most ${preset.classicDurationLimitMs}ms.',
          details: {
            'durationMs': master.durationMs,
            'classicDurationLimitMs': preset.classicDurationLimitMs,
            'maxDurationMs': preset.maxDurationMs,
            'overflowMs': overflowMs,
          },
        ),
      );
    }
    return issues;
  }

  List<PreflightIssue> _checkLoudness(
    SocialDeliveryPreset preset,
    DeliveryMasterSpec master,
  ) {
    final issues = <PreflightIssue>[];
    final measured = master.measuredLoudnessLufs;
    if (measured == null) {
      issues.add(
        PreflightIssue(
          code: 'loudness_unmeasured',
          severity: PreflightSeverity.warning,
          presetId: preset.id,
          category: PreflightCategory.loudness,
          messageZh:
              '母版尚未提供实测响度，无法确认是否符合 ${preset.displayName} 目标 '
              '${preset.targetLoudnessLufs} LUFS。',
          messageEn:
              'Master loudness was not measured, so compliance with the '
              '${preset.displayName} target of ${preset.targetLoudnessLufs} '
              'LUFS cannot be confirmed.',
          fixSuggestionZh:
              '请先测量整片综合响度，再按建议增益对齐到 ${preset.targetLoudnessLufs} LUFS。',
          fixSuggestionEn:
              'Measure integrated loudness for the program, then apply the '
              'suggested gain to reach ${preset.targetLoudnessLufs} LUFS.',
          details: {'targetLoudnessLufs': preset.targetLoudnessLufs},
        ),
      );
    } else {
      final delta = measured - preset.targetLoudnessLufs;
      final absDelta = delta.abs();
      final gain = preset.targetLoudnessLufs - measured;
      if (absDelta > preset.loudnessBlockingDeviationLu + 1e-12) {
        issues.add(
          PreflightIssue(
            code: 'loudness_severe_deviation',
            severity: PreflightSeverity.blocking,
            presetId: preset.id,
            category: PreflightCategory.loudness,
            messageZh:
                '母版响度 $measured LUFS 偏离 ${preset.displayName} 目标 '
                '${preset.targetLoudnessLufs} LUFS 达 ${absDelta.toStringAsFixed(2)} LU，'
                '已超出阻塞阈值 ${preset.loudnessBlockingDeviationLu} LU。',
            messageEn:
                'Master loudness $measured LUFS deviates from the '
                '${preset.displayName} target of ${preset.targetLoudnessLufs} '
                'LUFS by ${absDelta.toStringAsFixed(2)} LU, beyond the blocking '
                'threshold of ${preset.loudnessBlockingDeviationLu} LU.',
            fixSuggestionZh:
                '请将整片响度增益 ${gain.toStringAsFixed(2)} dB，对齐到 '
                '${preset.targetLoudnessLufs} LUFS 后再导出。',
            fixSuggestionEn:
                'Apply ${gain.toStringAsFixed(2)} dB of program gain to reach '
                '${preset.targetLoudnessLufs} LUFS, then export again.',
            details: {
              'measuredLoudnessLufs': measured,
              'targetLoudnessLufs': preset.targetLoudnessLufs,
              'deviationLu': delta,
              'absoluteDeviationLu': absDelta,
              'suggestedGainDb': gain,
              'toleranceLu': preset.loudnessToleranceLu,
              'blockingDeviationLu': preset.loudnessBlockingDeviationLu,
            },
          ),
        );
      } else if (absDelta > preset.loudnessToleranceLu + 1e-12) {
        issues.add(
          PreflightIssue(
            code: 'loudness_out_of_tolerance',
            severity: PreflightSeverity.warning,
            presetId: preset.id,
            category: PreflightCategory.loudness,
            messageZh:
                '母版响度 $measured LUFS 偏离 ${preset.displayName} 目标 '
                '${preset.targetLoudnessLufs} LUFS 达 ${absDelta.toStringAsFixed(2)} LU，'
                '已超出容差 ${preset.loudnessToleranceLu} LU。建议增益 '
                '${gain.toStringAsFixed(2)} dB。',
            messageEn:
                'Master loudness $measured LUFS deviates from the '
                '${preset.displayName} target of ${preset.targetLoudnessLufs} '
                'LUFS by ${absDelta.toStringAsFixed(2)} LU, outside the '
                '±${preset.loudnessToleranceLu} LU tolerance. Suggested gain is '
                '${gain.toStringAsFixed(2)} dB.',
            fixSuggestionZh:
                '建议将整片响度增益 ${gain.toStringAsFixed(2)} dB，对齐到 '
                '${preset.targetLoudnessLufs} LUFS。',
            fixSuggestionEn:
                'Apply ${gain.toStringAsFixed(2)} dB of program gain to reach '
                '${preset.targetLoudnessLufs} LUFS.',
            details: {
              'measuredLoudnessLufs': measured,
              'targetLoudnessLufs': preset.targetLoudnessLufs,
              'deviationLu': delta,
              'absoluteDeviationLu': absDelta,
              'suggestedGainDb': gain,
              'toleranceLu': preset.loudnessToleranceLu,
            },
          ),
        );
      }
    }

    final peak = master.measuredTruePeakDb;
    if (peak != null) {
      if (peak > preset.truePeakBlockingDb + 1e-12) {
        issues.add(
          PreflightIssue(
            code: 'true_peak_clipping',
            severity: PreflightSeverity.blocking,
            presetId: preset.id,
            category: PreflightCategory.loudness,
            messageZh:
                '母版 True Peak $peak dBTP 超过 ${preset.displayName} 阻塞上限 '
                '${preset.truePeakBlockingDb} dBTP，存在削波风险。',
            messageEn:
                'Master true peak $peak dBTP exceeds the ${preset.displayName} '
                'blocking limit of ${preset.truePeakBlockingDb} dBTP and may '
                'clip.',
            fixSuggestionZh:
                '请降低峰值或启用真峰值限幅，使 True Peak 不超过 ${preset.truePeakLimitDb} dBTP。',
            fixSuggestionEn:
                'Reduce peak level or apply true-peak limiting so the true peak '
                'stays at or below ${preset.truePeakLimitDb} dBTP.',
            details: {
              'measuredTruePeakDb': peak,
              'truePeakLimitDb': preset.truePeakLimitDb,
              'truePeakBlockingDb': preset.truePeakBlockingDb,
            },
          ),
        );
      } else if (peak > preset.truePeakLimitDb + 1e-12) {
        issues.add(
          PreflightIssue(
            code: 'true_peak_exceeds_limit',
            severity: PreflightSeverity.warning,
            presetId: preset.id,
            category: PreflightCategory.loudness,
            messageZh:
                '母版 True Peak $peak dBTP 超过 ${preset.displayName} 建议上限 '
                '${preset.truePeakLimitDb} dBTP。',
            messageEn:
                'Master true peak $peak dBTP exceeds the ${preset.displayName} '
                'recommended limit of ${preset.truePeakLimitDb} dBTP.',
            fixSuggestionZh:
                '建议启用真峰值限幅，将 True Peak 限制在 ${preset.truePeakLimitDb} dBTP 以内。',
            fixSuggestionEn:
                'Apply true-peak limiting so the true peak stays at or below '
                '${preset.truePeakLimitDb} dBTP.',
            details: {
              'measuredTruePeakDb': peak,
              'truePeakLimitDb': preset.truePeakLimitDb,
              'truePeakBlockingDb': preset.truePeakBlockingDb,
            },
          ),
        );
      }
    }
    return issues;
  }

  List<PreflightIssue> _checkFrameRate(
    SocialDeliveryPreset preset,
    DeliveryMasterSpec master,
  ) {
    final fps = master.sourceFps;
    final belowMin = fps + 1e-9 < preset.minFrameRate;
    final aboveMax = fps - 1e-9 > preset.maxFrameRate;
    if (belowMin || aboveMax) {
      return [
        PreflightIssue(
          code: 'frame_rate_out_of_range',
          severity: PreflightSeverity.blocking,
          presetId: preset.id,
          category: PreflightCategory.frameRate,
          messageZh:
              '源帧率 $fps fps 超出 ${preset.displayName} 允许范围 '
              '${preset.minFrameRate}–${preset.maxFrameRate} fps（目标 '
              '${preset.targetFps} fps）。',
          messageEn:
              'Source frame rate $fps fps is outside the ${preset.displayName} '
              'accepted range of ${preset.minFrameRate}–${preset.maxFrameRate} '
              'fps (target ${preset.targetFps} fps).',
          fixSuggestionZh: belowMin
              ? '请将时间线解释或重定时到至少 ${preset.minFrameRate} fps，推荐 ${preset.targetFps} fps。'
              : '请将帧率降到 ${preset.maxFrameRate} fps 以内，推荐 ${preset.targetFps} fps。',
          fixSuggestionEn: belowMin
              ? 'Interpret or retime the timeline to at least '
                    '${preset.minFrameRate} fps; ${preset.targetFps} fps is preferred.'
              : 'Lower the frame rate to at most ${preset.maxFrameRate} fps; '
                    '${preset.targetFps} fps is preferred.',
          details: {
            'sourceFps': fps,
            'targetFps': preset.targetFps,
            'minFrameRate': preset.minFrameRate,
            'maxFrameRate': preset.maxFrameRate,
            'preferredFrameRates': preset.preferredFrameRates,
          },
        ),
      ];
    }
    if (!SocialDeliveryPreset.matchesFrameRate(
      fps,
      preset.preferredFrameRates,
    )) {
      return [
        PreflightIssue(
          code: 'frame_rate_not_preferred',
          severity: PreflightSeverity.warning,
          presetId: preset.id,
          category: PreflightCategory.frameRate,
          messageZh:
              '源帧率 $fps fps 虽在 ${preset.displayName} 允许范围内，但不是首选帧率 '
              '${preset.preferredFrameRates.join('/')} fps（目标 ${preset.targetFps} fps）。',
          messageEn:
              'Source frame rate $fps fps is within the ${preset.displayName} '
              'accepted range but is not a preferred rate '
              '(${preset.preferredFrameRates.join('/')} fps; target '
              '${preset.targetFps} fps).',
          fixSuggestionZh:
              '建议将时间线解释为 ${preset.targetFps} fps，或使用首选帧率 '
              '${preset.preferredFrameRates.join('/')} fps 后再导出。',
          fixSuggestionEn:
              'Interpret the timeline at ${preset.targetFps} fps, or another '
              'preferred rate (${preset.preferredFrameRates.join('/')} fps), '
              'before exporting.',
          details: {
            'sourceFps': fps,
            'targetFps': preset.targetFps,
            'minFrameRate': preset.minFrameRate,
            'maxFrameRate': preset.maxFrameRate,
            'preferredFrameRates': preset.preferredFrameRates,
          },
        ),
      ];
    }
    return const [];
  }

  List<PreflightIssue> _checkResolution(
    SocialDeliveryPreset preset,
    DeliveryMasterSpec master,
  ) {
    if (master.sourceWidth <= 0 || master.sourceHeight <= 0) {
      return [
        PreflightIssue(
          code: 'resolution_invalid',
          severity: PreflightSeverity.blocking,
          presetId: preset.id,
          category: PreflightCategory.resolution,
          messageZh:
              '源分辨率 ${master.sourceWidth}×${master.sourceHeight} 非法，无法导出为 '
              '${preset.displayName} ${preset.width}×${preset.height}。',
          messageEn:
              'Source resolution ${master.sourceWidth}×${master.sourceHeight} '
              'is invalid and cannot be exported as ${preset.displayName} '
              '${preset.width}×${preset.height}.',
          fixSuggestionZh: '请使用宽高均为正的有效素材，再按目标分辨率导出。',
          fixSuggestionEn:
              'Use a source whose width and height are both positive, then '
              'export at the target resolution.',
          details: {
            'sourceWidth': master.sourceWidth,
            'sourceHeight': master.sourceHeight,
            'targetWidth': preset.width,
            'targetHeight': preset.height,
          },
        ),
      ];
    }
    final window = CropWindow.fit(
      source: master.sourceAspect,
      target: preset.targetAspect,
    );
    final croppedWidth = master.sourceWidth * window.width;
    final croppedHeight = master.sourceHeight * window.height;
    final upscale =
        croppedWidth + 1e-9 < preset.width ||
        croppedHeight + 1e-9 < preset.height;
    if (!upscale) return const [];
    return [
      PreflightIssue(
        code: 'resolution_upscale',
        severity: PreflightSeverity.warning,
        presetId: preset.id,
        category: PreflightCategory.resolution,
        messageZh:
            '源分辨率 ${master.sourceWidth}×${master.sourceHeight} 经裁切后约 '
            '${croppedWidth.round()}×${croppedHeight.round()}，低于 '
            '${preset.displayName} 目标 ${preset.width}×${preset.height}，导出会被放大降质。',
        messageEn:
            'Source resolution ${master.sourceWidth}×${master.sourceHeight} '
            'crops to about ${croppedWidth.round()}×${croppedHeight.round()}, '
            'which is below the ${preset.displayName} target of ${preset.width}×'
            '${preset.height} and will be upscaled with quality loss.',
        fixSuggestionZh:
            '建议改用分辨率不低于 ${preset.width}×${preset.height} 的母版，或接受放大降质后继续导出。',
        fixSuggestionEn:
            'Prefer a master at least ${preset.width}×${preset.height}, or '
            'accept the quality loss from upscaling before you export.',
        details: {
          'sourceWidth': master.sourceWidth,
          'sourceHeight': master.sourceHeight,
          'targetWidth': preset.width,
          'targetHeight': preset.height,
        },
      ),
    ];
  }

  static _OverlayOverflow _overflow(
    NormalizedRect overlay,
    NormalizedRect safe,
  ) {
    final left = math.max(0.0, safe.x - overlay.x);
    final top = math.max(0.0, safe.y - overlay.y);
    final right = math.max(0.0, overlay.right - safe.right);
    final bottom = math.max(0.0, overlay.bottom - safe.bottom);
    final overlapW = math.max(
      0.0,
      math.min(overlay.right, safe.right) - math.max(overlay.x, safe.x),
    );
    final overlapH = math.max(
      0.0,
      math.min(overlay.bottom, safe.bottom) - math.max(overlay.y, safe.y),
    );
    final overlayArea = overlay.width * overlay.height;
    final outside = overlayArea <= 0
        ? 1.0
        : ((overlayArea - overlapW * overlapH) / overlayArea).clamp(0.0, 1.0);
    return _OverlayOverflow(
      left: left,
      right: right,
      top: top,
      bottom: bottom,
      outsideAreaFraction: outside.toDouble(),
    );
  }
}

final class _OverlayOverflow {
  const _OverlayOverflow({
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
    required this.outsideAreaFraction,
  });

  final double left, right, top, bottom, outsideAreaFraction;

  double get maxOverflow =>
      math.max(math.max(left, right), math.max(top, bottom));

  bool get intersectsOcclusion =>
      maxOverflow > 1e-12 || outsideAreaFraction > 1e-12;

  List<String> get edgeKeys => [
    if (left > 1e-12) 'left',
    if (right > 1e-12) 'right',
    if (top > 1e-12) 'top',
    if (bottom > 1e-12) 'bottom',
  ];

  List<String> get edgeLabelsZh => [
    if (left > 1e-12) '左',
    if (right > 1e-12) '右',
    if (top > 1e-12) '上',
    if (bottom > 1e-12) '下',
  ];

  List<String> get edgeLabelsEn => [
    if (left > 1e-12) 'left',
    if (right > 1e-12) 'right',
    if (top > 1e-12) 'top',
    if (bottom > 1e-12) 'bottom',
  ];
}
