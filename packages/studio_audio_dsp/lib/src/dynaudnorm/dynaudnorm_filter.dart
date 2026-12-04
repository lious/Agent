/// Deterministic FFmpeg 7.1.5 standalone dynaudnorm
/// filter-graph compiler. Web-safe: no dart:io.
library;

import 'dynaudnorm_units.dart';

/// A complete `-af` / `-filter_complex` graph that applies one
/// program-level `dynaudnorm` stage to one mono or stereo audio
/// stream, or an empty graph when the report-only / invalid-spec
/// / insufficient-spec / unsupported-layout paths are used (PCM
/// unchanged).
///
/// The output pad is always [outputLabel] (`dn_out`) when a
/// graph is emitted. Parameter order inside every `dynaudnorm`
/// stage is fixed: `framelen`, `gausssize`, `peak`, `maxgain`,
/// `targetrms`, `coupling`, `correctdc`, `altboundary`,
/// `compress`, `threshold`. All listed keys are always written
/// with long names. Integers have no trailing `.0`. This
/// compiler never emits `enable=`, `channels`, `overlap`,
/// `curve`, short aliases, `loudnorm`, `alimiter`,
/// `asoftclip`, `speechnorm`, `silenceremove`, `extrastereo`,
/// `aemphasis`, the pads `es_out` / `aem_out` / `mhn_out` /
/// `rhp_out` / `hlp_out`, boolean `true`/`false` spellings, or
/// a bare default `dynaudnorm`.
final class DynaudnormFilterSpec {
  DynaudnormFilterSpec({
    required this.filterGraph,
    required this.outputLabel,
  }) {
    requireNonEmpty(outputLabel, 'outputLabel');
    if (outputLabel == 'es_out' ||
        outputLabel == 'aem_out' ||
        outputLabel == 'mhn_out' ||
        outputLabel == 'rhp_out' ||
        outputLabel == 'hlp_out') {
      throw ArgumentError.value(
        outputLabel,
        'outputLabel',
        'must not reuse es_out, aem_out, mhn_out, rhp_out, or hlp_out',
      );
    }
    if (filterGraph.isNotEmpty && !filterGraph.contains('[$outputLabel]')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must end at label $outputLabel when non-empty',
      );
    }
    if (filterGraph.contains('loudnorm') ||
        filterGraph.contains('alimiter') ||
        filterGraph.contains('asoftclip') ||
        filterGraph.contains('speechnorm') ||
        filterGraph.contains('silenceremove') ||
        filterGraph.contains('extrastereo') ||
        filterGraph.contains('aemphasis') ||
        filterGraph.contains('stereowiden') ||
        filterGraph.contains('crossfeed') ||
        filterGraph.contains('bs2b') ||
        filterGraph.contains('stereotools') ||
        filterGraph.contains('dialoguenhance') ||
        filterGraph.contains('highpass') ||
        filterGraph.contains('lowpass') ||
        filterGraph.contains('bandreject') ||
        filterGraph.contains('adeclick') ||
        filterGraph.contains('adeclip') ||
        filterGraph.contains('acrossfade') ||
        filterGraph.contains('afade') ||
        filterGraph.contains('adelay') ||
        filterGraph.contains('enable=') ||
        filterGraph.contains('channels=') ||
        filterGraph.contains('overlap=') ||
        filterGraph.contains('curve=') ||
        filterGraph.contains('coupling=true') ||
        filterGraph.contains('correctdc=true') ||
        filterGraph.contains('altboundary=true') ||
        filterGraph.contains('[es_out]') ||
        filterGraph.contains('[aem_out]') ||
        filterGraph.contains('[mhn_out]') ||
        filterGraph.contains('[rhp_out]') ||
        filterGraph.contains('[hlp_out]') ||
        filterGraph.contains('outdoor_wind_rumble') ||
        filterGraph.contains('stereo_widen_') ||
        filterGraph.contains('rumble_cut_') ||
        filterGraph.contains('hiss_cut_') ||
        filterGraph.contains('hum_notch_') ||
        filterGraph.contains('deemph_')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain loudnorm, alimiter, asoftclip, '
            'speechnorm, silenceremove, extrastereo, aemphasis, '
            'stereowiden, crossfeed, bs2b, stereotools, '
            'dialoguenhance, highpass, lowpass, bandreject, '
            'adeclick, adeclip, acrossfade, afade, adelay, '
            'enable=, channels=, overlap=, curve=, boolean true '
            'spellings, es_out, aem_out, mhn_out, rhp_out, '
            'hlp_out, or occupied stereo-widen / deemph / rumble '
            '/ hiss / hum / cleanup preset ids',
      );
    }
    if (emitsBareDynaudnorm(filterGraph)) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not emit a bare dynaudnorm (the 7.1.5 defaults '
            'are framelen=500 and gausssize=31, which are identity '
            'on the official 3 s board)',
      );
    }
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'usesDynaudnorm',
    'filterGraph',
    'outputLabel',
  ];

  /// Canonical FFmpeg 7.1.5 output pad written by [compile].
  static const defaultOutputLabel = 'dn_out';

  /// Fixed `dynaudnorm` key order. All listed keys are always
  /// emitted with long names.
  static const dynaudnormKeyOrder = <String>[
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
  ];

  /// Complete `-filter_complex` script ending at [outputLabel], or
  /// empty when report-only / invalid input.
  final String filterGraph;

  final String outputLabel;

  /// True when [filterGraph] is non-empty and should be passed as
  /// `-filter_complex`.
  bool get usesFilterComplex => filterGraph.isNotEmpty;

  /// True when the compiled graph applies `dynaudnorm`.
  bool get usesDynaudnorm => filterGraph.contains('dynaudnorm=');

  /// Compile a graph for an already-accepted specification.
  /// Integer keys are written without a trailing `.0`.
  static DynaudnormFilterSpec compile({
    required int framelen,
    required int gausssize,
    required double peak,
    required double maxgain,
    required double targetrms,
    required int coupling,
    required int correctdc,
    required int altboundary,
    required double compress,
    required double threshold,
    required int inputIndex,
  }) {
    if (!isValidInputIndex(inputIndex)) {
      throw ArgumentError.value(
        inputIndex,
        'inputIndex',
        'must be in 0..$dynaudnormInputIndexMax',
      );
    }
    if (!isLegalFramelen(framelen)) {
      throw ArgumentError.value(
        framelen,
        'framelen',
        'compile() only emits $dynaudnormFramelenMin..'
            '$dynaudnormFramelenMax',
      );
    }
    if (!isLegalGausssize(gausssize)) {
      throw ArgumentError.value(
        gausssize,
        'gausssize',
        'compile() only emits an odd $dynaudnormGausssizeMin..'
            '$dynaudnormGausssizeMax',
      );
    }
    if (!isLegalPeak(peak)) {
      throw ArgumentError.value(peak, 'peak', 'compile() only emits 0..1');
    }
    if (!isLegalMaxgain(maxgain)) {
      throw ArgumentError.value(
        maxgain,
        'maxgain',
        'compile() only emits $dynaudnormMaxgainMin..'
            '$dynaudnormMaxgainMax',
      );
    }
    if (!isLegalTargetrms(targetrms)) {
      throw ArgumentError.value(
        targetrms,
        'targetrms',
        'compile() only emits $dynaudnormTargetrmsMin..'
            '$dynaudnormTargetrmsMax',
      );
    }
    if (!isLegalBooleanFlag(coupling)) {
      throw ArgumentError.value(coupling, 'coupling', 'must be 0 or 1');
    }
    if (!isLegalBooleanFlag(correctdc)) {
      throw ArgumentError.value(correctdc, 'correctdc', 'must be 0 or 1');
    }
    if (!isLegalBooleanFlag(altboundary)) {
      throw ArgumentError.value(
        altboundary,
        'altboundary',
        'must be 0 or 1',
      );
    }
    if (!isLegalCompress(compress)) {
      throw ArgumentError.value(
        compress,
        'compress',
        'compile() only emits $dynaudnormCompressMin..'
            '$dynaudnormCompressMax',
      );
    }
    if (!isLegalThreshold(threshold)) {
      throw ArgumentError.value(
        threshold,
        'threshold',
        'compile() only emits $dynaudnormThresholdMin..'
            '$dynaudnormThresholdMax',
      );
    }

    final peakText = formatDynaudnormFilterNumber(peak);
    final maxgainText = formatDynaudnormFilterNumber(maxgain);
    final targetrmsText = formatDynaudnormFilterNumber(targetrms);
    final compressText = formatDynaudnormFilterNumber(compress);
    final thresholdText = formatDynaudnormFilterNumber(threshold);
    return DynaudnormFilterSpec(
      filterGraph:
          '[$inputIndex:a]dynaudnorm=framelen=$framelen:'
          'gausssize=$gausssize:peak=$peakText:maxgain=$maxgainText:'
          'targetrms=$targetrmsText:coupling=$coupling:'
          'correctdc=$correctdc:altboundary=$altboundary:'
          'compress=$compressText:threshold=$thresholdText'
          '[$defaultOutputLabel]',
      outputLabel: defaultOutputLabel,
    );
  }

  /// Empty graph helper used by report-only and structured errors.
  static DynaudnormFilterSpec empty() {
    return DynaudnormFilterSpec(
      filterGraph: '',
      outputLabel: defaultOutputLabel,
    );
  }

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'usesDynaudnorm': usesDynaudnorm,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DynaudnormFilterSpec fromJson(Map<String, Object?> json) {
    final spec = DynaudnormFilterSpec(
      filterGraph: requireJsonStringArg(json, 'filterGraph'),
      outputLabel: requireJsonStringArg(json, 'outputLabel'),
    );
    final usesComplex = requireJsonBoolArg(json, 'usesFilterComplex');
    if (usesComplex != spec.usesFilterComplex) {
      throw ArgumentError.value(
        usesComplex,
        'usesFilterComplex',
        'must match computed value ${spec.usesFilterComplex}',
      );
    }
    final usesDynaudnorm = requireJsonBoolArg(json, 'usesDynaudnorm');
    if (usesDynaudnorm != spec.usesDynaudnorm) {
      throw ArgumentError.value(
        usesDynaudnorm,
        'usesDynaudnorm',
        'must match computed value ${spec.usesDynaudnorm}',
      );
    }
    return spec;
  }

  @override
  bool operator ==(Object other) {
    return other is DynaudnormFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}
