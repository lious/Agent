import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void main() {
  test('unverified hosts stay numeric-only and do not claim I-059', () {
    final pipeline = HdrColorPipeline();
    expect(pipeline.display.hdrDisplayVerifiedOnHost, isFalse);
    expect(pipeline.display.hostLabel, 'SDR-only (unverified)');
    expect(pipeline.numericOnly, isTrue);
    expect(pipeline.i059Claimed, isFalse);
    expect(pipeline.v006Claimed, isFalse);
    expect(pipeline.appearanceQualified, isFalse);
    expect(pipeline.needsTonemapConfirmation(), isTrue);
    expect(pipeline.source.label, 'Rec.2020 PQ (ST 2084)');
    expect(pipeline.source.bitDepth, BitDepth.bit10);
    expect(pipeline.source.mastering.maxCllNits, 1000);
    expect(pipeline.source.mastering.maxFallNits, 200);
  });

  test('preview or export to SDR without confirmation is refused', () {
    final pipeline = HdrColorPipeline();
    const unconfirmed = ToneMapRequest(
      operator: ToneMapOperator.bt2390Eetf,
      targetSdrPeakNits: 100,
      confirmed: false,
    );
    expect(
      () => pipeline.previewToSdr(unconfirmed),
      code(hdrTonemapConfirmationRequired),
    );
    expect(
      () => pipeline.exportSdr(unconfirmed),
      code(hdrTonemapConfirmationRequired),
    );
    expect(
      () => pipeline.mapLuminance(1000, unconfirmed),
      code(hdrTonemapConfirmationRequired),
    );
  });

  test('confirmed tone-map is numeric, preserves source metadata, and is consistent', () {
    final pipeline = HdrColorPipeline();
    const request = ToneMapRequest(
      operator: ToneMapOperator.bt2390Eetf,
      targetSdrPeakNits: 100,
      confirmed: true,
    );
    final preview = pipeline.previewToSdr(request);
    final exported = pipeline.exportSdr(request);
    expect(preview.confirmed, isTrue);
    expect(preview.numericOnly, isTrue);
    expect(preview.appearanceQualified, isFalse);
    expect(preview.i059Claimed, isFalse);
    expect(preview.v006Claimed, isFalse);
    expect(preview.metadataPreserved, isTrue);
    expect(preview.rangePreserved, isTrue);
    expect(preview.previewExportConsistent, isTrue);
    expect(preview.source.transfer, TransferKind.pqSt2084);
    expect(preview.source.mastering.maxCllNits, 1000);
    expect(preview.output.space, ColorSpaceKind.rec709Srgb);
    expect(preview.curve, isNotEmpty);
    final peak = preview.curve.last;
    expect(peak.inputNits, 1000);
    expect(peak.outputNits, closeTo(100, 1e-9));
    expect(exported.operator, preview.operator);
    expect(exported.curve.first.outputNits, preview.curve.first.outputNits);
    expect(preview.outOfGamutSamples, greaterThan(0));
  });

  test('dropping metadata, mutating source, HDR publish, and appearance claims are refused', () {
    final pipeline = HdrColorPipeline();
    expect(
      () => pipeline.exportSdr(
        const ToneMapRequest(
          operator: ToneMapOperator.reinhard,
          targetSdrPeakNits: 100,
          confirmed: true,
          preserveSourceMetadata: false,
        ),
      ),
      code(hdrMetadataDropForbidden),
    );
    expect(pipeline.mutateSource, code(hdrParamsReadonly));
    expect(pipeline.exportHdr, code(v006GateUnmet));
    expect(
      pipeline.claimAppearanceQualified,
      code(hdrAppearanceUnqualified),
    );
  });

  test('10-bit SDR cannot be silently truncated to 8-bit', () {
    final pipeline = HdrColorPipeline(
      source: const ColorVolume(
        space: ColorSpaceKind.rec709Srgb,
        transfer: TransferKind.srgb,
        bitDepth: BitDepth.bit10,
      ),
    );
    expect(pipeline.needsTonemapConfirmation(), isFalse);
    expect(
      () => pipeline.exportSdr(
        const ToneMapRequest(
          operator: ToneMapOperator.reinhard,
          targetSdrPeakNits: 100,
          confirmed: false,
          outputBitDepth: BitDepth.bit8,
        ),
      ),
      code(silent8BitTruncationForbidden),
    );
  });
}
