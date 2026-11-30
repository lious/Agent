import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_gltf_probe/studio_gltf_probe.dart';

/// DEV I-061 Preview3DPort. This is not a glTF runtime, not NeRF/3DGS,
/// and not V-026=gltf-preview qualification.
const gltfNotAdmitted = 'GLTF_NOT_ADMITTED';
const v026GateUnmet = 'V026_GATE_UNMET';
const archiveExternalFetch = 'ARCHIVE_EXTERNAL_FETCH';

final class LayerTransform {
  const LayerTransform({
    this.tx = 0,
    this.ty = 0,
    this.tz = 0,
    this.scale = 1,
    this.rotation = 0,
  });

  final num tx, ty, tz, scale, rotation;
}

final class GltfFeatureDeclaration {
  const GltfFeatureDeclaration({
    required this.declared,
    required this.v026Qualified,
    required this.nerfEnabled,
    required this.gaussianSplattingEnabled,
  });

  final bool declared, v026Qualified, nerfEnabled, gaussianSplattingEnabled;
}

final class Preview3DReceipt {
  Preview3DReceipt({
    required this.layerId,
    required this.transform,
    required this.admitted,
    required this.previewStaged,
  });

  final String layerId;
  final LayerTransform transform;
  final bool admitted, previewStaged;

  bool get runtimeInvented => false;
  bool get previewConsistencyClaimed => false;
  bool get v026GltfPreviewClaimed => false;
  bool get nerfOpened => false;
  bool get gaussianSplattingOpened => false;
  int get networkRequestCount => 0;
  int get documentWrites => 0;
  bool get paidApiCalled => false;
  bool get submitted => false;
}

final class FrozenArchiveReceipt {
  FrozenArchiveReceipt({
    required this.includedUris,
    required this.selfContained,
  });

  final List<String> includedUris;
  final bool selfContained;

  int get networkRequestCount => 0;
  bool get pulledExternal => false;
  int get documentWrites => 0;
}

final class Preview3DPort {
  Preview3DPort({UntrustedGltfAdmission? admission, this.v026Met = false})
    : admission = admission ?? UntrustedGltfAdmission();

  final UntrustedGltfAdmission admission;
  final bool v026Met;

  AdmissionReport? lastAdmission;
  Object? lastInput;
  Preview3DReceipt? lastPreview;
  String? referencedLayerId;
  LayerTransform referencedTransform = const LayerTransform();
  int documentWrites = 0;
  int networkRequestCount = 0;
  bool runtimeInvented = false;
  bool previewConsistencyClaimed = false;
  bool v026GltfPreviewClaimed = false;
  bool paidApiCalled = false;

  GltfFeatureDeclaration get feature => GltfFeatureDeclaration(
    declared: true,
    v026Qualified: v026Met,
    nerfEnabled: false,
    gaussianSplattingEnabled: false,
  );

  AdmissionReport admit(Object input) {
    final report = admission.admit(input);
    lastAdmission = report;
    lastInput = input;
    networkRequestCount = 0;
    documentWrites = 0;
    return report;
  }

  /// DEV staged preview after admission. This does not invent a runtime
  /// and does not claim V-026 preview consistency.
  Preview3DReceipt preview({
    required String layerId,
    LayerTransform transform = const LayerTransform(),
  }) {
    requireId(layerId);
    final report = lastAdmission;
    if (report == null || !report.admitted) {
      throw const StudioException(gltfNotAdmitted, 'preview');
    }
    runtimeInvented = false;
    previewConsistencyClaimed = false;
    v026GltfPreviewClaimed = false;
    documentWrites = 0;
    networkRequestCount = 0;
    paidApiCalled = false;
    final receipt = Preview3DReceipt(
      layerId: layerId,
      transform: transform,
      admitted: true,
      previewStaged: true,
    );
    lastPreview = receipt;
    return receipt;
  }

  void referenceLayer({
    required String layerId,
    LayerTransform transform = const LayerTransform(),
  }) {
    requireId(layerId);
    if (lastAdmission == null || lastAdmission!.admitted != true) {
      throw const StudioException(gltfNotAdmitted, 'layer');
    }
    referencedLayerId = layerId;
    referencedTransform = transform;
    documentWrites = 0;
  }

  FrozenArchiveReceipt archive() {
    if (lastAdmission == null || lastAdmission!.admitted != true) {
      throw const StudioException(gltfNotAdmitted, 'archive');
    }
    networkRequestCount = 0;
    documentWrites = 0;
    final uris = _dataUris(lastInput);
    return FrozenArchiveReceipt(
      includedUris: uris,
      selfContained: uris.every((uri) => uri.startsWith('data:')),
    );
  }

  FrozenArchiveReceipt archiveFetchingExternal() {
    networkRequestCount = 0;
    documentWrites = 0;
    throw const StudioException(archiveExternalFetch, 'archive');
  }

  void claimPreviewConsistency() {
    throw StudioException(
      v026Met ? 'UNSUPPORTED_EDIT_TECHNIQUE' : v026GateUnmet,
      'previewConsistency',
    );
  }

  void openNerf() {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'nerf');
  }

  void openGaussianSplatting() {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', '3dgs');
  }

  List<String> _dataUris(Object? input) {
    if (input is! String) return const [];
    final matches = RegExp(r'"uri"\s*:\s*"([^"]+)"').allMatches(input);
    return [for (final match in matches) match.group(1)!];
  }
}
