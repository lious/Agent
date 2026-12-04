/// Built-in video denoise presets.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'denoise_codes.dart';
import 'denoise_hash.dart';

/// Denoiser families accepted by the Increment 26.03 planner.
/// Identifiers match the FFmpeg 7.1.5 filter names exactly, plus
/// `none` for the report-only path.
enum DenoiseFilterKind {
  hqdn3d,
  nlmeans,
  none;

  /// Stable snake_case / FFmpeg token (or `none`).
  String get id => name;

  static const List<DenoiseFilterKind> catalog = <DenoiseFilterKind>[
    DenoiseFilterKind.hqdn3d,
    DenoiseFilterKind.nlmeans,
    DenoiseFilterKind.none,
  ];

  static DenoiseFilterKind fromId(String id) {
    return DenoiseFilterKind.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(denoiseInvalid, 'filterKind'),
    );
  }
}

/// Four catalogued denoise targets for [DenoisePlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 26.03 brief.
enum DenoisePresetId {
  interviewLight('interview_light', '访谈轻降噪', 'Interview Light'),
  runAndGun('run_and_gun', '跑动加强', 'Run and Gun'),
  archivalNlmeans('archival_nlmeans', '档案非局部均值', 'Archival Nlmeans'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const DenoisePresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<DenoisePresetId> catalog = <DenoisePresetId>[
    DenoisePresetId.interviewLight,
    DenoisePresetId.runAndGun,
    DenoisePresetId.archivalNlmeans,
    DenoisePresetId.reportOnly,
  ];

  static DenoisePresetId fromId(String id) {
    return DenoisePresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(denoiseUnknownPreset, 'presetId'),
    );
  }
}

