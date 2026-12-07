/// Deterministic FFmpeg 7.1.5 standalone program-silence-pad
/// filter-graph compiler. Web-safe: no dart:io.
library;

import 'apad_units.dart';

/// A complete `-af` / `-filter_complex` graph that applies one
/// program-level `apad` stage to one mono or stereo audio stream,
/// or an empty graph when the report-only / invalid-spec /
/// insufficient-spec / unsupported-layout paths are used (PCM
/// unchanged).
///
/// The output pad is always [outputLabel] (`ap_out`) when a
/// graph is emitted. Every applied stage writes exactly one of
/// `pad_dur=` or `whole_dur=` (never both). Exact integers have
/// no trailing `.0`. This compiler never emits `enable=`,
/// `pad_len`, `whole_len`, `packet_size`, `loudnorm`,
/// `dynaudnorm`, `alimiter`, `atrim`, a bare `apad`, or the
/// pads `dn_out` / `es_out` / `aem_out` / `mhn_out` / `rhp_out`
/// / `hlp_out`.
final class ApadFilterSpec {
  ApadFilterSpec({
    required this.filterGraph,
    required this.outputLabel,
  }) {
    requireNonEmpty(outputLabel, 'outputLabel');
    if (outputLabel == 'dn_out' ||
        outputLabel == 'es_out' ||
        outputLabel == 'aem_out' ||
        outputLabel == 'mhn_out' ||
        outputLabel == 'rhp_out' ||
        outputLabel == 'hlp_out') {
      throw ArgumentError.value(
        outputLabel,
        'outputLabel',
        'must not reuse dn_out, es_out, aem_out, mhn_out, rhp_out, '
            'or hlp_out',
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
        filterGraph.contains('dynaudnorm') ||
        filterGraph.contains('alimiter') ||
        filterGraph.contains('asoftclip') ||
        filterGraph.contains('speechnorm') ||
        filterGraph.contains('silenceremove') ||
        filterGraph.contains('atrim') ||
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
        filterGraph.contains('pad_len=') ||
        filterGraph.contains('whole_len=') ||
        filterGraph.contains('packet_size=') ||
        filterGraph.contains('[dn_out]') ||
        filterGraph.contains('[es_out]') ||
        filterGraph.contains('[aem_out]') ||
        filterGraph.contains('[mhn_out]') ||
        filterGraph.contains('[rhp_out]') ||
        filterGraph.contains('[hlp_out]') ||
        filterGraph.contains('outdoor_wind_rumble') ||
        filterGraph.contains('stereo_widen_') ||
        filterGraph.contains('dynaudnorm_') ||
        filterGraph.contains('rumble_cut_') ||
        filterGraph.contains('hiss_cut_') ||
        filterGraph.contains('hum_notch_') ||
        filterGraph.contains('deemph_')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain loudnorm, dynaudnorm, alimiter, asoftclip, '
            'speechnorm, silenceremove, atrim, extrastereo, aemphasis, '
            'stereowiden, crossfeed, bs2b, stereotools, dialoguenhance, '
            'highpass, lowpass, bandreject, adeclick, adeclip, '
            'acrossfade, afade, adelay, enable=, pad_len=, whole_len=, '
            'packet_size=, dn_out, es_out, aem_out, mhn_out, rhp_out, '
            'hlp_out, or occupied dynaudnorm / stereo-widen / deemph / '
            'rumble / hiss / hum / cleanup preset ids',
      );
    }
    if (emitsBareApad(filterGraph) || emitsForbiddenApadKeys(filterGraph)) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not emit a bare apad, mixed pad_dur/whole_dur, or '
            'pad_len/whole_len/packet_size (this 7.1.5 binary pads '
            'forever on a bare apad until an outer -t)',
      );
    }
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'usesApad',
    'filterGraph',
    'outputLabel',
  ];

  /// Canonical FFmpeg 7.1.5 output pad written by [compilePadDur]
  /// / [compileWholeDur].
  static const defaultOutputLabel = 'ap_out';

  /// Complete `-filter_complex` script ending at [outputLabel], or
  /// empty when report-only / invalid input.
  final String filterGraph;

  final String outputLabel;

  /// True when [filterGraph] is non-empty and should be passed as
  /// `-filter_complex`.
  bool get usesFilterComplex => filterGraph.isNotEmpty;

  /// True when the compiled graph applies `apad`.
  bool get usesApad =>
      filterGraph.contains('apad=pad_dur=') ||
      filterGraph.contains('apad=whole_dur=');

  /// Compile a graph for an already-accepted `pad_dur`. Exact
  /// integers are written without a trailing `.0`.
  static ApadFilterSpec compilePadDur({
    required double padDur,
    required int inputIndex,
  }) {
    if (!isValidInputIndex(inputIndex)) {
      throw ArgumentError.value(
        inputIndex,
        'inputIndex',
        'must be in 0..$apadInputIndexMax',
      );
    }
    if (!isLegalPadDur(padDur)) {
      throw ArgumentError.value(
        padDur,
        'padDur',
        'compilePadDur() only emits pad_dur > 0 within the ceiling',
      );
    }

    final padText = formatApadFilterDuration(padDur);
    return ApadFilterSpec(
      filterGraph:
          '[$inputIndex:a]apad=pad_dur=$padText'
          '[$defaultOutputLabel]',
      outputLabel: defaultOutputLabel,
    );
  }

  /// Compile a graph for an already-accepted `whole_dur`. Exact
  /// integers are written without a trailing `.0`.
  static ApadFilterSpec compileWholeDur({
    required double wholeDur,
    required double sourceDurationSec,
    required int inputIndex,
  }) {
    if (!isValidInputIndex(inputIndex)) {
      throw ArgumentError.value(
        inputIndex,
        'inputIndex',
        'must be in 0..$apadInputIndexMax',
      );
    }
    if (!isLegalWholeDur(wholeDur, sourceDurationSec)) {
      throw ArgumentError.value(
        wholeDur,
        'wholeDur',
        'compileWholeDur() only emits whole_dur > source within the '
            'ceiling',
      );
    }

    final wholeText = formatApadFilterDuration(wholeDur);
    return ApadFilterSpec(
      filterGraph:
          '[$inputIndex:a]apad=whole_dur=$wholeText'
          '[$defaultOutputLabel]',
      outputLabel: defaultOutputLabel,
    );
  }

  /// Empty graph helper used by report-only and structured errors.
  static ApadFilterSpec empty() {
    return ApadFilterSpec(
      filterGraph: '',
      outputLabel: defaultOutputLabel,
    );
  }

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'usesApad': usesApad,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static ApadFilterSpec fromJson(Map<String, Object?> json) {
    final spec = ApadFilterSpec(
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
    final usesApad = requireJsonBoolArg(json, 'usesApad');
    if (usesApad != spec.usesApad) {
      throw ArgumentError.value(
        usesApad,
        'usesApad',
        'must match computed value ${spec.usesApad}',
      );
    }
    return spec;
  }

  @override
  bool operator ==(Object other) {
    return other is ApadFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}
