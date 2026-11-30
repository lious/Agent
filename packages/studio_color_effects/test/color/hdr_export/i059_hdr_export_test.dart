import 'package:studio_color_effects/studio_color_effects.dart';
import 'package:studio_color_probe/studio_color_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// Increment 3.84 official I-059 DEV ColorEffectsPack / HDR
/// ExportProfile slice. This is not a real HDR/LUT runtime, not a
/// measured ≤0.002 numeric run, and not V-006=advanced-color
/// qualification. I-059 stays planned. The frozen V-006 suite is not
/// rewritten. The native color pipeline stays unopened. Project
/// user_version stays 9.

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

const originalHash =
    'dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd';

const pq2020 = ColorMetadata(
  transfer: TransferFunction.pq,
  primaries: ColorPrimaries.bt2020,
  range: SampleRange.limited,
);

ColorPipelineAdmission admission({
  DisplayKind display = DisplayKind.sdrNumericOnly,
  bool capabilityAvailable = false,
  bool v006Met = false,
}) => ColorPipelineAdmission(
  originalHash: originalHash,
  metadata: pq2020,
  display: display,
  capabilityAvailable: capabilityAvailable,
  v006Met: v006Met,
);

void main() {
  test('preview preserves PQ/BT.2020/limited metadata; without an HDR display it is numeric only and not appearance-qualified', () {
    final profile = HdrExportProfile(
      admission: admission(),
      pack: ColorEffectsPack(
        declaredLutHash:
            'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
      ),
    );
    final preview = profile.preview();
    expect(preview.originalHash, originalHash);
    expect(preview.metadata.transfer, TransferFunction.pq);
    expect(preview.metadata.primaries, ColorPrimaries.bt2020);
    expect(preview.metadata.range, SampleRange.limited);
    expect(preview.metadataPreserved, isTrue);
    expect(preview.rangePreserved, isTrue);
    expect(preview.originalUnchanged, isTrue);
    expect(preview.numericOnly, isTrue);
    expect(preview.appearanceQualified, isFalse);
    expect(preview.autoAccepted, isFalse);
    expect(preview.i059Started, isFalse);
    expect(profile.pack.lutRuntimeInvented, isFalse);
    expect(profile.pack.hdrRuntimeInvented, isFalse);
    expect(profile.pack.gradingPanelInvented, isFalse);
    expect(profile.hdrRuntimeInvented, isFalse);
    expect(profile.v006Claimed, isFalse);
    expect(profile.documentWrites, 0);
    expect(profile.admission.i059Started, isFalse);
  });

  test('SDR export requires an explicit tonemap confirmation and stays consistent with preview metadata', () {
    final profile = HdrExportProfile(
      admission: admission(),
      pack: ColorEffectsPack(),
    );
    expect(
      () => profile.exportSdr(tonemapConfirmed: false),
      code(tonemapConfirmationRequired),
    );
    final exported = profile.exportSdr(tonemapConfirmed: true);
    expect(exported.tonemapToSdr, isTrue);
    expect(exported.previewExportConsistent, isTrue);
    expect(exported.metadata.transfer, TransferFunction.pq);
    expect(exported.metadata.primaries, ColorPrimaries.bt2020);
    expect(exported.metadata.range, SampleRange.limited);
    expect(exported.appearanceQualified, isFalse);
    expect(exported.autoAccepted, isFalse);
    expect(exported.v006Claimed, isFalse);
    expect(exported.documentWrites, 0);
    expect(exported.paidApiCalled, isFalse);
  });

  test('missing capability keeps original params read-only; metadata, range, and 8-bit clipping stay protected', () {
    final profile = HdrExportProfile(
      admission: admission(),
      pack: ColorEffectsPack(),
    );
    expect(profile.mutateOriginalParams, code('FIELD_LOCKED'));
    expect(profile.dropMetadata, code('METADATA_NOT_PRESERVED'));
    expect(profile.dropRange, code('RANGE_NOT_PRESERVED'));
    expect(profile.silentClipTo8Bit, code('UNSUPPORTED_EDIT_TECHNIQUE'));
    expect(
      profile.applyDeclaredLutAsRuntime,
      code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(profile.documentWrites, 0);
  });

  test('HDR export, appearance qualification, untested publish, and numeric auto-accept stay refused without V-006', () {
    final profile = HdrExportProfile(
      admission: admission(),
      pack: ColorEffectsPack(),
    );
    expect(profile.exportHdr, code(v006GateUnmet));
    expect(profile.claimAppearanceQualified, code('APPEARANCE_UNQUALIFIED'));
    expect(profile.publishUntestedHdr, code('HDR_PUBLISH_UNTESTED'));
    expect(profile.autoAcceptNumericGate, code(v006GateUnmet));
    expect(profile.admission.i059Started, isFalse);
    expect(profile.v006Claimed, isFalse);
    expect(profile.appearanceClaimed, isFalse);
    expect(profile.hdrRuntimeInvented, isFalse);
    expect(profile.lutRuntimeInvented, isFalse);
  });
}
