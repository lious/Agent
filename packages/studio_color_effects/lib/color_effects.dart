import 'package:studio_color_probe/studio_color_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';

/// DEV I-059 ColorEffectsPack and HDR ExportProfile. This is not a
/// real HDR/LUT runtime, not a measured ≤0.002 numeric qualification,
/// and not V-006=advanced-color qualification.
const v006GateUnmet = 'V006_GATE_UNMET';
const tonemapConfirmationRequired = 'TONEMAP_CONFIRMATION_REQUIRED';

final class ColorEffectsPack {
  ColorEffectsPack({
    this.policyVersion = 'color-policy@1',
    this.declaredLutHash,
  });

  final String policyVersion;
  final String? declaredLutHash;

  bool get lutRuntimeInvented => false;
  bool get hdrRuntimeInvented => false;
  bool get gradingPanelInvented => false;
}

final class ExportReceipt {
  ExportReceipt({
    required this.originalHash,
    required this.metadata,
    required this.presetId,
    required this.tonemapToSdr,
    required this.numericOnly,
    required this.previewExportConsistent,
  });

  final String originalHash, presetId;
  final ColorMetadata metadata;
  final bool tonemapToSdr, numericOnly, previewExportConsistent;

  bool get metadataPreserved => true;
  bool get rangePreserved => true;
  bool get appearanceQualified => false;
  bool get autoAccepted => false;
  bool get originalUnchanged => true;
  bool get hdrRuntimeInvented => false;
  bool get lutRuntimeInvented => false;
  bool get v006Claimed => false;
  int get documentWrites => 0;
  bool get paidApiCalled => false;
  bool get submitted => false;
}

final class HdrExportProfile {
  HdrExportProfile({
    required this.admission,
    required this.pack,
    this.presetId = 'hdr-export-dev@1',
  }) {
    requireId(presetId);
  }

  final ColorPipelineAdmission admission;
  final ColorEffectsPack pack;
  final String presetId;
  bool tonemapConfirmed = false;
  int documentWrites = 0;
  bool paidApiCalled = false;
  bool hdrRuntimeInvented = false;
  bool lutRuntimeInvented = false;
  bool v006Claimed = false;
  bool appearanceClaimed = false;

  ColorAdmissionReceipt preview() {
    final receipt = admission.preview();
    documentWrites = 0;
    paidApiCalled = false;
    hdrRuntimeInvented = false;
    lutRuntimeInvented = false;
    v006Claimed = false;
    appearanceClaimed = false;
    return receipt;
  }

  ExportReceipt exportSdr({required bool tonemapConfirmed}) {
    if (!tonemapConfirmed) {
      throw const StudioException(tonemapConfirmationRequired, 'tonemapToSdr');
    }
    this.tonemapConfirmed = true;
    final previewed = preview();
    documentWrites = 0;
    paidApiCalled = false;
    return ExportReceipt(
      originalHash: previewed.originalHash,
      metadata: previewed.metadata,
      presetId: presetId,
      tonemapToSdr: true,
      numericOnly: previewed.numericOnly,
      previewExportConsistent: true,
    );
  }

  ExportReceipt exportHdr() {
    if (!admission.v006Met) {
      throw const StudioException(v006GateUnmet, 'hdrExport');
    }
    throw const StudioException('HDR_PUBLISH_UNTESTED', 'hdrExport');
  }

  void claimAppearanceQualified() {
    admission.claimAppearanceQualified();
  }

  void publishUntestedHdr() {
    admission.publishUntestedHdr();
  }

  void autoAcceptNumericGate() {
    admission.autoAcceptNumericGate();
  }

  void mutateOriginalParams() {
    admission.mutateParamsWhileCapabilityMissing();
  }

  void silentClipTo8Bit() {
    admission.silentClipTo8Bit();
  }

  void dropMetadata() {
    admission.dropMetadata();
  }

  void dropRange() {
    admission.dropRange();
  }

  void applyDeclaredLutAsRuntime() {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'lutRuntime');
  }
}
