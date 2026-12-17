import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/retime.dart';
import 'package:studio_document/speed_mapping_display.dart';
import 'package:studio_document/time.dart';
import 'package:test/test.dart';

Matcher failsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

void expectClosed(SpeedMappingView view) {
  // curvePointEditing admitted by Workbench UI Slice C (2026-12-17).
  expect(view.remappingRuntimeOpened, isFalse);
  expect(view.nestRuntimeOpened, isFalse);
  expect(view.inChildPersistOpened, isFalse);
  expect(view.p2ReverseImplemented, isFalse);
  expect(view.p2FreezeImplemented, isFalse);
  expect(view.p2SmoothImplemented, isFalse);
  expect(view.v003Passed, isFalse);
  expect(view.opticalFlowAdmitted, isFalse);
  expect(view.widgetTreeInvented, isFalse);
  expect(view.semanticTreeWidgetInvented, isFalse);
  expect(view.foundationAppRewritten, isFalse);
  expect(view.i004AssetAttachOpened, isFalse);
  expect(view.imageDocumentOperatorsInvented, isFalse);
  expect(view.lumaWipeRuntimeOpened, isFalse);
  expect(view.i059Opened, isFalse);
  expect(view.i060Opened, isFalse);
  expect(view.documentWrites, 0);
  expect(view.userVersion, 9);
}

void main() {
  const display = SpeedMappingDisplay();

  test(
    'linear rates inside 0.25..4x are the first-opened UI constant speed',
    () {
      final view = display.present();
      expect(
        view.technique('constantLinearRateUi').presentedAsAvailable,
        isTrue,
      );
      expect(view.uiRateMin, Q.of(1, 4));
      expect(view.uiRateMax, Q.of(4));
      expect(display.uiConstantRateAvailable(Q.of(1, 4)), isTrue);
      expect(display.uiConstantRateAvailable(Q.of(1)), isTrue);
      expect(display.uiConstantRateAvailable(Q.of(4)), isTrue);
      expect(display.uiConstantRateAvailable(Q.of(1, 8)), isFalse);
      expect(display.uiConstantRateAvailable(Q.of(5)), isFalse);
      expect(
        () => display.refuseRateOutsideUiWindow(Q.of(5)),
        failsCode(speedUiRateWindow),
      );
      expectClosed(view);
    },
  );

  test('piecewise TimeMap is expressible in data; curve-point editing is admitted', () {
    final view = display.present();
    expect(view.piecewiseTimeMapExpressibleInData, isTrue);
    expect(
      view.technique('piecewiseLinearTimeMapData').presentedAsAvailable,
      isTrue,
    );
    expect(view.curvePointEditingOpened, isTrue);
    expect(view.technique('curvePointEditing').presentedAsAvailable, isTrue);
    expect(view.technique('curvePointEditing').reasonCode, isNull);
    // No-op once admitted (Slice C).
    display.refuseCurvePointEditing();
    expectClosed(view);
  });

  test('reverse, freeze, and smooth curves are not ordinary positive-speed retiming', () {
    final view = display.present();
    expect(view.technique('reverse').presentedAsAvailable, isFalse);
    expect(view.technique('freeze').presentedAsAvailable, isFalse);
    expect(view.technique('smoothCurve').presentedAsAvailable, isFalse);
    expect(view.technique('opticalFlow').presentedAsAvailable, isFalse);
    expect(view.technique('reverse').presentedAsOrdinaryPositiveSpeed, isFalse);
    expect(view.technique('freeze').presentedAsOrdinaryPositiveSpeed, isFalse);
    expect(
      view.technique('smoothCurve').presentedAsOrdinaryPositiveSpeed,
      isFalse,
    );
    expect(view.p2ReverseImplemented, isFalse);
    expect(view.p2FreezeImplemented, isFalse);
    expect(view.p2SmoothImplemented, isFalse);
    expect(
      display.refuseReverseAsPositiveRate,
      failsCode(speedP2NotPositiveRate),
    );
    expect(
      display.refuseFreezeAsPositiveRate,
      failsCode(speedP2NotPositiveRate),
    );
    expect(
      display.refuseSmoothCurveAsPositiveRate,
      failsCode(speedP2NotPositiveRate),
    );
    expect(
      display.refuseReverseDirection,
      failsCode(retimeDirectionUnsupported),
    );
    expect(display.refuseOpticalFlow, failsCode(retimeInterpUnsupported));
    expectClosed(view);
  });

  test('remapping and nest runtimes are not opened and V-003 stays unmet', () {
    final view = display.present();
    expect(view.remappingRuntimeOpened, isFalse);
    expect(view.nestRuntimeOpened, isFalse);
    expect(view.inChildPersistOpened, isFalse);
    expect(view.v003Passed, isFalse);
    expect(
      display.refuseRemappingRuntime,
      failsCode(speedRemappingRuntimeClosed),
    );
    expect(display.refuseNestRuntime, failsCode(speedNestRuntimeClosed));
    expect(view.documentWrites, 0);
    expectClosed(view);
  });

  test('display does not invent a widget tree or write a project document', () {
    final view = display.present();
    expect(view.widgetTreeInvented, isFalse);
    expect(view.semanticTreeWidgetInvented, isFalse);
    expect(view.foundationAppRewritten, isFalse);
    expect(view.i004AssetAttachOpened, isFalse);
    expect(view.imageDocumentOperatorsInvented, isFalse);
    expectClosed(view);
  });
}
