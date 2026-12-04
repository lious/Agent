/// Built-in kelvin white-balance apply presets.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'white_balance_codes.dart';
import 'white_balance_hash.dart';

/// Four catalogued white-balance targets for [WhiteBalancePlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 27.03 brief.
enum WhiteBalancePresetId {
  daylight5600('daylight_5600', '日光 5600K', 'Daylight 5600K'),
  tungsten3200('tungsten_3200', '钨丝灯 3200K', 'Tungsten 3200K'),
  cloudy6500('cloudy_6500', '阴天 6500K', 'Cloudy 6500K'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const WhiteBalancePresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<WhiteBalancePresetId> catalog = <WhiteBalancePresetId>[
    WhiteBalancePresetId.daylight5600,
    WhiteBalancePresetId.tungsten3200,
    WhiteBalancePresetId.cloudy6500,
    WhiteBalancePresetId.reportOnly,
  ];

  static WhiteBalancePresetId fromId(String id) {
    return WhiteBalancePresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(whiteBalanceUnknownPreset, 'presetId'),
    );
  }
}

/// A validated Kelvin / mix / pl contract, plus whether the preset is
/// measurement-only.
final class WhiteBalancePreset {
  WhiteBalancePreset({
    required this.id,
    required this.temperatureKelvin,
    required this.mix,
    required this.pl,
    required this.reportOnly,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'mix',
    'nameEn',
    'nameZh',
    'pl',
    'reportOnly',
    'temperatureKelvin',
  ];

  final WhiteBalancePresetId id;

  /// Catalogued FFmpeg `colortemperature` `temperature` in Kelvin.
  final double temperatureKelvin;

  /// Catalogued FFmpeg `colortemperature` `mix`.
  final double mix;

  /// Catalogued FFmpeg `colortemperature` `pl` (preserve lightness).
  final double pl;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Daylight 5600 K with full mix and no lightness preserve.
  static final daylight5600 = WhiteBalancePreset(
    id: WhiteBalancePresetId.daylight5600,
    temperatureKelvin: whiteBalanceDaylightKelvin,
    mix: whiteBalanceDefaultMix,
    pl: whiteBalanceDefaultPl,
    reportOnly: false,
  );

  /// Tungsten 3200 K with full mix and no lightness preserve.
  static final tungsten3200 = WhiteBalancePreset(
    id: WhiteBalancePresetId.tungsten3200,
    temperatureKelvin: whiteBalanceTungstenKelvin,
    mix: whiteBalanceDefaultMix,
    pl: whiteBalanceDefaultPl,
    reportOnly: false,
  );

  /// Cloudy / reference daylight 6500 K with full mix.
  static final cloudy6500 = WhiteBalancePreset(
    id: WhiteBalancePresetId.cloudy6500,
    temperatureKelvin: whiteBalanceCloudyKelvin,
    mix: whiteBalanceDefaultMix,
    pl: whiteBalanceDefaultPl,
    reportOnly: false,
  );

  /// Report only; never emit a filter or change pixels. Catalog
  /// Kelvin mirrors the FFmpeg default so JSON stays complete, but
  /// the planner withholds the graph.
  static final reportOnlyPreset = WhiteBalancePreset(
    id: WhiteBalancePresetId.reportOnly,
    temperatureKelvin: whiteBalanceDefaultKelvin,
    mix: whiteBalanceDefaultMix,
    pl: whiteBalanceDefaultPl,
    reportOnly: true,
  );

  static final List<WhiteBalancePreset> catalog = <WhiteBalancePreset>[
    daylight5600,
    tungsten3200,
    cloudy6500,
    reportOnlyPreset,
  ];

  static WhiteBalancePreset byId(WhiteBalancePresetId id) {
    switch (id) {
      case WhiteBalancePresetId.daylight5600:
        return daylight5600;
      case WhiteBalancePresetId.tungsten3200:
        return tungsten3200;
      case WhiteBalancePresetId.cloudy6500:
        return cloudy6500;
      case WhiteBalancePresetId.reportOnly:
        return reportOnlyPreset;
    }
  }

  static WhiteBalancePreset fromId(String id) =>
      byId(WhiteBalancePresetId.fromId(id));

  void _validate() {
    requireFiniteNumber(
      temperatureKelvin,
      'temperatureKelvin',
      code: whiteBalanceInvalid,
    );
    if (temperatureKelvin < whiteBalanceMinKelvin ||
        temperatureKelvin > whiteBalanceMaxKelvin) {
      throwInvalid(whiteBalanceInvalid, 'temperatureKelvin');
    }
    requireUnitRange(mix, 'mix', code: whiteBalanceInvalid);
    requireUnitRange(pl, 'pl', code: whiteBalanceInvalid);
  }

  Map<String, dynamic> toJson() => {
    'id': id.id,
    'mix': mix,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'pl': pl,
    'reportOnly': reportOnly,
    'temperatureKelvin': temperatureKelvin,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => whiteBalanceCanonicalHash(toJson());

  factory WhiteBalancePreset.fromJson(Map<String, dynamic> json) {
    final id = requireNonEmptyString(
      json['id'],
      'id',
      code: whiteBalanceInvalid,
    );
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(whiteBalanceInvalid, 'reportOnly');
    }
    final nameZh = requireNonEmptyString(
      json['nameZh'],
      'nameZh',
      code: whiteBalanceInvalid,
    );
    final nameEn = requireNonEmptyString(
      json['nameEn'],
      'nameEn',
      code: whiteBalanceInvalid,
    );
    final preset = WhiteBalancePreset(
      id: WhiteBalancePresetId.fromId(id),
      temperatureKelvin: requireFinite(
        json['temperatureKelvin'],
        'temperatureKelvin',
        code: whiteBalanceInvalid,
      ),
      mix: requireFinite(json['mix'], 'mix', code: whiteBalanceInvalid),
      pl: requireFinite(json['pl'], 'pl', code: whiteBalanceInvalid),
      reportOnly: reportOnly,
    );
    if (preset.nameZh != nameZh || preset.nameEn != nameEn) {
      throwInvalid(whiteBalanceInvalid, 'preset');
    }
    if (preset != byId(preset.id)) {
      throwInvalid(whiteBalanceInvalid, 'preset');
    }
    return byId(preset.id);
  }

  @override
  bool operator ==(Object other) {
    return other is WhiteBalancePreset &&
        other.id == id &&
        other.temperatureKelvin == temperatureKelvin &&
        other.mix == mix &&
        other.pl == pl &&
        other.reportOnly == reportOnly;
  }

  @override
  int get hashCode =>
      Object.hash(id, temperatureKelvin, mix, pl, reportOnly);
}
