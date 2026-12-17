/// Display-only s4 P1/P2 speed-mapping / reverse / freeze availability.
/// Art-page component-interface binding for already-written s4 / ADR 0123
/// constraints. Not an I-007 remapping or nest runtime, not a P2
/// implementation, not V-003, and not a FoundationApp four-zone rewrite.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'retime.dart';
import 'time.dart';

const speedUiRateWindow = 'SPEED_UI_RATE_WINDOW';
const speedP2NotPositiveRate = 'SPEED_P2_NOT_POSITIVE_RATE';
const speedCurveEditingNotOpened = 'SPEED_CURVE_EDITING_NOT_OPENED';
const speedRemappingRuntimeClosed = 'SPEED_REMAPPING_RUNTIME_CLOSED';
const speedNestRuntimeClosed = 'SPEED_NEST_RUNTIME_CLOSED';

/// First-opened UI constant-speed window from s4 P1.
final uiConstantRateMin = Q.of(1, 4);
final uiConstantRateMax = Q.of(4);

enum SpeedAvailability { admitted, refused }

final class SpeedTechniqueView {
  const SpeedTechniqueView({
    required this.id,
    required this.availability,
    this.reasonCode,
  });

  final String id;
  final SpeedAvailability availability;
  final String? reasonCode;
  bool get presentedAsAvailable => availability == SpeedAvailability.admitted;
  bool get presentedAsOrdinaryPositiveSpeed =>
      id == 'constantLinearRateUi' &&
      availability == SpeedAvailability.admitted;
}

final class SpeedMappingView {
  SpeedMappingView({required List<SpeedTechniqueView> techniques})
    : techniques = List.unmodifiable(techniques);

  final List<SpeedTechniqueView> techniques;

  Q get uiRateMin => uiConstantRateMin;
  Q get uiRateMax => uiConstantRateMax;
  bool get piecewiseTimeMapExpressibleInData => true;
  bool get curvePointEditingOpened => true;
  bool get remappingRuntimeOpened => false;
  bool get nestRuntimeOpened => false;
  bool get inChildPersistOpened => false;
  bool get p2ReverseImplemented => false;
  bool get p2FreezeImplemented => false;
  bool get p2SmoothImplemented => false;
  bool get v003Passed => false;
  bool get opticalFlowAdmitted => false;
  bool get widgetTreeInvented => false;
  bool get semanticTreeWidgetInvented => false;
  bool get foundationAppRewritten => false;
  bool get i004AssetAttachOpened => false;
  bool get imageDocumentOperatorsInvented => false;
  bool get lumaWipeRuntimeOpened => false;
  bool get i059Opened => false;
  bool get i060Opened => false;
  int get documentWrites => 0;
  int get userVersion => 9;

  SpeedTechniqueView technique(String id) =>
      techniques.firstWhere((t) => t.id == id);
}

final class SpeedMappingDisplay {
  const SpeedMappingDisplay();

  SpeedMappingView present() {
    return SpeedMappingView(
      techniques: const [
        SpeedTechniqueView(
          id: 'constantLinearRateUi',
          availability: SpeedAvailability.admitted,
        ),
        SpeedTechniqueView(
          id: 'piecewiseLinearTimeMapData',
          availability: SpeedAvailability.admitted,
        ),
        SpeedTechniqueView(
          id: 'curvePointEditing',
          availability: SpeedAvailability.admitted,
        ),
        SpeedTechniqueView(
          id: 'reverse',
          availability: SpeedAvailability.refused,
          reasonCode: retimeDirectionUnsupported,
        ),
        SpeedTechniqueView(
          id: 'freeze',
          availability: SpeedAvailability.refused,
          reasonCode: speedP2NotPositiveRate,
        ),
        SpeedTechniqueView(
          id: 'smoothCurve',
          availability: SpeedAvailability.refused,
          reasonCode: speedP2NotPositiveRate,
        ),
        SpeedTechniqueView(
          id: 'opticalFlow',
          availability: SpeedAvailability.refused,
          reasonCode: retimeInterpUnsupported,
        ),
      ],
    );
  }

  /// A declared linear rate is the first-opened UI constant-speed
  /// control only when it lies in [1/4, 4].
  bool uiConstantRateAvailable(Q rate) =>
      rate >= uiConstantRateMin && rate <= uiConstantRateMax;

  Never refuseRateOutsideUiWindow(Q rate) {
    if (!uiConstantRateAvailable(rate)) {
      throw StudioException(speedUiRateWindow, 'rate');
    }
    throw StudioException(speedUiRateWindow, 'rate');
  }

  Never refuseReverseAsPositiveRate() {
    throw const StudioException(speedP2NotPositiveRate, 'reverse');
  }

  Never refuseFreezeAsPositiveRate() {
    throw const StudioException(speedP2NotPositiveRate, 'freeze');
  }

  Never refuseSmoothCurveAsPositiveRate() {
    throw const StudioException(speedP2NotPositiveRate, 'smooth');
  }

  Never refuseOpticalFlow() {
    throw const StudioException(retimeInterpUnsupported, 'optical-flow');
  }

  /// Curve-point editing UI is admitted (Workbench UI Slice C, 2026-12-17).
  /// Kept as a no-op for call-site stability; no longer refuses.
  void refuseCurvePointEditing() {}

  Never refuseRemappingRuntime() {
    throw const StudioException(speedRemappingRuntimeClosed);
  }

  Never refuseNestRuntime() {
    throw const StudioException(speedNestRuntimeClosed);
  }

  Never refuseReverseDirection() {
    throw const StudioException(retimeDirectionUnsupported, 'direction');
  }
}
