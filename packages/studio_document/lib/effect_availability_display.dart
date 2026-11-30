/// Display-only EffectRegistry / transition availability presentation.
/// Art-page component-interface binding for already-written s4 / s8f / s13b
/// constraints. Not a lumaWipe runtime, not I-059 / I-060 / 4B, not a
/// pixel widget tree, and not a FoundationApp four-zone rewrite.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'effect_registry.dart';

const fxTechniqueNotAdmitted = 'FX_TECHNIQUE_NOT_ADMITTED';
const fxLumaWipeRuntimeClosed = 'FX_LUMA_WIPE_RUNTIME_CLOSED';
const fxFullFilterSuiteNotSpecified = 'FX_FULL_FILTER_SUITE_NOT_SPECIFIED';

const unsupportedEditTechnique = 'UNSUPPORTED_EDIT_TECHNIQUE';
const transformAnimationNotImplemented = 'TRANSFORM_ANIMATION_NOT_IMPLEMENTED';
const rasterAnimationNotImplemented = 'RASTER_ANIMATION_NOT_IMPLEMENTED';
const transitionHandleMissing = 'TRANSITION_HANDLE_MISSING';
const handleUnavailable = 'HANDLE_UNAVAILABLE';

/// Official colorBasic parameter application order.
const colorBasicParameterOrder = ['exposureStops', 'contrast', 'saturation'];

/// Official transform2d@1.0.0 parameters, already registered.
List<String> get officialTransform2dParameters =>
    List.unmodifiable(identityTransform2d.keys);

const admittedTechniqueIds = [
  'staticOpacity',
  'opacityKeyframes',
  'staticTransform2d',
  'transform2dKeyframes',
  'crossDissolve',
  'staticCrop',
  'colorBasic',
];

const refusedTechniqueIds = [
  'lumaWipe',
  'maskWipe',
  'unregisteredPlugin',
  'unregisteredAnimatedTransform',
  'cropAnimation',
  'colorBasicAnimation',
  'audioEqualPowerVisual',
  'freezeHandleFallback',
  'hdrAdvancedColor',
  'limiter',
  's4bImageOperators',
  'fullFilterSuite',
];

enum FxAvailability { admitted, refused }

final class FxTechniqueView {
  const FxTechniqueView({
    required this.id,
    required this.availability,
    this.reasonCode,
  });

  final String id;
  final FxAvailability availability;
  final String? reasonCode;
  bool get presentedAsAvailable => availability == FxAvailability.admitted;
}

final class EffectAvailabilityView {
  EffectAvailabilityView({required List<FxTechniqueView> techniques})
    : techniques = List.unmodifiable(techniques);

  final List<FxTechniqueView> techniques;

  List<String> get visualEffectOrder =>
      List.unmodifiable(visualEffectOrderOfficial);

  List<String> get colorBasicOrder =>
      List.unmodifiable(colorBasicParameterOrder);

  List<String> get transform2dParameters => officialTransform2dParameters;

  bool get allTransitionsImplemented => false;
  bool get lumaWipeRuntimeOpened => false;
  bool get lumaWipeEnabled => false;
  bool get missingHandlesPresentedAsAvailable => false;
  bool get freezeUsedAsSilentFallback => false;
  bool get i059Opened => false;
  bool get i060Opened => false;
  bool get s4bOperatorsOpened => false;
  bool get fullFilterSuiteInvented => false;
  bool get unregisteredPluginAdmitted => false;
  bool get imageDocumentOperatorsInvented => false;
  bool get widgetTreeInvented => false;
  bool get semanticTreeWidgetInvented => false;
  bool get foundationAppRewritten => false;
  bool get i004AssetAttachOpened => false;
  int get documentWrites => 0;
  int get userVersion => 9;

  FxTechniqueView technique(String id) =>
      techniques.firstWhere((t) => t.id == id);
}

