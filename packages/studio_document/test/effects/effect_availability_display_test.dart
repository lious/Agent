import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/effect_availability_display.dart';
import 'package:studio_document/effect_registry.dart';
import 'package:test/test.dart';

Matcher failsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

void expectClosed(EffectAvailabilityView view) {
  expect(view.allTransitionsImplemented, isFalse);
  expect(view.lumaWipeRuntimeOpened, isFalse);
  expect(view.lumaWipeEnabled, isFalse);
  expect(view.missingHandlesPresentedAsAvailable, isFalse);
  expect(view.freezeUsedAsSilentFallback, isFalse);
  expect(view.i059Opened, isFalse);
  expect(view.i060Opened, isFalse);
  expect(view.s4bOperatorsOpened, isFalse);
  expect(view.fullFilterSuiteInvented, isFalse);
  expect(view.unregisteredPluginAdmitted, isFalse);
  expect(view.imageDocumentOperatorsInvented, isFalse);
  expect(view.widgetTreeInvented, isFalse);
  expect(view.semanticTreeWidgetInvented, isFalse);
  expect(view.foundationAppRewritten, isFalse);
  expect(view.i004AssetAttachOpened, isFalse);
  expect(view.documentWrites, 0);
  expect(view.userVersion, 9);
}

void main() {
  const display = EffectAvailabilityDisplay();

  test('admitted EffectRegistry techniques are presented as available', () {
    final view = display.present();
    for (final id in admittedTechniqueIds) {
      expect(display.isAdmitted(id), isTrue, reason: id);
      expect(view.technique(id).presentedAsAvailable, isTrue, reason: id);
    }
    expect(view.visualEffectOrder, [
      'crop',
      'transform2d',
      'colorBasic',
      'opacity',
    ]);
    expect(view.visualEffectOrder, visualEffectOrder);
    expect(view.colorBasicOrder, ['exposureStops', 'contrast', 'saturation']);
    expect(view.transform2dParameters, [
      'translateX',
      'translateY',
      'scaleX',
      'scaleY',
      'rotationDeg',
      'anchorX',
      'anchorY',
    ]);
    expect(view.technique('transform2dKeyframes').presentedAsAvailable, isTrue);
    expectClosed(view);
  });

  test('luma, unregistered plugins, and unregistered animated transform stay refused', () {
    final view = display.present();
    expect(view.technique('lumaWipe').presentedAsAvailable, isFalse);
    expect(view.technique('maskWipe').presentedAsAvailable, isFalse);
    expect(view.technique('unregisteredPlugin').presentedAsAvailable, isFalse);
    expect(
      view.technique('unregisteredAnimatedTransform').presentedAsAvailable,
      isFalse,
    );
    expect(view.technique('cropAnimation').presentedAsAvailable, isFalse);
    expect(view.technique('colorBasicAnimation').presentedAsAvailable, isFalse);
    expect(
      view.technique('audioEqualPowerVisual').presentedAsAvailable,
      isFalse,
    );
    expect(
      view.technique('freezeHandleFallback').presentedAsAvailable,
      isFalse,
    );
    expect(view.lumaWipeRuntimeOpened, isFalse);
    expect(view.lumaWipeEnabled, isFalse);
    expect(display.refuseLumaWipeRuntime, failsCode(fxLumaWipeRuntimeClosed));
    expect(
      () => display.refuseUnadmitted('lumaWipe'),
      failsCode(fxLumaWipeRuntimeClosed),
    );
    expect(
      display.refuseUnregisteredPlugin,
      failsCode(unsupportedEditTechnique),
    );
    expect(
      display.refuseUnregisteredAnimatedTransform,
      failsCode(transformAnimationNotImplemented),
    );
    expect(
      display.refuseCropOrColorBasicAnimation,
      failsCode(rasterAnimationNotImplemented),
    );
    expectClosed(view);
  });

  test('a full filter suite, I-059, I-060, and 4B stay closed', () {
    final view = display.present();
    expect(view.technique('fullFilterSuite').presentedAsAvailable, isFalse);
    expect(view.technique('hdrAdvancedColor').presentedAsAvailable, isFalse);
    expect(view.technique('limiter').presentedAsAvailable, isFalse);
    expect(view.technique('s4bImageOperators').presentedAsAvailable, isFalse);
    expect(view.fullFilterSuiteInvented, isFalse);
    expect(view.i059Opened, isFalse);
    expect(view.i060Opened, isFalse);
    expect(view.s4bOperatorsOpened, isFalse);
    expect(
      display.refuseFullFilterSuite,
      failsCode(fxFullFilterSuiteNotSpecified),
    );
    expect(
      display.refuseColorBasicAsUnregisteredOperator,
      failsCode(unsupportedEditTechnique),
    );
    expectClosed(view);
  });

  test(
    'missing handles are not available and not all transitions are implemented',
    () {
      final view = display.present();
      expect(view.missingHandlesPresentedAsAvailable, isFalse);
      expect(view.freezeUsedAsSilentFallback, isFalse);
      expect(view.allTransitionsImplemented, isFalse);
      expect(view.technique('crossDissolve').presentedAsAvailable, isTrue);
      expect(display.refuseMissingHandles, failsCode(transitionHandleMissing));
      expect(display.refuseLumaMissingHandles, failsCode(handleUnavailable));
      expect(
        display.refuseAllTransitionsImplementedClaim,
        failsCode(fxTechniqueNotAdmitted),
      );
      expectClosed(view);
    },
  );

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
