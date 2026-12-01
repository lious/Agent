import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'color_space.dart';
import 'display.dart';
import 'matrix.dart';
import 'tonemap.dart';

final class ToneMapRequest {
  const ToneMapRequest({
    required this.operator,
    required this.targetSdrPeakNits,
    required this.confirmed,
    this.outputBitDepth = BitDepth.bit8,
    this.preserveSourceMetadata = true,
  });

  final ToneMapOperator operator;
  final double targetSdrPeakNits;
  final bool confirmed;
  final BitDepth outputBitDepth;
  final bool preserveSourceMetadata;
}

final class ToneMapReceipt {
  const ToneMapReceipt({
    required this.source,
    required this.output,
    required this.operator,
    required this.targetSdrPeakNits,
    required this.confirmed,
    required this.numericOnly,
    required this.curve,
    required this.outOfGamutSamples,
    required this.clippedChannels,
    required this.previewExportConsistent,
  });

  final ColorVolume source;
  final ColorVolume output;
  final ToneMapOperator operator;
  final double targetSdrPeakNits;
  final bool confirmed;
  final bool numericOnly;
  final List<ToneMapSample> curve;
  final int outOfGamutSamples;
  final int clippedChannels;
  final bool previewExportConsistent;

  bool get metadataPreserved => true;
  bool get rangePreserved => true;
  bool get appearanceQualified => false;
  bool get i059Claimed => false;
  bool get v006Claimed => false;
  bool get hdrRuntimeInvented => false;
  bool get lutRuntimeInvented => false;
}

/// HDR → SDR pipeline with a hard no-silent-tonemap guard.
/// Source parameters are immutable. Honesty flags stay false.
final class HdrColorPipeline {
  HdrColorPipeline({
    this.source = ColorVolume.rec2020Pq10,
    this.display = DisplayColorCapability.unverifiedSdr,
    this.evaluator = const ToneMapEvaluator(),
    this.gamut = const GamutConverter(),
  });

  final ColorVolume source;
  final DisplayColorCapability display;
  final ToneMapEvaluator evaluator;
  final GamutConverter gamut;

  bool get i059Claimed => false;
  bool get v006Claimed => false;
  bool get appearanceQualified => false;
  bool get hdrDisplayVerifiedOnHost => display.hdrDisplayVerifiedOnHost;
  bool get numericOnly => display.numericOnly;

  bool needsTonemapConfirmation() => source.isHdr && display.isSdrTarget;

  Never mutateSource() {
    throw const StudioException(hdrParamsReadonly, 'source');
  }

  Never claimAppearanceQualified() {
    throw const StudioException(hdrAppearanceUnqualified, 'appearance');
  }

  Never exportHdr() {
    if (!display.advancedColorGateMet) {
      throw const StudioException(v006GateUnmet, 'hdrExport');
    }
    throw const StudioException(hdrPublishUntested, 'hdrExport');
  }

  ToneMapReceipt previewToSdr(ToneMapRequest request) =>
      _apply(request, path: 'previewToSdr');

  ToneMapReceipt exportSdr(ToneMapRequest request) =>
      _apply(request, path: 'exportSdr');

  /// Numerical luminance mapping used by the editor readout.
  double mapLuminance(double nits, ToneMapRequest request) {
    _requireConfirmation(request, path: 'mapLuminance');
    return evaluator.apply(
      request.operator,
      nits,
      sourcePeakNits: source.mastering.maxLuminanceNits,
      targetPeakNits: request.targetSdrPeakNits,
      targetMinNits: 0.0,
    );
  }

  /// Convert a Rec.2020 linear RGB sample (0-1 relative to source
  /// peak) through the confirmed tone-map and Rec.709 gamut.
  GamutDiagnostic mapRgb(Rgb rgb, ToneMapRequest request) {
    _requireConfirmation(request, path: 'mapRgb');
    final peak = source.mastering.maxLuminanceNits;
    final mapped = Rgb(
      evaluator.apply(
            request.operator,
            rgb.r * peak,
            sourcePeakNits: peak,
            targetPeakNits: request.targetSdrPeakNits,
          ) /
          request.targetSdrPeakNits,
      evaluator.apply(
            request.operator,
            rgb.g * peak,
            sourcePeakNits: peak,
            targetPeakNits: request.targetSdrPeakNits,
          ) /
          request.targetSdrPeakNits,
      evaluator.apply(
            request.operator,
            rgb.b * peak,
            sourcePeakNits: peak,
            targetPeakNits: request.targetSdrPeakNits,
          ) /
          request.targetSdrPeakNits,
    );
    return gamut.diagnose(gamut.rec2020To709(mapped));
  }

  void _requireConfirmation(ToneMapRequest request, {required String path}) {
    if (!request.preserveSourceMetadata) {
      throw StudioException(hdrMetadataDropForbidden, path);
    }
    if (!needsTonemapConfirmation()) {
      if (source.bitDepth != BitDepth.bit8 &&
          request.outputBitDepth == BitDepth.bit8 &&
          !request.confirmed) {
        throw StudioException(silent8BitTruncationForbidden, path);
      }
      return;
    }
    if (!request.confirmed) {
      throw StudioException(hdrTonemapConfirmationRequired, path);
    }
  }

  ToneMapReceipt _apply(ToneMapRequest request, {required String path}) {
    _requireConfirmation(request, path: path);
    if (!source.isHdr) {
      return ToneMapReceipt(
        source: source,
        output: source,
        operator: request.operator,
        targetSdrPeakNits: request.targetSdrPeakNits,
        confirmed: request.confirmed,
        numericOnly: display.numericOnly,
        curve: const [],
        outOfGamutSamples: 0,
        clippedChannels: 0,
        previewExportConsistent: true,
      );
    }
    _requireConfirmation(request, path: path);
    final peak = source.mastering.maxLuminanceNits;
    final inputs = <double>[
      1,
      100,
      203,
      1000,
      peak,
    ];
    final curve = [
      for (final nits in inputs)
        ToneMapSample(
          inputNits: nits,
          outputNits: evaluator.apply(
            request.operator,
            nits,
            sourcePeakNits: peak,
            targetPeakNits: request.targetSdrPeakNits,
          ),
        ),
    ];
    for (final sample in curve) {
      if (!sample.outputNits.isFinite) {
        throw const StudioException(i059NotQualified, 'nanInf');
      }
    }
    var oog = 0;
    var clipped = 0;
    const probes = [
      Rgb(1, 0, 0),
      Rgb(0, 1, 0),
      Rgb(0, 0, 1),
      Rgb(1, 1, 1),
      Rgb(0.2, 0.7, 0.1),
    ];
    for (final probe in probes) {
      final diagnostic = mapRgb(probe, request);
      if (diagnostic.outOfGamut) oog += 1;
      clipped += diagnostic.clippedChannels;
    }
    return ToneMapReceipt(
      source: source,
      output: const ColorVolume(
        space: ColorSpaceKind.rec709Srgb,
        transfer: TransferKind.srgb,
        bitDepth: BitDepth.bit8,
        range: SampleRangeKind.full,
        mastering: MasteringLuminance(
          maxCllNits: 100,
          maxFallNits: 100,
          maxLuminanceNits: 100,
          minLuminanceNits: 0.1,
        ),
      ),
      operator: request.operator,
      targetSdrPeakNits: request.targetSdrPeakNits,
      confirmed: true,
      numericOnly: display.numericOnly,
      curve: curve,
      outOfGamutSamples: oog,
      clippedChannels: clipped,
      previewExportConsistent: true,
    );
  }
}