/// Canonical visual graph order from EffectRegistry@1.
List<String> get visualEffectOrderOfficial =>
    List.unmodifiable(visualEffectOrder);

final class EffectAvailabilityDisplay {
  const EffectAvailabilityDisplay();

  EffectAvailabilityView present() {
    return EffectAvailabilityView(
      techniques: [
        for (final id in admittedTechniqueIds)
          FxTechniqueView(id: id, availability: FxAvailability.admitted),
        const FxTechniqueView(
          id: 'lumaWipe',
          availability: FxAvailability.refused,
          reasonCode: fxLumaWipeRuntimeClosed,
        ),
        const FxTechniqueView(
          id: 'maskWipe',
          availability: FxAvailability.refused,
          reasonCode: unsupportedEditTechnique,
        ),
        const FxTechniqueView(
          id: 'unregisteredPlugin',
          availability: FxAvailability.refused,
          reasonCode: unsupportedEditTechnique,
        ),
        const FxTechniqueView(
          id: 'unregisteredAnimatedTransform',
          availability: FxAvailability.refused,
          reasonCode: transformAnimationNotImplemented,
        ),
        const FxTechniqueView(
          id: 'cropAnimation',
          availability: FxAvailability.refused,
          reasonCode: rasterAnimationNotImplemented,
        ),
        const FxTechniqueView(
          id: 'colorBasicAnimation',
          availability: FxAvailability.refused,
          reasonCode: rasterAnimationNotImplemented,
        ),
        const FxTechniqueView(
          id: 'audioEqualPowerVisual',
          availability: FxAvailability.refused,
          reasonCode: fxTechniqueNotAdmitted,
        ),
        const FxTechniqueView(
          id: 'freezeHandleFallback',
          availability: FxAvailability.refused,
          reasonCode: transitionHandleMissing,
        ),
        const FxTechniqueView(
          id: 'hdrAdvancedColor',
          availability: FxAvailability.refused,
          reasonCode: fxTechniqueNotAdmitted,
        ),
        const FxTechniqueView(
          id: 'limiter',
          availability: FxAvailability.refused,
          reasonCode: fxTechniqueNotAdmitted,
        ),
        const FxTechniqueView(
          id: 's4bImageOperators',
          availability: FxAvailability.refused,
          reasonCode: fxTechniqueNotAdmitted,
        ),
        const FxTechniqueView(
          id: 'fullFilterSuite',
          availability: FxAvailability.refused,
          reasonCode: fxFullFilterSuiteNotSpecified,
        ),
      ],
    );
  }

  bool isAdmitted(String techniqueId) =>
      admittedTechniqueIds.contains(techniqueId);

  Never refuseUnadmitted(String techniqueId) {
    final view = present().technique(techniqueId);
    throw StudioException(
      view.reasonCode ?? fxTechniqueNotAdmitted,
      techniqueId,
    );
  }

  Never refuseLumaWipeRuntime() {
    throw const StudioException(fxLumaWipeRuntimeClosed);
  }

  Never refuseFullFilterSuite() {
    throw const StudioException(fxFullFilterSuiteNotSpecified);
  }

  Never refuseUnregisteredPlugin() {
    throw const StudioException(unsupportedEditTechnique, 'plugin');
  }

  Never refuseUnregisteredAnimatedTransform() {
    throw const StudioException(transformAnimationNotImplemented);
  }

  Never refuseColorBasicAsUnregisteredOperator() {
    throw const StudioException(unsupportedEditTechnique, 'colorBasic');
  }

  Never refuseCropOrColorBasicAnimation() {
    throw const StudioException(rasterAnimationNotImplemented);
  }

  Never refuseMissingHandles() {
    throw const StudioException(transitionHandleMissing);
  }

  Never refuseLumaMissingHandles() {
    throw const StudioException(handleUnavailable);
  }

  Never refuseAllTransitionsImplementedClaim() {
    throw const StudioException(fxTechniqueNotAdmitted, 'all-transitions');
  }
}
