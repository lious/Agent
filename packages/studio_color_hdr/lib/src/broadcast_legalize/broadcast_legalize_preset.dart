/// Built-in broadcast / platform legalize presets.
/// Web-safe: no `dart:io`.
library;

import '../color_space.dart';
import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'broadcast_legalize_codes.dart';

/// Four catalogued delivery targets for [BroadcastLegalizePlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 24.03 brief.
enum BroadcastLegalizePresetId {
  broadcastLegal('broadcast_legal', '合法广播', 'Broadcast Legal'),
  rec709Safe('rec709_safe', 'Rec.709 安全封顶', 'Rec.709 Safe'),
  youtubeLimited('youtube_limited', 'YouTube Limited 交付', 'YouTube Limited'),
  webFullRangeAudit(
    'web_full_range_audit',
    '网页 Full Range 审核',
    'Web Full-Range Audit',
  );

  const BroadcastLegalizePresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<BroadcastLegalizePresetId> catalog =
      <BroadcastLegalizePresetId>[
        BroadcastLegalizePresetId.broadcastLegal,
        BroadcastLegalizePresetId.rec709Safe,
        BroadcastLegalizePresetId.youtubeLimited,
        BroadcastLegalizePresetId.webFullRangeAudit,
      ];

  static BroadcastLegalizePresetId fromId(String id) {
    return BroadcastLegalizePresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(broadcastLegalizeUnknownPreset, 'presetId'),
    );
  }
}

