/// Built-in standalone dynaudnorm presets.
/// Web-safe: no dart:io.
library;

import 'dynaudnorm_preset_id.dart';
import 'dynaudnorm_units.dart';

/// A validated standalone dynaudnorm style: the catalogued
/// short window, peak, and max gain (plus the remaining keys
/// that locked graphs always write).
///
/// Documented defaults (units locked on this 7.1.5 binary):
///   * `dynaudnorm_mild` — `framelen=100`, `gausssize=3`,
///     `peak=0.95`, `maxgain=10`, plus the locked trailing
///     keys `targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0`.
///   * `dynaudnorm_strong` — same short window and peak,
///     `maxgain=100`.
///   * `report_only` — stored inspection values equal to the
///     mild short window for display only. The planner never
///     emits `dynaudnorm` and never changes PCM. A bare
///     `dynaudnorm` or the binary default window
///     `framelen=500:gausssize=31` is not a no-op spelling
///     and is never emitted on this path.
///
/// The workbench default suggestion is `dynaudnorm_mild`.
/// Identifiers never reuse the occupied stereo-widen,
/// de-emphasis, dialogue-cleanup, rumble, hiss, or mains-hum
/// preset ids.
final class DynaudnormPreset {
  DynaudnormPreset({
    required this.id,
    required this.framelen,
    required this.gausssize,
    required this.peak,
    required this.maxgain,
    required this.targetrms,
    required this.coupling,
    required this.correctdc,
    required this.altboundary,
    required this.compress,
    required this.threshold,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'framelen',
    'gausssize',
    'peak',
    'maxgain',
    'targetrms',
    'coupling',
    'correctdc',
    'altboundary',
    'compress',
    'threshold',
    'reportsOnly',
  ];

  final DynaudnormPresetId id;

  /// Catalogued frame length in milliseconds. The report-only
  /// preset stores the locked short-window value for display
  /// and inspection; that value is never compiled into a
  /// filter on the report-only path.
  final int framelen;

  /// Catalogued Gaussian window size (odd).
  final int gausssize;

  /// Catalogued peak target.
  final double peak;

  /// Catalogued max amplification.
  final double maxgain;

  final double targetrms;
  final int coupling;
  final int correctdc;
  final int altboundary;
  final double compress;
  final double threshold;

  String get nameZh => id.nameZh;

  String get nameEn => id.nameEn;

  /// True when this preset must not emit a dynaudnorm filter.
  bool get reportsOnly => id.reportsOnly;

  /// Mild normalize on the locked short window (`maxgain=10`).
  static final dynaudnormMild = DynaudnormPreset(
    id: DynaudnormPresetId.dynaudnormMild,
    framelen: dynaudnormPresetFramelen,
    gausssize: dynaudnormPresetGausssize,
    peak: dynaudnormDefaultPeak,
    maxgain: dynaudnormMildMaxgain,
    targetrms: dynaudnormDefaultTargetrms,
    coupling: dynaudnormDefaultCoupling,
    correctdc: dynaudnormDefaultCorrectDc,
    altboundary: dynaudnormDefaultAltboundary,
    compress: dynaudnormDefaultCompress,
    threshold: dynaudnormDefaultThreshold,
  );

  /// Strong normalize on the locked short window (`maxgain=100`).
  static final dynaudnormStrong = DynaudnormPreset(
    id: DynaudnormPresetId.dynaudnormStrong,
    framelen: dynaudnormPresetFramelen,
    gausssize: dynaudnormPresetGausssize,
    peak: dynaudnormDefaultPeak,
    maxgain: dynaudnormStrongMaxgain,
    targetrms: dynaudnormDefaultTargetrms,
    coupling: dynaudnormDefaultCoupling,
    correctdc: dynaudnormDefaultCorrectDc,
    altboundary: dynaudnormDefaultAltboundary,
    compress: dynaudnormDefaultCompress,
    threshold: dynaudnormDefaultThreshold,
  );

  /// Report only: stored short-window mild values for
  /// inspection, no filter, no PCM change.
  static final reportOnly = DynaudnormPreset(
    id: DynaudnormPresetId.reportOnly,
    framelen: dynaudnormPresetFramelen,
    gausssize: dynaudnormPresetGausssize,
    peak: dynaudnormDefaultPeak,
    maxgain: dynaudnormMildMaxgain,
    targetrms: dynaudnormDefaultTargetrms,
    coupling: dynaudnormDefaultCoupling,
    correctdc: dynaudnormDefaultCorrectDc,
    altboundary: dynaudnormDefaultAltboundary,
    compress: dynaudnormDefaultCompress,
    threshold: dynaudnormDefaultThreshold,
  );

  static final List<DynaudnormPreset> catalog = <DynaudnormPreset>[
    dynaudnormMild,
    dynaudnormStrong,
    reportOnly,
  ];

  static DynaudnormPreset byId(DynaudnormPresetId id) {
    switch (id) {
      case DynaudnormPresetId.dynaudnormMild:
        return dynaudnormMild;
      case DynaudnormPresetId.dynaudnormStrong:
        return dynaudnormStrong;
      case DynaudnormPresetId.reportOnly:
        return reportOnly;
    }
  }

  static DynaudnormPreset fromId(String id) =>
      byId(DynaudnormPresetId.fromId(id));

  void _validate() {
    requireFinite(peak, 'peak');
    requireFinite(maxgain, 'maxgain');
    requireFinite(targetrms, 'targetrms');
    requireFinite(compress, 'compress');
    requireFinite(threshold, 'threshold');
    if (coupling != dynaudnormDefaultCoupling) {
      throw ArgumentError.value(
        coupling,
        'coupling',
        'presets must store coupling=$dynaudnormDefaultCoupling',
      );
    }
    if (correctdc != dynaudnormDefaultCorrectDc) {
      throw ArgumentError.value(
        correctdc,
        'correctdc',
        'presets must store correctdc=$dynaudnormDefaultCorrectDc',
      );
    }
    if (altboundary != dynaudnormDefaultAltboundary) {
      throw ArgumentError.value(
        altboundary,
        'altboundary',
        'presets must store altboundary=$dynaudnormDefaultAltboundary',
      );
    }
    if (!reportsOnly) {
      if (!isLegalFramelen(framelen)) {
        throw ArgumentError.value(
          framelen,
          'framelen',
          'apply presets must use $dynaudnormFramelenMin..'
              '$dynaudnormFramelenMax',
        );
      }
      if (!isLegalGausssize(gausssize)) {
        throw ArgumentError.value(
          gausssize,
          'gausssize',
          'apply presets must use an odd $dynaudnormGausssizeMin..'
              '$dynaudnormGausssizeMax',
        );
      }
      if (!isLegalPeak(peak) ||
          !isLegalMaxgain(maxgain) ||
          !isLegalTargetrms(targetrms) ||
          !isLegalCompress(compress) ||
          !isLegalThreshold(threshold)) {
        throw ArgumentError.value(
          {
            'peak': peak,
            'maxgain': maxgain,
            'targetrms': targetrms,
            'compress': compress,
            'threshold': threshold,
          },
          'peak/maxgain/targetrms/compress/threshold',
          'apply presets must use legal ranges and must not clamp',
        );
      }
    }
    if (isForbiddenPresetId(id.id)) {
      throw ArgumentError.value(
        id.id,
        'id',
        'must not reuse an occupied stereo-widen, deemph, cleanup, '
            'rumble, hiss, or hum preset id',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'framelen': framelen,
    'gausssize': gausssize,
    'peak': peak,
    'maxgain': maxgain,
    'targetrms': targetrms,
    'coupling': coupling,
    'correctdc': correctdc,
    'altboundary': altboundary,
    'compress': compress,
    'threshold': threshold,
    'reportsOnly': reportsOnly,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DynaudnormPreset fromJson(Map<String, Object?> json) {
    final id = DynaudnormPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    final preset = DynaudnormPreset(
      id: id,
      framelen: requireJsonIntArg(json, 'framelen'),
      gausssize: requireJsonIntArg(json, 'gausssize'),
      peak: requireJsonFiniteArg(json, 'peak'),
      maxgain: requireJsonFiniteArg(json, 'maxgain'),
      targetrms: requireJsonFiniteArg(json, 'targetrms'),
      coupling: requireJsonIntArg(json, 'coupling'),
      correctdc: requireJsonIntArg(json, 'correctdc'),
      altboundary: requireJsonIntArg(json, 'altboundary'),
      compress: requireJsonFiniteArg(json, 'compress'),
      threshold: requireJsonFiniteArg(json, 'threshold'),
    );
    final reportsOnly = requireJsonBoolArg(json, 'reportsOnly');
    if (reportsOnly != preset.reportsOnly) {
      throw ArgumentError.value(
        reportsOnly,
        'reportsOnly',
        'must match computed value ${preset.reportsOnly}',
      );
    }
    return preset;
  }

  @override
  bool operator ==(Object other) {
    return other is DynaudnormPreset &&
        other.id == id &&
        other.framelen == framelen &&
        other.gausssize == gausssize &&
        other.peak == peak &&
        other.maxgain == maxgain &&
        other.targetrms == targetrms &&
        other.coupling == coupling &&
        other.correctdc == correctdc &&
        other.altboundary == altboundary &&
        other.compress == compress &&
        other.threshold == threshold;
  }

  @override
  int get hashCode => Object.hash(
    id,
    framelen,
    gausssize,
    peak,
    maxgain,
    targetrms,
    coupling,
    correctdc,
    altboundary,
    compress,
    threshold,
  );
}