/// A validated denoise filter contract, plus whether the preset is
/// measurement-only.
final class DenoisePreset {
  DenoisePreset({
    required this.id,
    required this.filterKind,
    required this.lumaSpatial,
    required this.chromaSpatial,
    required this.lumaTmp,
    required this.chromaTmp,
    required this.nlmeansStrength,
    required this.nlmeansPatch,
    required this.nlmeansPatchChroma,
    required this.nlmeansResearch,
    required this.nlmeansResearchChroma,
    required this.reportOnly,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'chromaSpatial',
    'chromaTmp',
    'filterKind',
    'id',
    'lumaSpatial',
    'lumaTmp',
    'nameEn',
    'nameZh',
    'nlmeansPatch',
    'nlmeansPatchChroma',
    'nlmeansResearch',
    'nlmeansResearchChroma',
    'nlmeansStrength',
    'reportOnly',
  ];

  final DenoisePresetId id;

  /// Which FFmpeg filter family this preset emits (`none` for
  /// report-only).
  final DenoiseFilterKind filterKind;

  /// `hqdn3d` `luma_spatial`.
  final double lumaSpatial;

  /// `hqdn3d` `chroma_spatial`.
  final double chromaSpatial;

  /// `hqdn3d` `luma_tmp`.
  final double lumaTmp;

  /// `hqdn3d` `chroma_tmp`.
  final double chromaTmp;

  /// `nlmeans` `s` (denoising strength).
  final double nlmeansStrength;

  /// `nlmeans` `p` (patch size).
  final int nlmeansPatch;

  /// `nlmeans` `pc` (chroma patch size).
  final int nlmeansPatchChroma;

  /// `nlmeans` `r` (research window).
  final int nlmeansResearch;

  /// `nlmeans` `rc` (chroma research window).
  final int nlmeansResearchChroma;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Light `hqdn3d`, spatial-biased (temporal below spatial; non-zero
  /// so FFmpeg does not substitute derived defaults).
  static final interviewLight = DenoisePreset(
    id: DenoisePresetId.interviewLight,
    filterKind: DenoiseFilterKind.hqdn3d,
    lumaSpatial: denoiseInterviewLumaSpatial,
    chromaSpatial: denoiseInterviewChromaSpatial,
    lumaTmp: denoiseInterviewLumaTmp,
    chromaTmp: denoiseInterviewChromaTmp,
    nlmeansStrength: denoiseNlmeansDefaultStrength,
    nlmeansPatch: denoiseNlmeansDefaultPatch,
    nlmeansPatchChroma: denoiseNlmeansDefaultPatchChroma,
    nlmeansResearch: denoiseNlmeansDefaultResearch,
    nlmeansResearchChroma: denoiseNlmeansDefaultResearchChroma,
    reportOnly: false,
  );

  /// Stronger `hqdn3d` with temporal domain engaged.
  static final runAndGun = DenoisePreset(
    id: DenoisePresetId.runAndGun,
    filterKind: DenoiseFilterKind.hqdn3d,
    lumaSpatial: denoiseRunAndGunLumaSpatial,
    chromaSpatial: denoiseRunAndGunChromaSpatial,
    lumaTmp: denoiseRunAndGunLumaTmp,
    chromaTmp: denoiseRunAndGunChromaTmp,
    nlmeansStrength: denoiseNlmeansDefaultStrength,
    nlmeansPatch: denoiseNlmeansDefaultPatch,
    nlmeansPatchChroma: denoiseNlmeansDefaultPatchChroma,
    nlmeansResearch: denoiseNlmeansDefaultResearch,
    nlmeansResearchChroma: denoiseNlmeansDefaultResearchChroma,
    reportOnly: false,
  );

  /// Heavier archival path via `nlmeans` at a medium strength.
  static final archivalNlmeans = DenoisePreset(
    id: DenoisePresetId.archivalNlmeans,
    filterKind: DenoiseFilterKind.nlmeans,
    lumaSpatial: 0.0,
    chromaSpatial: 0.0,
    lumaTmp: 0.0,
    chromaTmp: 0.0,
    nlmeansStrength: denoiseArchivalNlmeansStrength,
    nlmeansPatch: denoiseNlmeansDefaultPatch,
    nlmeansPatchChroma: denoiseNlmeansDefaultPatchChroma,
    nlmeansResearch: denoiseNlmeansDefaultResearch,
    nlmeansResearchChroma: denoiseNlmeansDefaultResearchChroma,
    reportOnly: false,
  );

  /// Measure / report only; never emit a filter or change pixels.
  static final reportOnlyPreset = DenoisePreset(
    id: DenoisePresetId.reportOnly,
    filterKind: DenoiseFilterKind.none,
    lumaSpatial: 0.0,
    chromaSpatial: 0.0,
    lumaTmp: 0.0,
    chromaTmp: 0.0,
    nlmeansStrength: denoiseNlmeansDefaultStrength,
    nlmeansPatch: denoiseNlmeansDefaultPatch,
    nlmeansPatchChroma: denoiseNlmeansDefaultPatchChroma,
    nlmeansResearch: denoiseNlmeansDefaultResearch,
    nlmeansResearchChroma: denoiseNlmeansDefaultResearchChroma,
    reportOnly: true,
  );

  static final List<DenoisePreset> catalog = <DenoisePreset>[
    interviewLight,
    runAndGun,
    archivalNlmeans,
    reportOnlyPreset,
  ];

  static DenoisePreset byId(DenoisePresetId id) {
    switch (id) {
      case DenoisePresetId.interviewLight:
        return interviewLight;
      case DenoisePresetId.runAndGun:
        return runAndGun;
      case DenoisePresetId.archivalNlmeans:
        return archivalNlmeans;
      case DenoisePresetId.reportOnly:
        return reportOnlyPreset;
    }
  }

  static DenoisePreset fromId(String id) => byId(DenoisePresetId.fromId(id));

  void _validate() {
    requireNonNegative(lumaSpatial, 'lumaSpatial', code: denoiseInvalid);
    requireNonNegative(chromaSpatial, 'chromaSpatial', code: denoiseInvalid);
    requireNonNegative(lumaTmp, 'lumaTmp', code: denoiseInvalid);
    requireNonNegative(chromaTmp, 'chromaTmp', code: denoiseInvalid);
    if (lumaSpatial > denoiseHqdn3dMaxStrength ||
        chromaSpatial > denoiseHqdn3dMaxStrength ||
        lumaTmp > denoiseHqdn3dMaxStrength ||
        chromaTmp > denoiseHqdn3dMaxStrength) {
      throwInvalid(denoiseInvalid, 'hqdn3d');
    }
    requireFiniteNumber(
      nlmeansStrength,
      'nlmeansStrength',
      code: denoiseInvalid,
    );
    if (nlmeansStrength < denoiseNlmeansMinStrength ||
        nlmeansStrength > denoiseNlmeansMaxStrength) {
      throwInvalid(denoiseInvalid, 'nlmeansStrength');
    }
    requireIntInRange(
      nlmeansPatch,
      'nlmeansPatch',
      code: denoiseInvalid,
      min: denoiseNlmeansMinWindow,
      max: denoiseNlmeansMaxWindow,
    );
    requireIntInRange(
      nlmeansPatchChroma,
      'nlmeansPatchChroma',
      code: denoiseInvalid,
      min: denoiseNlmeansMinWindow,
      max: denoiseNlmeansMaxWindow,
    );
    requireIntInRange(
      nlmeansResearch,
      'nlmeansResearch',
      code: denoiseInvalid,
      min: denoiseNlmeansMinWindow,
      max: denoiseNlmeansMaxWindow,
    );
    requireIntInRange(
      nlmeansResearchChroma,
      'nlmeansResearchChroma',
      code: denoiseInvalid,
      min: denoiseNlmeansMinWindow,
      max: denoiseNlmeansMaxWindow,
    );
    if (reportOnly && filterKind != DenoiseFilterKind.none) {
      throwInvalid(denoiseInvalid, 'filterKind');
    }
    if (!reportOnly && filterKind == DenoiseFilterKind.none) {
      throwInvalid(denoiseInvalid, 'filterKind');
    }
    if (filterKind == DenoiseFilterKind.hqdn3d &&
        lumaSpatial <= denoiseEpsilon &&
        chromaSpatial <= denoiseEpsilon &&
        lumaTmp <= denoiseEpsilon &&
        chromaTmp <= denoiseEpsilon) {
      // A zeroed hqdn3d graph would be a no-op disguise; catalog
      // repair presets must carry a positive strength.
      throwInvalid(denoiseInvalid, 'hqdn3d');
    }
    if (filterKind == DenoiseFilterKind.nlmeans &&
        nlmeansStrength < denoiseNlmeansMinStrength) {
      throwInvalid(denoiseInvalid, 'nlmeansStrength');
    }
  }

  Map<String, dynamic> toJson() => {
    'chromaSpatial': chromaSpatial,
    'chromaTmp': chromaTmp,
    'filterKind': filterKind.id,
    'id': id.id,
    'lumaSpatial': lumaSpatial,
    'lumaTmp': lumaTmp,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'nlmeansPatch': nlmeansPatch,
    'nlmeansPatchChroma': nlmeansPatchChroma,
    'nlmeansResearch': nlmeansResearch,
    'nlmeansResearchChroma': nlmeansResearchChroma,
    'nlmeansStrength': nlmeansStrength,
    'reportOnly': reportOnly,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => denoiseCanonicalHash(toJson());

  factory DenoisePreset.fromJson(Map<String, dynamic> json) {
    final id = requireNonEmptyString(json['id'], 'id', code: denoiseInvalid);
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(denoiseInvalid, 'reportOnly');
    }
    final nameZh = requireNonEmptyString(
      json['nameZh'],
      'nameZh',
      code: denoiseInvalid,
    );
    final nameEn = requireNonEmptyString(
      json['nameEn'],
      'nameEn',
      code: denoiseInvalid,
    );
    final preset = DenoisePreset(
      id: DenoisePresetId.fromId(id),
      filterKind: DenoiseFilterKind.fromId(
        requireNonEmptyString(
          json['filterKind'],
          'filterKind',
          code: denoiseInvalid,
        ),
      ),
      lumaSpatial: requireFinite(
        json['lumaSpatial'],
        'lumaSpatial',
        code: denoiseInvalid,
      ),
      chromaSpatial: requireFinite(
        json['chromaSpatial'],
        'chromaSpatial',
        code: denoiseInvalid,
      ),
      lumaTmp: requireFinite(json['lumaTmp'], 'lumaTmp', code: denoiseInvalid),
      chromaTmp: requireFinite(
        json['chromaTmp'],
        'chromaTmp',
        code: denoiseInvalid,
      ),
      nlmeansStrength: requireFinite(
        json['nlmeansStrength'],
        'nlmeansStrength',
        code: denoiseInvalid,
      ),
      nlmeansPatch: requireIntInRange(
        json['nlmeansPatch'],
        'nlmeansPatch',
        code: denoiseInvalid,
        min: denoiseNlmeansMinWindow,
        max: denoiseNlmeansMaxWindow,
      ),
      nlmeansPatchChroma: requireIntInRange(
        json['nlmeansPatchChroma'],
        'nlmeansPatchChroma',
        code: denoiseInvalid,
        min: denoiseNlmeansMinWindow,
        max: denoiseNlmeansMaxWindow,
      ),
      nlmeansResearch: requireIntInRange(
        json['nlmeansResearch'],
        'nlmeansResearch',
        code: denoiseInvalid,
        min: denoiseNlmeansMinWindow,
        max: denoiseNlmeansMaxWindow,
      ),
      nlmeansResearchChroma: requireIntInRange(
        json['nlmeansResearchChroma'],
        'nlmeansResearchChroma',
        code: denoiseInvalid,
        min: denoiseNlmeansMinWindow,
        max: denoiseNlmeansMaxWindow,
      ),
      reportOnly: reportOnly,
    );
    if (preset.nameZh != nameZh || preset.nameEn != nameEn) {
      throwInvalid(denoiseInvalid, 'preset');
    }
    if (preset != byId(preset.id)) {
      throwInvalid(denoiseInvalid, 'preset');
    }
    return byId(preset.id);
  }

  @override
  bool operator ==(Object other) {
    return other is DenoisePreset &&
        other.id == id &&
        other.filterKind == filterKind &&
        other.lumaSpatial == lumaSpatial &&
        other.chromaSpatial == chromaSpatial &&
        other.lumaTmp == lumaTmp &&
        other.chromaTmp == chromaTmp &&
        other.nlmeansStrength == nlmeansStrength &&
        other.nlmeansPatch == nlmeansPatch &&
        other.nlmeansPatchChroma == nlmeansPatchChroma &&
        other.nlmeansResearch == nlmeansResearch &&
        other.nlmeansResearchChroma == nlmeansResearchChroma &&
        other.reportOnly == reportOnly;
  }

  @override
  int get hashCode => Object.hash(
    id,
    filterKind,
    lumaSpatial,
    chromaSpatial,
    lumaTmp,
    chromaTmp,
    nlmeansStrength,
    nlmeansPatch,
    nlmeansPatchChroma,
    nlmeansResearch,
    nlmeansResearchChroma,
    reportOnly,
  );
}