/// A validated legal-range delivery target: studio / Rec.709-safe /
/// YouTube limited / web full-range audit.
final class BroadcastLegalizePreset {
  BroadcastLegalizePreset({
    required this.id,
    required this.targetRange,
    required this.legalMinCode8,
    required this.legalMaxCode8,
    required this.chromaMinCode8,
    required this.chromaMaxCode8,
    required this.hardLimit,
    required this.softShoulder,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'chromaMaxCode8',
    'chromaMinCode8',
    'hardLimit',
    'id',
    'legalMaxCode8',
    'legalMinCode8',
    'nameEn',
    'nameZh',
    'softShoulder',
    'targetRange',
  ];

  final BroadcastLegalizePresetId id;
  final SampleRangeKind targetRange;

  /// Inclusive 8-bit legal minimum applied (after a left-shift) at
  /// the working bit depth.
  final int legalMinCode8;
  final int legalMaxCode8;
  final int chromaMinCode8;
  final int chromaMaxCode8;

  /// When true, the planner emits a hard `limiter` unless an unsafe
  /// full-frame clip warning withholds it.
  final bool hardLimit;

  /// When true, the planner may emit a mid-gray-preserving soft
  /// shoulder instead of a hard clip (web full-range audit).
  final bool softShoulder;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Studio range / legal broadcast: RGB codes 16–235, limited tag.
  static final broadcastLegal = BroadcastLegalizePreset(
    id: BroadcastLegalizePresetId.broadcastLegal,
    targetRange: SampleRangeKind.limited,
    legalMinCode8: broadcastLegalizeStudioMinCode8,
    legalMaxCode8: broadcastLegalizeStudioMaxCode8,
    chromaMinCode8: broadcastLegalizeChromaMinCode8,
    chromaMaxCode8: broadcastLegalizeChromaMaxCode8,
    hardLimit: true,
    softShoulder: false,
  );

  /// Rec.709 safe cap: slightly tighter RGB 20–230, limited tag.
  static final rec709Safe = BroadcastLegalizePreset(
    id: BroadcastLegalizePresetId.rec709Safe,
    targetRange: SampleRangeKind.limited,
    legalMinCode8: broadcastLegalizeSafeMinCode8,
    legalMaxCode8: broadcastLegalizeSafeMaxCode8,
    chromaMinCode8: broadcastLegalizeChromaMinCode8,
    chromaMaxCode8: broadcastLegalizeChromaMaxCode8,
    hardLimit: true,
    softShoulder: false,
  );

  /// YouTube limited delivery: studio 16–235, limited tag.
  static final youtubeLimited = BroadcastLegalizePreset(
    id: BroadcastLegalizePresetId.youtubeLimited,
    targetRange: SampleRangeKind.limited,
    legalMinCode8: broadcastLegalizeStudioMinCode8,
    legalMaxCode8: broadcastLegalizeStudioMaxCode8,
    chromaMinCode8: broadcastLegalizeChromaMinCode8,
    chromaMaxCode8: broadcastLegalizeChromaMaxCode8,
    hardLimit: true,
    softShoulder: false,
  );

  /// Keep full range, report illegal samples, soft-shoulder only
  /// when out-of-gamut evidence is present.
  static final webFullRangeAudit = BroadcastLegalizePreset(
    id: BroadcastLegalizePresetId.webFullRangeAudit,
    targetRange: SampleRangeKind.full,
    legalMinCode8: 0,
    legalMaxCode8: 255,
    chromaMinCode8: 0,
    chromaMaxCode8: 255,
    hardLimit: false,
    softShoulder: true,
  );

  static final List<BroadcastLegalizePreset> catalog =
      <BroadcastLegalizePreset>[
        broadcastLegal,
        rec709Safe,
        youtubeLimited,
        webFullRangeAudit,
      ];

  static BroadcastLegalizePreset byId(BroadcastLegalizePresetId id) {
    switch (id) {
      case BroadcastLegalizePresetId.broadcastLegal:
        return broadcastLegal;
      case BroadcastLegalizePresetId.rec709Safe:
        return rec709Safe;
      case BroadcastLegalizePresetId.youtubeLimited:
        return youtubeLimited;
      case BroadcastLegalizePresetId.webFullRangeAudit:
        return webFullRangeAudit;
    }
  }

  static BroadcastLegalizePreset fromId(String id) =>
      byId(BroadcastLegalizePresetId.fromId(id));

  void _validate() {
    requireIntInRange(
      legalMinCode8,
      'legalMinCode8',
      code: broadcastLegalizeInvalid,
      min: 0,
      max: 255,
    );
    requireIntInRange(
      legalMaxCode8,
      'legalMaxCode8',
      code: broadcastLegalizeInvalid,
      min: 0,
      max: 255,
    );
    requireIntInRange(
      chromaMinCode8,
      'chromaMinCode8',
      code: broadcastLegalizeInvalid,
      min: 0,
      max: 255,
    );
    requireIntInRange(
      chromaMaxCode8,
      'chromaMaxCode8',
      code: broadcastLegalizeInvalid,
      min: 0,
      max: 255,
    );
    if (legalMinCode8 >= legalMaxCode8) {
      throwInvalid(broadcastLegalizeInvalid, 'legalRange');
    }
    if (chromaMinCode8 >= chromaMaxCode8) {
      throwInvalid(broadcastLegalizeInvalid, 'chromaRange');
    }
  }

  /// Left-shift an 8-bit legal code into [bitDepth] (10-bit `<< 2`,
  /// 12-bit `<< 4`), matching FFmpeg `limiter` code values.
  static int codeForBitDepth(int code8, BitDepth bitDepth) {
    requireIntInRange(
      code8,
      'code8',
      code: broadcastLegalizeInvalid,
      min: 0,
      max: 255,
    );
    final shift = switch (bitDepth) {
      BitDepth.bit8 => 0,
      BitDepth.bit10 => 2,
      BitDepth.bit12 => 4,
    };
    return code8 << shift;
  }

  /// Maximum integer code at [bitDepth] (255 / 1023 / 4095).
  static int maxCodeForBitDepth(BitDepth bitDepth) {
    final bits = switch (bitDepth) {
      BitDepth.bit8 => 8,
      BitDepth.bit10 => 10,
      BitDepth.bit12 => 12,
    };
    return (1 << bits) - 1;
  }

  /// Mid-gray code at [bitDepth] (128 / 512 / 2048).
  static int midGrayCodeForBitDepth(BitDepth bitDepth) {
    return codeForBitDepth(broadcastLegalizeMidGrayCode8, bitDepth);
  }

  int legalMinCode(BitDepth bitDepth) =>
      codeForBitDepth(legalMinCode8, bitDepth);

  int legalMaxCode(BitDepth bitDepth) =>
      codeForBitDepth(legalMaxCode8, bitDepth);

  Map<String, dynamic> toJson() => {
    'chromaMaxCode8': chromaMaxCode8,
    'chromaMinCode8': chromaMinCode8,
    'hardLimit': hardLimit,
    'id': id.id,
    'legalMaxCode8': legalMaxCode8,
    'legalMinCode8': legalMinCode8,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'softShoulder': softShoulder,
    'targetRange': targetRange.name,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  factory BroadcastLegalizePreset.fromJson(Map<String, dynamic> json) {
    final id = BroadcastLegalizePresetId.fromId(
      requireNonEmptyString(json['id'], 'id', code: broadcastLegalizeInvalid),
    );
    final nameZh = requireNonEmptyString(
      json['nameZh'],
      'nameZh',
      code: broadcastLegalizeInvalid,
    );
    final nameEn = requireNonEmptyString(
      json['nameEn'],
      'nameEn',
      code: broadcastLegalizeInvalid,
    );
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throwInvalid(broadcastLegalizeInvalid, 'nameZh/nameEn');
    }
    final targetRange = requireEnum(
      json['targetRange'],
      'targetRange',
      SampleRangeKind.values,
      code: broadcastLegalizeInvalid,
    );
    final hardLimit = json['hardLimit'];
    final softShoulder = json['softShoulder'];
    if (hardLimit is! bool) {
      throwInvalid(broadcastLegalizeInvalid, 'hardLimit');
    }
    if (softShoulder is! bool) {
      throwInvalid(broadcastLegalizeInvalid, 'softShoulder');
    }
    final preset = BroadcastLegalizePreset(
      id: id,
      targetRange: targetRange,
      legalMinCode8: requireIntInRange(
        json['legalMinCode8'],
        'legalMinCode8',
        code: broadcastLegalizeInvalid,
        min: 0,
        max: 255,
      ),
      legalMaxCode8: requireIntInRange(
        json['legalMaxCode8'],
        'legalMaxCode8',
        code: broadcastLegalizeInvalid,
        min: 0,
        max: 255,
      ),
      chromaMinCode8: requireIntInRange(
        json['chromaMinCode8'],
        'chromaMinCode8',
        code: broadcastLegalizeInvalid,
        min: 0,
        max: 255,
      ),
      chromaMaxCode8: requireIntInRange(
        json['chromaMaxCode8'],
        'chromaMaxCode8',
        code: broadcastLegalizeInvalid,
        min: 0,
        max: 255,
      ),
      hardLimit: hardLimit,
      softShoulder: softShoulder,
    );
    if (preset != byId(id)) {
      throwInvalid(broadcastLegalizeInvalid, 'preset');
    }
    return byId(id);
  }

  @override
  bool operator ==(Object other) {
    return other is BroadcastLegalizePreset &&
        other.id == id &&
        other.targetRange == targetRange &&
        other.legalMinCode8 == legalMinCode8 &&
        other.legalMaxCode8 == legalMaxCode8 &&
        other.chromaMinCode8 == chromaMinCode8 &&
        other.chromaMaxCode8 == chromaMaxCode8 &&
        other.hardLimit == hardLimit &&
        other.softShoulder == softShoulder;
  }

  @override
  int get hashCode => Object.hash(
    id,
    targetRange,
    legalMinCode8,
    legalMaxCode8,
    chromaMinCode8,
    chromaMaxCode8,
    hardLimit,
    softShoulder,
  );
}
